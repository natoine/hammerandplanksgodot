#!/usr/bin/env python3
"""Exporte une version prête à copier sur un autre PC : jeu, bibliothèques, modèles et licences.

    .venv/bin/python scripts/export.py windows   # build/export/HammerAndPlanks-windows.zip
    .venv/bin/python scripts/export.py linux     # build/export/HammerAndPlanks-linux.zip

Prérequis : python3 scripts/fetch.py dev models windows
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

from build import ROOT, THIRD

GODOT = THIRD / "godot/Godot_v4.8-stable_linux.x86_64"
MODELS = ["instanthmr-medium-commercial.onnx", "mhr-body.onnx"]
LICENSES = {
    "Godot.txt": THIRD / "godot-legal/LICENSE.txt",
    "Godot-ThirdParty.txt": THIRD / "godot-legal/COPYRIGHT.txt",
    "InstantHMR-SAM.txt": ROOT / "models/LICENSE-SAM.txt",
    "ONNXRuntime.txt": THIRD / "onnxruntime-linux/onnxruntime-linux-x64-1.32.0/LICENSE",
    "ONNXRuntime-ThirdParty.txt": THIRD / "onnxruntime-linux/onnxruntime-linux-x64-1.32.0/ThirdPartyNotices.txt",
    "WebGPU-ThirdParty.txt": THIRD / "webgpu-ep-linux/onnxruntime_ep_webgpu-0.6.0.dist-info/licenses/ThirdPartyNotices.txt",
    "SDL3.txt": THIRD / "sdl3-source/SDL3-3.4.22/LICENSE.txt",
    "godot-cpp.txt": THIRD / "godot-cpp/LICENSE.md",
    "Nunito-OFL.txt": ROOT / "game/assets/fonts/Nunito-OFL.txt",
    "PirataOne-OFL.txt": ROOT / "game/assets/fonts/PirataOne-OFL.txt",
    "MaterialIcons-Apache.txt": ROOT / "game/assets/ui/MaterialIcons-LICENSE.txt",
    "webgl-noise-MIT.txt": ROOT / "game/sea/webgl-noise-LICENSE.txt",
}
# Mesures automatiques du jeu piloté par le corps : processeur puis carte graphique.
MEASURE_BAT = """@echo off
cd /d "%~dp0"
echo Webcam allumee pendant environ 40 secondes. Placez-vous face a elle.
HammerAndPlanks.console.exe -- --mode=motion --bench=15 --cpu > mesures-processeur.txt 2>&1
HammerAndPlanks.console.exe -- --mode=motion --bench=15 --gpu > mesures-carte-graphique.txt 2>&1
type mesures-processeur.txt mesures-carte-graphique.txt
pause
"""


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("platform", choices=["windows", "linux"])
    platform = parser.parse_args().platform
    subprocess.run([sys.executable, ROOT / "scripts/build.py", "--platform", platform, "--release"], check=True)
    out = ROOT / f"build/export/{platform}/HammerAndPlanks"
    shutil.rmtree(out.parent, ignore_errors=True)
    out.mkdir(parents=True)
    executable = out / ("HammerAndPlanks.exe" if platform == "windows" else "HammerAndPlanks")
    subprocess.run([GODOT, "--headless", "--path", ROOT / "game", "--import"], check=True)
    subprocess.run([GODOT, "--headless", "--path", ROOT / "game", "--export-release", platform.capitalize(), executable],
                   check=True)
    if not executable.is_file():
        raise SystemExit("export Godot sans exécutable")
    (out / "models").mkdir()
    for name in MODELS:
        shutil.copy2(ROOT / "models" / name, out / "models" / name)
    (out / "licenses").mkdir()
    for name, source in LICENSES.items():
        shutil.copy2(source, out / "licenses" / name)
    if platform == "windows":
        (out / "mesures.bat").write_text(MEASURE_BAT, encoding="ascii", newline="\r\n")
    archive = shutil.make_archive(str(ROOT / f"build/export/HammerAndPlanks-{platform}"), "zip", out.parent, out.name)
    print(archive)


if __name__ == "__main__":
    main()
