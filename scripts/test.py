#!/usr/bin/env python3
"""Lance tous les tests : scripts Python, sprites, calculs C++, puis projet Godot (extension compilée requise)."""
from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = ROOT / "third_party/godot/Godot_v4.8-stable_linux.x86_64"


def run(title: str, *args: object) -> bool:
    print(f"\n=== {title}", flush=True)
    return subprocess.run([str(a) for a in args], cwd=ROOT).returncode == 0


def main() -> int:
    ok = run("Scripts", sys.executable, "-m", "unittest", "discover", "-s", "scripts/tests")
    ok &= run("Sprites", sys.executable, "-m", "unittest", "discover", "-s", "assets-src/tests")
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / "test_pose_math"
        ok &= run("C++ : compilation", "g++", "-std=c++20", "-Wall", "-Wextra", "-Werror",
                  "extension/tests/test_pose_math.cpp", "extension/src/pose_math.cpp", "-o", binary) and run("C++", binary)
    ok &= run("Godot : import", GODOT, "--headless", "--path", "game", "--import", "--quiet")
    ok &= run("Godot", GODOT, "--headless", "--path", "game", "-s", "addons/gut/gut_cmdln.gd")
    print("\nTous les tests passent." if ok else "\nÉCHEC", flush=True)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
