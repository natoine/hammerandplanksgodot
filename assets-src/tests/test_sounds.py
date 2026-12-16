"""Bruitages : reproductibles, audibles, sans saturation ni claquement final."""
import sys
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import build_sounds as bs


class Sounds(unittest.TestCase):
    def test_same_files_as_committed(self):
        import wave
        for name, sound in bs.build().items():
            with wave.open(str(bs.OUT / f"{name}.wav")) as file:
                saved = np.frombuffer(file.readframes(file.getnframes()), "<i2")
            self.assertEqual(saved.size, sound.size, name)
            self.assertLessEqual(np.abs(saved.astype(int) - bs.finish(sound)).max(), 2, name)

    def test_level_and_end(self):
        for name, sound in bs.build().items():
            samples = bs.finish(sound).astype(float) / 32767
            self.assertAlmostEqual(np.abs(samples).max(), 0.8, delta=0.05, msg=name)
            self.assertLess(abs(samples[-1]), 0.001, name)
            self.assertLess(abs(samples[0]), 0.1, name)


if __name__ == "__main__":
    unittest.main()
