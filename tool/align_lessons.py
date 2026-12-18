#!/usr/bin/env python3
"""Align every word of the 12 lesson texts to the narrator's recordings.

    .align_venv/ctc/bin/python tool/align_lessons.py

1. A wav2vec2 model fine-tuned on Esperanto gives per-frame letter
   probabilities (20 ms frames), cached in tool/align_work/ctc/.
2. Viterbi places the known words on those frames. Each recording opens with
   the narrator reading the lesson number and title, which are not in the
   lesson paragraphs, so they are aligned too and then dropped.
3. Letter peaks say where a word is, not where it starts. align_refine.py
   learns the narrator's own letter sounds and re-places each edge at 5 ms,
   leaving pauses and breaths out of the words.

Writes assets/content/align/NN.json: {"tokens": [{"i", "text", "startMs",
"endMs"}]}, keyed by word index in reading order (punctuation not counted),
which is the order the Text tab iterates. Scores go to align_work for review.

Setup (Python 3.11): uv venv .align_venv/ctc; install torch==2.2.2
torchaudio==2.2.2 "numpy<2" transformers==4.44.2 scipy soundfile matplotlib;
put huggingface.co/cpierse/wav2vec2-large-xlsr-53-esperanto (Apache 2.0) in
.align_venv/models/eo.
"""
import json
import os
import subprocess
from dataclasses import dataclass

import numpy as np

import align_refine

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = f"{APP}/tool/align_work/ctc"
OUT = f"{APP}/assets/content/align"
MODELS = f"{APP}/.align_venv/models"
OVERRIDES = f"{APP}/tool/data/align_overrides.json"

SR = 16000
HOP = 320  # samples per model frame
FRAME_MS = 1000 * HOP / SR
BLANK, SPACE = "[PAD]", "|"

ORDINALS = ["unua", "dua", "tria", "kvara", "kvina", "sesa", "sepa", "oka",
            "naŭa", "deka", "dek unua", "dek dua"]
EXPANSIONS = {"s-ro": "sinjoro", "s-ino": "sinjorino"}
LETTERS = set("abcdefghijklmnoprstuvzĉĝĥĵŝŭ")


@dataclass
class Span:
    start: int  # first frame
    end: int  # one past the last frame
    score: float  # mean log-probability of its letters (0 is perfect)
    centres: list  # centre of each letter, in frames


def spoken(text):
    t = text.lower()
    return EXPANSIONS.get(t) or "".join(c for c in t if c in LETTERS)


def header(lesson, title_words):
    return ORDINALS[lesson - 1].split() + ["leciono"] + [spoken(w) for w in title_words]


def align_words(emission, words, vocab):
    import torch
    import torchaudio.functional as F

    ids, owner = [], []
    for n, w in enumerate(words):
        if n:
            ids.append(vocab[SPACE])
            owner.append(-1)
        for c in w:
            ids.append(vocab[c])
            owner.append(n)
    lp = torch.from_numpy(np.asarray(emission, dtype=np.float32))[None]
    path, scores = F.forced_align(lp, torch.tensor([ids]), blank=vocab[BLANK])
    letters = F.merge_tokens(path[0], scores[0], blank=vocab[BLANK])
    assert len(letters) == len(ids)
    out = []
    for n in range(len(words)):
        own = [s for s, o in zip(letters, owner) if o == n]
        frames = sum(s.end - s.start for s in own)
        out.append(Span(
            own[0].start, own[-1].end,
            sum(s.score * (s.end - s.start) for s in own) / frames,
            [(s.start + s.end) / 2 for s in own]))
    return out


def quiet_steps(x):
    """True for every 5 ms step far below the narrator's speaking level."""
    step, win = SR * align_refine.STEP_MS // 1000, SR * 20 // 1000
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(x, win // 2), win)[::step][:len(x) // step]
    db = 10 * np.log10(np.mean(frames ** 2, axis=1) + 1e-10)
    return db < np.percentile(db, 90) - 33


def apply_overrides(tokens, overrides):
    """Spans set by hand, for sounds no rule places well (see OVERRIDES)."""
    for i, o in overrides.items():
        t = tokens[int(i)]
        if t["text"] != o["text"]:
            raise ValueError(f"override {i} is for {o['text']!r}, the text has {t['text']!r}")
        t["startMs"], t["endMs"] = o["startMs"], o["endMs"]


def validate(tokens, duration_ms):
    prev = 0
    for t in tokens:
        if not prev <= t["startMs"] < t["endMs"] <= duration_ms:
            raise ValueError(f"bad span after {prev}: {t}")
        prev = t["endMs"]


def load_audio(nn):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", f"{APP}/assets/audio/{nn}.m4a", "-ac", "1",
         "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


_models = {}


def emissions(nn, x, model="eo"):
    """Per-frame log-probabilities, computed in 20 s windows with 2 s of
    context on each side, cached per model."""
    cache = f"{WORK}/{nn}.{model}.npy"
    if os.path.exists(cache):
        return np.load(cache)
    import torch
    from transformers import Wav2Vec2ForCTC
    if model not in _models:
        _models[model] = Wav2Vec2ForCTC.from_pretrained(f"{MODELS}/{model}").eval()
    total, core, ctx, parts = len(x) // HOP, 1000, 100, []
    for s in range(0, total, core):
        a, b, n = max(0, s - ctx), min(total, s + core + ctx), min(s + core, total) - s
        seg = x[a * HOP:b * HOP + 80]
        seg = (seg - seg.mean()) / np.sqrt(seg.var() + 1e-7)
        with torch.inference_mode():
            logits = _models[model](torch.from_numpy(seg)[None]).logits[0]
        part = torch.log_softmax(logits, -1).numpy()[s - a:s - a + n]
        parts.append(np.pad(part, ((0, n - len(part)), (0, 0)), mode="edge"))
    e = np.vstack(parts)
    np.save(cache, e)
    return e


def lesson_words(nn):
    d = json.load(open(f"{APP}/assets/content/lessons/{nn}.json"))
    text = [w["text"] for p in d["paragraphs"] for w in p if w["type"] == "word"]
    title = [w["text"] for w in d["title"] if w["type"] == "word"]
    return title, text


def align_all(model="eo", log=print):
    """Tokens for every lesson: [[{i, text, startMs, endMs, score}]]."""
    vocab = json.load(open(f"{MODELS}/{model}/vocab.json"))
    overrides = json.load(open(OVERRIDES))["lessons"]
    inputs, meta = [], []
    for lesson in range(1, 13):
        nn = f"{lesson:02}"
        x = load_audio(nn)
        title, text = lesson_words(nn)
        words = header(lesson, title) + [spoken(w) for w in text]
        spans = align_words(emissions(nn, x, model), words, vocab)
        inputs.append((align_refine.features(x), words,
                       [[c * FRAME_MS for c in s.centres] for s in spans], quiet_steps(x)))
        meta.append((text, spans, 1000 * len(x) / SR))
    out = []
    for (text, spans, duration), edges in zip(meta, align_refine.refine(inputs, log=log)):
        h = len(spans) - len(text)
        tokens = [{"i": i, "text": w, "startMs": edges[h + i][0], "endMs": edges[h + i][1],
                   "score": round(spans[h + i].score, 3)} for i, w in enumerate(text)]
        apply_overrides(tokens, overrides.get(f"{len(out) + 1:02}", {}))
        validate(tokens, duration)
        out.append(tokens)
    return out


def main():
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    for lesson, tokens in enumerate(align_all(), 1):
        nn = f"{lesson:02}"
        json.dump(tokens, open(f"{WORK}/{nn}.review.json", "w"), ensure_ascii=False)
        slim = [{k: t[k] for k in ("i", "text", "startMs", "endMs")} for t in tokens]
        with open(f"{OUT}/{nn}.json", "w") as f:
            json.dump({"tokens": slim}, f, ensure_ascii=False)
        d = sorted(t["endMs"] - t["startMs"] for t in tokens)
        print(f"lesson {nn}: {len(tokens)} words, {d[0]}-{d[-1]} ms, median {d[len(d) // 2]}, "
              f"weak {sum(t['score'] < -1.5 for t in tokens)}", flush=True)


if __name__ == "__main__":
    main()
