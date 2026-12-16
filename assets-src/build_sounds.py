#!/usr/bin/env python3
"""Fabrique les bruitages du jeu par synthèse (bruit filtré et sinus) : aucun enregistrement, donc aucun droit tiers.

    .venv/bin/python assets-src/build_sounds.py

Le résultat est reproductible : même graine, mêmes fichiers.
"""
from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "game/assets/sounds"


def timeline(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * RATE)) / RATE


def noise(rng: np.random.Generator, t: np.ndarray, low: float, high: float) -> np.ndarray:
    """Bruit limité à la bande [low, high] en Hz, d'amplitude maximale 1."""
    spectrum = np.fft.rfft(rng.standard_normal(t.size))
    f = np.fft.rfftfreq(t.size, 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(f, 1e-6)) ** 4) / (1 + (f / high) ** 4)
    out = np.fft.irfft(spectrum, t.size)
    return out / np.abs(out).max()


def decay(t: np.ndarray, time: float, attack: float = 0.002) -> np.ndarray:
    return np.minimum(t / attack, 1) * np.exp(-t / time)


def sweep(t: np.ndarray, start: float, end: float, time: float) -> np.ndarray:
    """Sinus dont la fréquence glisse de start vers end."""
    return np.sin(2 * np.pi * np.cumsum(end + (start - end) * np.exp(-t / time)) / RATE)


def build() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(1717)
    t = timeline(0.9)
    cannon = sweep(t, 150, 42, 0.06) * decay(t, 0.18) + 0.7 * noise(rng, t, 80, 1400) * decay(t, 0.12)
    t = timeline(0.35)
    hit = noise(rng, t, 250, 3200) * decay(t, 0.04) + 0.6 * sweep(t, 320, 130, 0.03) * decay(t, 0.06)
    t = timeline(0.6)
    miss = noise(rng, t, 500, 4500) * decay(t, 0.13, 0.03)
    t = timeline(1.6)
    explosion = sweep(t, 95, 30, 0.15) * decay(t, 0.4) + noise(rng, t, 30, 900) * decay(t, 0.38, 0.005)
    t = timeline(0.8)
    crash = sum(noise(rng, t, 150, 2200) * decay(np.maximum(t - at, 0), 0.06) * (t >= at) * gain
                for at, gain in [(0, 1), (0.07, 0.7), (0.17, 0.5), (0.3, 0.3)])
    t = timeline(1.5)
    wobble = np.sin(2 * np.pi * (5 * t + 3 * t**2)) * 0.5 + 0.5
    sink = noise(rng, t, 120, 700) * wobble * decay(t, 0.6, 0.15) + 0.4 * sweep(t, 180, 60, 0.6) * wobble * decay(t, 0.5, 0.1)
    t = timeline(0.35)
    flame = noise(rng, t, 200, 1500) * np.sin(np.pi * t / t[-1]) ** 2
    t = timeline(0.3)
    repair = sum(np.sin(2 * np.pi * f * t) * decay(np.maximum(t - at, 0), 0.03) * (t >= at)
                 for at, f in [(0, 880), (0.12, 1100)])
    t = timeline(0.5)
    pickup = sum(np.sin(2 * np.pi * f * t) * decay(np.maximum(t - at, 0), 0.12) * (t >= at)
                 for at, f in [(0, 659.3), (0.08, 987.8)])
    return {"cannon": cannon, "hit": hit, "miss": miss, "explosion": explosion, "crash": crash, "sink": sink,
            "flame": flame, "repair": repair, "pickup": pickup}


def finish(sound: np.ndarray) -> np.ndarray:
    """Crête à 0,8, et 10 ms de fondu final contre le claquement."""
    fade = np.minimum(np.arange(sound.size)[::-1] / (0.01 * RATE), 1)
    return (sound / np.abs(sound).max() * 0.8 * fade * 32767).astype("<i2")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, sound in build().items():
        with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(finish(sound).tobytes())
        print(f"{name}.wav")


if __name__ == "__main__":
    main()
