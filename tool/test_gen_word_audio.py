"""Run: .align_venv/ctc/bin/python -m unittest tool/test_gen_word_audio.py"""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_word_audio as g


def take(**kw):
    return {**dict(lesson=1, i=0, text="amiko", before=0, after=0, ms=500, score=-0.05), **kw}


class BestTake(unittest.TestCase):
    def test_prefers_a_take_with_pauses_around_it(self):
        a, b = take(i=1), take(i=2, before=200, after=200)
        self.assertEqual(g.best_take([a, b])["i"], 2)

    def test_prefers_a_clearly_recognised_take(self):
        a, b = take(i=1, score=-2.5, before=200, after=200), take(i=2)
        self.assertEqual(g.best_take([a, b])["i"], 2)

    def test_avoids_a_rushed_take(self):
        a, b = take(i=1, ms=180), take(i=2, ms=500)
        self.assertEqual(g.best_take([a, b])["i"], 2)

    def test_avoids_a_performed_stammer_unless_it_is_the_only_take(self):
        a, b = take(i=345, lesson=12, before=200, after=200), take(i=2)
        self.assertEqual(g.best_take([a, b])["i"], 2)
        self.assertEqual(g.best_take([a])["i"], 345)


class HeardCheck(unittest.TestCase):
    def test_first_ranked_take_heard_as_the_word_wins(self):
        a = take(i=1, before=200, after=200)  # ranks first, but mumbled
        b = take(i=2)
        heard = {1: "amikoo", 2: "amiko"}
        self.assertEqual(g.choose([a, b], lambda t: heard[t["i"]])["i"], 2)

    def test_takes_are_tried_in_rank_order(self):
        a, b, c = take(i=1, before=200, after=200), take(i=2), take(i=3, ms=180)
        asked = []
        g.choose([c, b, a], lambda t: asked.append(t["i"]) or "amiko")
        self.assertEqual(asked, [1])

    def test_with_no_exact_take_the_closest_wins(self):
        a, b = take(i=1, before=200, after=200), take(i=2)
        heard = {1: "xmiko", 2: "amikoj"}
        self.assertEqual(g.choose([a, b], lambda t: heard[t["i"]])["i"], 2)
        self.assertEqual(g.choose([a, b], lambda t: heard[t["i"]], tries=1)["i"], 1)


class Cut(unittest.TestCase):
    def test_clip_starts_and_ends_in_silence_at_an_even_level(self):
        sr = g.SR
        x = 0.05 * np.sin(2 * np.pi * 300 * np.arange(sr) / sr).astype(np.float32)
        c = g.cut(x, 200, 600)
        self.assertEqual(len(c), sr * 400 // 1000)
        self.assertLess(abs(c[0]), 1e-3)
        self.assertLess(abs(c[-1]), 1e-3)
        self.assertAlmostEqual(np.abs(c).max(), g.PEAK, delta=0.02)


if __name__ == "__main__":
    unittest.main()
