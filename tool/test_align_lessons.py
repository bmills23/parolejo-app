"""Run: .align_venv/ctc/bin/python -m unittest tool/test_align_lessons.py"""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import align_lessons as al

VOCAB = {c: i for i, c in enumerate("abcdefghijklmnoprstuvzĉĝĥĵŝŭ|")}
VOCAB["[PAD]"] = len(VOCAB)


class SpokenForms(unittest.TestCase):
    def test_abbreviation_is_expanded_to_what_the_narrator_says(self):
        self.assertEqual(al.spoken("S-ro"), "sinjoro")

    def test_lowercases_and_drops_characters_the_model_cannot_emit(self):
        self.assertEqual(al.spoken("Sankt-Markan"), "sanktmarkan")
        self.assertEqual(al.spoken("Ĝorĝo"), "ĝorĝo")

    def test_header_is_ordinal_plus_title(self):
        self.assertEqual(al.header(1, ["Amiko", "Marko"]),
                         ["unua", "leciono", "amiko", "marko"])
        self.assertEqual(al.header(12, ["Nokta"]),
                         ["dek", "dua", "leciono", "nokta"])


class Viterbi(unittest.TestCase):
    def emission(self, frames):
        e = np.full((len(frames), len(VOCAB)), -12.0, dtype=np.float32)
        for t, c in enumerate(frames):
            e[t, VOCAB["[PAD]"] if c == "_" else VOCAB[c]] = -0.01
        return e

    def test_words_land_on_the_frames_where_they_are_emitted(self):
        e = self.emission("__la__|__am__")
        spans = al.align_words(e, ["la", "am"], VOCAB)
        self.assertEqual([(s.start, s.end) for s in spans], [(2, 4), (9, 11)])

    def test_repeated_letters_need_a_blank_between_them(self):
        e = self.emission("_mal_la_")
        spans = al.align_words(e, ["malla"], VOCAB)
        self.assertEqual((spans[0].start, spans[0].end), (1, 7))

    def test_missing_word_scores_badly(self):
        e = self.emission("__la______|__am__")
        good = al.align_words(e, ["la", "am"], VOCAB)
        bad = al.align_words(e, ["la", "os"], VOCAB)
        self.assertGreater(good[1].score, -0.5)
        self.assertLess(bad[1].score, -5)


class Refinement(unittest.TestCase):
    """Synthetic speech: each letter is its own tone, so edges are known."""

    HZ = {"a": 400, "m": 900, "s": 3500, "t": 5500}

    def test_first_letter_is_not_entered_before_it_is_allowed(self):
        import align_refine as ar
        table = np.zeros((12, 2))
        table[:, 1] = 5.0  # the letter looks attractive from the very start
        path = ar.viterbi(table, np.array([0, 1, 0]), np.array([0, 6, 8]),
                          np.array([7, 9, 11]), np.array([True, False, True]))
        self.assertEqual(list(path[:6]), [0] * 6)
        self.assertEqual(path[6], 1)

    def test_drawn_out_final_vowel_can_stretch_toward_the_next_word(self):
        import align_refine as ar
        keys, lo, hi, _ = ar.build_states(["mi", "ne"], [[50, 60], [300, 310]])
        i = [j for j, k in enumerate(keys) if k[0] == "i"][0]
        self.assertEqual(hi[i], 60 + ar.DRAWL_MS / ar.STEP_MS)
        keys, lo, hi, _ = ar.build_states(["mi", "ne"], [[50, 60], [110, 120]])
        self.assertEqual(hi[i], 110)

    def test_drawn_out_sound_inside_a_word_still_has_a_path(self):
        import align_refine as ar
        keys, lo, hi, _ = ar.build_states(["nu"], [[50, 250]])  # 1 s apart
        n = [j for j, k in enumerate(keys) if k[0] == "n"][0]
        self.assertGreaterEqual(hi[n], 250)

    def lesson(self, rng, words):
        x, centres, truth, t = [], [], [], 0

        def put(samples):
            nonlocal t
            x.append(samples)
            t += len(samples) / al.SR * 1000

        noise = lambda ms: rng.normal(0, 1e-3, int(al.SR * ms / 1000))
        put(noise(400))
        for n, w in enumerate(words):
            start, cs = t, []
            for c in w:
                ms = rng.integers(70, 130)
                # the recogniser is off by up to 40 ms
                cs.append(t + ms / 2 + rng.integers(-40, 41))
                s = np.arange(int(al.SR * ms / 1000)) / al.SR
                put(0.3 * np.sin(2 * np.pi * self.HZ[c] * s) + rng.normal(0, 1e-3, len(s)))
            truth.append((start, t))
            centres.append(list(np.maximum.accumulate(cs)))
            if n % 3 == 0:
                put(noise(300))
        put(noise(300))
        return np.concatenate(x).astype(np.float32), words, centres, truth

    def test_edges_are_recovered_from_rough_letter_positions(self):
        import align_refine as ar
        rng = np.random.default_rng(1)
        words = [["mas", "tam", "sat", "ma", "am", "tas"][i] for i in rng.integers(0, 6, 60)]
        x, words, centres, truth = self.lesson(rng, words)
        got = ar.refine([(ar.features(x), words, centres, al.quiet_steps(x))])[0]
        error = np.abs(np.array(got) - np.array(truth))
        self.assertLess(np.median(error), 10)
        self.assertLess(np.percentile(error, 95), 25)


class Overrides(unittest.TestCase):
    def test_hand_set_spans_replace_the_computed_ones(self):
        tokens = [{"i": 0, "text": "N", "startMs": 5, "endMs": 20},
                  {"i": 1, "text": "ne", "startMs": 20, "endMs": 90}]
        al.apply_overrides(tokens, {"0": {"text": "N", "startMs": 2, "endMs": 18}})
        self.assertEqual((tokens[0]["startMs"], tokens[0]["endMs"]), (2, 18))
        self.assertEqual(tokens[1]["startMs"], 20)

    def test_an_override_for_a_word_that_moved_is_an_error(self):
        with self.assertRaises(ValueError):
            al.apply_overrides([{"i": 0, "text": "La", "startMs": 0, "endMs": 9}],
                               {"0": {"text": "N", "startMs": 2, "endMs": 18}})


class Validation(unittest.TestCase):
    def test_accepts_ordered_tokens(self):
        al.validate([{"i": 0, "startMs": 0, "endMs": 90}, {"i": 1, "startMs": 90, "endMs": 200}], 300)

    def test_rejects_overlap_and_overrun(self):
        with self.assertRaises(ValueError):
            al.validate([{"i": 0, "startMs": 0, "endMs": 100}, {"i": 1, "startMs": 90, "endMs": 200}], 300)
        with self.assertRaises(ValueError):
            al.validate([{"i": 0, "startMs": 0, "endMs": 400}], 300)


if __name__ == "__main__":
    unittest.main()
