#!/usr/bin/env python3
"""Compile l'extension de pose et copie les bibliothèques nécessaires à côté d'elle.

    .venv/bin/python scripts/build.py                     # Linux, pour l'éditeur et les tests
    .venv/bin/python scripts/build.py --platform windows  # Windows, compilé depuis Linux
    .venv/bin/python scripts/build.py --release           # version optimisée, pour l'export
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
THIRD = ROOT / "third_party"
BUILD = ROOT / "build"
SDL = THIRD / "sdl3-source/SDL3-3.4.22"
MINGW = THIRD / "llvm-mingw/llvm-mingw-20261215-ucrt-ubuntu-22.04-x86_64"
BIN = ROOT / "game/addons/hap_pose/bin"
RUNTIME = {
    "linux": [THIRD / "onnxruntime-linux/onnxruntime-linux-x64-1.32.0/lib/libonnxruntime.so.1.32.0",
              THIRD / "webgpu-ep-linux/onnxruntime_ep_webgpu/libonnxruntime_providers_webgpu.so"],
    "windows": [THIRD / "onnxruntime-windows/onnxruntime-win-x64-1.32.0/lib/onnxruntime.dll",
                THIRD / "webgpu-ep-windows/onnxruntime_ep_webgpu/onnxruntime_providers_webgpu.dll",
                THIRD / "webgpu-ep-windows/onnxruntime_ep_webgpu/dxcompiler.dll"],
}
TOOLS = Path(sys.executable).parent  # cmake et scons du même environnement Python


def run(*args: object, env: dict | None = None) -> None:
    subprocess.run([str(a) for a in args], check=True, env=env)


def build_sdl(platform: str) -> None:
    """SDL3 statique, réduit à la caméra. SDL exige son sous-système vidéo : on le garde sans aucun affichage."""
    out = BUILD / f"sdl3-{platform}"
    if list((out / "install/lib").glob("libSDL3*.a")):
        return
    off = ["AUDIO", "GPU", "RENDER", "X11", "WAYLAND", "KMSDRM", "OPENGL", "OPENGLES", "VULKAN", "OFFSCREEN",
           "DUMMYCAMERA", "JOYSTICK", "HAPTIC", "SENSOR", "POWER", "DIALOG", "TRAY", "HIDAPI",
           "PIPEWIRE", "DBUS", "IBUS", "LIBURING", "TESTS", "EXAMPLES", "TEST_LIBRARY", "SHARED", "INSTALL_DOCS"]
    flags = [f"-DSDL_{name}=OFF" for name in off] + ["-DSDL_STATIC=ON", "-DSDL_VIDEO=ON", "-DSDL_CAMERA=ON", "-DSDL_STATIC_PIC=ON",
             "-DSDL_UNIX_CONSOLE_BUILD=ON", "-DCMAKE_POSITION_INDEPENDENT_CODE=ON"]
    if platform == "windows":
        tool = MINGW / "bin/x86_64-w64-mingw32"
        flags += ["-DCMAKE_SYSTEM_NAME=Windows", f"-DCMAKE_C_COMPILER={tool}-clang", f"-DCMAKE_CXX_COMPILER={tool}-clang++",
                  f"-DCMAKE_RC_COMPILER={tool}-windres"]
    run(TOOLS / "cmake", "-S", SDL, "-B", out / "cmake", "-DCMAKE_BUILD_TYPE=Release", *flags,
        f"-DCMAKE_INSTALL_PREFIX={out / 'install'}", "-DCMAKE_INSTALL_LIBDIR=lib")
    config = next((out / "cmake").glob("include-config-*/build_config/SDL_build_config.h")).read_text()
    driver = "MEDIAFOUNDATION" if platform == "windows" else "V4L2"
    if f"#define SDL_CAMERA_DRIVER_{driver} 1" not in config:
        raise SystemExit(f"SDL3 configuré sans pilote de caméra {driver}")
    run(TOOLS / "cmake", "--build", out / "cmake", "--parallel", os.cpu_count())
    run(TOOLS / "cmake", "--install", out / "cmake")


def unregistered_classes(link_map: str) -> set[str]:
    """Classes Godot utilisées par la DLL Windows mais dont l'éditeur de liens a supprimé l'enregistrement."""
    used = set(re.findall(r"EngineClassRegistration<godot::(\w+)>::callback", link_map))
    if not used:
        raise ValueError("aucune classe Godot dans la carte de l'édition de liens")
    kept = re.findall(r"\(\.bss\$_ZN5godot\d+(\w+?)37_gde_engine_class_registration_helperE\)", link_map)
    return used - set(kept)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--platform", choices=["linux", "windows"], default="linux")
    parser.add_argument("--release", action="store_true")
    args = parser.parse_args()
    build_sdl(args.platform)
    options = [f"platform={args.platform}", "arch=x86_64", "disable_exceptions=no",
               f"target=template_{'release' if args.release else 'debug'}"]
    env = dict(os.environ)
    if args.platform == "windows":
        options += ["use_mingw=yes", "use_llvm=yes", f"mingw_prefix={MINGW}"]
        env["PATH"] = f"{MINGW / 'bin'}:{env['PATH']}"
    run(TOOLS / "scons", "-C", ROOT / "extension", f"-j{os.cpu_count()}", *options, env=env)
    if args.platform == "windows":
        link_map = BUILD / f"extension/windows.template_{'release' if args.release else 'debug'}.map"
        if missing := unregistered_classes(link_map.read_text(errors="replace")):
            raise SystemExit(f"classes Godot non enregistrées dans la DLL : {', '.join(sorted(missing))}")
    BIN.mkdir(parents=True, exist_ok=True)
    for library in RUNTIME[args.platform]:
        name = "libonnxruntime.so" if library.name.startswith("libonnxruntime.so") else library.name
        shutil.copy2(library, BIN / name)


if __name__ == "__main__":
    main()
