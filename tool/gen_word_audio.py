#!/usr/bin/env python3
"""Cut one clip per unique lesson word out of the narrator's recordings, so
flashcards, New Words and search say words in his voice.

    .align_venv/ctc/bin/python tool/align_lessons.py     # first: word timings
    .align_venv/ctc/bin/python tool/gen_word_audio.py

Most words are spoken several times. Takes are ranked (pauses around them,
clearly recognised, not rushed), then the recogniser listens to each clip on
its own, best first, and the first one it hears as exactly the word wins; if
none is exact, the closest. Recognitions are cached in tool/align_work/ctc.
Outputs:
    assets/audio/words/<sha1>.mp3        one clip per unique (lowercased) word
    assets/content/word_audio.json       { "<word>": "words/<sha1>.mp3", ... }
    tool/align_work/ctc/takes.json       which take was used, for review
"""
import difflib
import hashlib
import json
import os
import subprocess

import numpy as np

from align_lessons import APP, OUT, WORK, spoken

OUT_AUDIO = f"{APP}/assets/audio/words"
OUT_MAP = f"{APP}/assets/content/word_audio.json"

SR = 44100
PEAK = 0.7
# Same room as WordTimings.clip in the app: some pause, never a neighbour.
LEAD_IN_MS, TAIL_MS = 30, 120
# Mr Pipelbom stammering at the police in lesson 12: good theatre, bad examples.
STAMMER = {(12, i) for i in (*range(343, 347), *range(361, 364), *range(394, 400))}


def rank(t):
    """Higher is a better example of the word."""
    per_letter = t["ms"] / max(len(spoken(t["text"])), 1)
    return (
        min(t["before"], 100) / 100 + min(t["after"], 100) / 100  # not run together
        + 2 * max(t["score"], -3)  # recognised clearly
        - max(0, 70 - per_letter) / 15  # not rushed
        - (10 if (t["lesson"], t["i"]) in STAMMER else 0))


def best_take(takes):
    return max(takes, key=rank)


def choose(takes, hear, tries=4):
    """The best ranked take that `hear` (take -> text) hears as the word."""
    ranked = sorted(takes, key=rank, reverse=True)[:tries]
    want = spoken(ranked[0]["text"])
    best, best_ratio = ranked[0], -1.0
    for t in ranked:
        ratio = difflib.SequenceMatcher(None, want, hear(t).replace(" ", "")).ratio()
        if ratio == 1:
            return t
        if ratio > best_ratio:
            best, best_ratio = t, ratio
    return best


class Ear:
    """Runs a clip through the recogniser on its own, with a little silence
    either side, and returns the letters it hears."""

    def __init__(self):
        import torch
        from transformers import Wav2Vec2ForCTC
        from align_lessons import MODELS
        self.torch = torch
        self.model = Wav2Vec2ForCTC.from_pretrained(f"{MODELS}/eo").eval()
        vocab = json.load(open(f"{MODELS}/eo/vocab.json"))
        self.letters = {v: k for k, v in vocab.items()}
        self.blank = vocab["[PAD]"]
        self.cache_path = f"{WORK}/heard_cache.json"
        self.cache = json.load(open(self.cache_path)) if os.path.exists(self.cache_path) else {}

    def __call__(self, clip, key):
        if key not in self.cache:
            x = np.interp(np.arange(0, len(clip), SR / 16000), np.arange(len(clip)), clip)
            x = np.pad(x, 4000).astype(np.float32)
            x = (x - x.mean()) / np.sqrt(x.var() + 1e-7)
            with self.torch.inference_mode():
                ids = self.model(self.torch.from_numpy(x)[None]).logits[0].argmax(-1).tolist()
            text, prev = "", -1
            for i in ids:
                if i != prev and i != self.blank:
                    text += self.letters[i]
                prev = i
            self.cache[key] = text.replace("|", " ").strip()
        return self.cache[key]

    def save(self):
        json.dump(self.cache, open(self.cache_path, "w"), ensure_ascii=False)


def cut(x, start_ms, end_ms):
    c = x[int(start_ms * SR // 1000):int(end_ms * SR // 1000)].astype(np.float64)
    fade_in, fade_out = SR * 6 // 1000, SR * 20 // 1000
    c[:fade_in] *= np.linspace(0, 1, fade_in)
    c[-fade_out:] *= np.linspace(1, 0, fade_out)
    return c * PEAK / max(np.abs(c).max(), 1e-6)


def load(nn):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", f"{APP}/assets/audio/{nn}.m4a", "-ac", "1",
         "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def all_takes():
    takes = {}
    for lesson in range(1, 13):
        nn = f"{lesson:02}"
        tokens = json.load(open(f"{OUT}/{nn}.json"))["tokens"]
        scores = [t["score"] for t in json.load(open(f"{WORK}/{nn}.review.json"))]
        for k, t in enumerate(tokens):
            before = t["startMs"] - tokens[k - 1]["endMs"] if k else 1000
            after = tokens[k + 1]["startMs"] - t["endMs"] if k + 1 < len(tokens) else 1000
            takes.setdefault(t["text"].lower(), []).append(dict(
                lesson=lesson, i=t["i"], text=t["text"], before=before, after=after,
                ms=t["endMs"] - t["startMs"], score=scores[k],
                start=t["startMs"] - min(before, LEAD_IN_MS),
                end=t["endMs"] + min(after, TAIL_MS)))
    return takes


def main():
    takes, audio, mapping, used = all_takes(), {}, {}, {}
    os.makedirs(OUT_AUDIO, exist_ok=True)
    ear = Ear()

    def clip_of(t):
        nn = f"{t['lesson']:02}"
        if nn not in audio:
            audio[nn] = load(nn)
        return cut(audio[nn], t["start"], t["end"]).astype(np.float32)

    for n, word in enumerate(sorted(takes), 1):
        t = used[word] = choose(
            takes[word], lambda t: ear(clip_of(t), f"{t['lesson']}:{t['start']}:{t['end']}"))
        t["heard"] = ear.cache[f"{t['lesson']}:{t['start']}:{t['end']}"]
        name = hashlib.sha1(word.encode("utf-8")).hexdigest()[:16] + ".mp3"
        clip = clip_of(t)
        subprocess.run(
            ["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
             "-c:a", "libmp3lame", "-b:a", "64k", f"{OUT_AUDIO}/{name}"],
            input=clip.tobytes(), check=True)
        mapping[word] = f"words/{name}"
        if n % 100 == 0:
            ear.save()
            print(f"  {n}/{len(takes)}", flush=True)
    ear.save()
    for stale in set(os.listdir(OUT_AUDIO)) - {os.path.basename(m) for m in mapping.values()}:
        os.remove(f"{OUT_AUDIO}/{stale}")
    json.dump(mapping, open(OUT_MAP, "w"), ensure_ascii=False)
    json.dump(used, open(f"{WORK}/takes.json", "w"), ensure_ascii=False, indent=0)
    joined = [w for w, t in used.items() if t["before"] < 20 and t["after"] < 20]
    exact = sum(t["heard"].replace(" ", "") == spoken(w) for w, t in used.items())
    print(f"{len(mapping)} clips, {exact} heard exactly as the word; "
          f"{len(joined)} only ever occur run together on both sides")


if __name__ == "__main__":
    main()
