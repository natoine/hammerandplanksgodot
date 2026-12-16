#!/usr/bin/env python3
"""Fabrique les planches de sprites du jeu à partir des modèles 3D de l'ancien jeu Unity.

    .venv/bin/python assets-src/build_sprites.py                  # tout (Blender requis)
    .venv/bin/python assets-src/build_sprites.py --only skiff     # un ou plusieurs modèles

Les modèles sont lus dans ../HammerAndPlanks, sans y écrire. Réglages : assets-src/catalog.json.
Résultat : game/assets/sprites/*.png et sprites.json.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import tempfile
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "assets-src/catalog.json"
RENDERER = ROOT / "assets-src/blender/render_sprites.py"
OUT = ROOT / "game/assets/sprites"
UNITY = ROOT.parent / "HammerAndPlanks/Assets"
KOTLIN_BOAT = ROOT.parent / "hammerAndPlanks/assets/boats/player"
COLUMNS = 8


def select(items: list[dict], only: list[str] | None) -> list[dict]:
    names = [item["name"] for item in items]
    if len(set(names)) != len(names):
        raise ValueError("noms en double dans le catalogue")
    if not only:
        return items
    if unknown := set(only) - set(names):
        raise ValueError(f"modèles inconnus : {', '.join(sorted(unknown))}")
    return [item for item in items if item["name"] in only]


def make_sheet(frames: list[np.ndarray]) -> np.ndarray:
    """Assemble des images RGBA carrées de même taille, 8 par ligne."""
    if not frames or any(f.shape != frames[0].shape or f.shape[2:] != (4,) for f in frames):
        raise ValueError("images absentes, de tailles différentes ou sans transparence")
    columns = min(COLUMNS, len(frames))
    rows = -(-len(frames) // columns)
    h, w = frames[0].shape[:2]
    sheet = np.zeros((rows * h, columns * w, 4), np.uint8)
    for i, frame in enumerate(frames):
        y, x = divmod(i, columns)
        sheet[y * h:(y + 1) * h, x * w:(x + 1) * w] = frame
    return sheet


def read_frames(folder: Path, prefix: str, count: int) -> list[np.ndarray]:
    frames = []
    for i in range(count):
        image = cv2.imread(str(folder / f"{prefix}_{i:02d}.png"), cv2.IMREAD_UNCHANGED)
        if image is None or not image[..., 3].any():
            raise SystemExit(f"rendu absent ou vide : {prefix}, image {i}")
        frames.append(image)
    return frames


def save(name: str, frames: list[np.ndarray], group: str, density: float, origin: list[float]) -> dict:
    sheet = make_sheet(frames)
    OUT.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(OUT / f"{name}.png"), sheet, [cv2.IMWRITE_PNG_COMPRESSION, 9])
    size = frames[0].shape[0]
    return {"group": group, "frames": len(frames), "columns": sheet.shape[1] // size, "size": size,
            "px_per_unit": density, "origin": origin}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", nargs="+", metavar="NOM")
    args = parser.parse_args()
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    boat = catalog["player"]
    only = [n for n in args.only or [] if n != "player"]
    items = [] if args.only == ["player"] else select(catalog["items"], only)
    index = OUT / "sprites.json"
    sprites = json.loads(index.read_text(encoding="utf-8")) if args.only and index.exists() else {}
    if not args.only or "player" in args.only:
        frames = read_frames(KOTLIN_BOAT, boat["prefix"], boat["angles"])
        sprites["player"] = save("player", frames, "player", boat["px_per_unit"], boat["origin"])
    with tempfile.TemporaryDirectory() as tmp:
        request = {**catalog["render"], "items": items, "source": str(UNITY), "out": tmp}
        path = Path(tmp) / "demande.json"
        path.write_text(json.dumps(request), encoding="utf-8")
        if items:
            subprocess.run(["blender", "-b", "--python-exit-code", "1", "--python", RENDERER, "--", path],
                           check=True, stdout=subprocess.DEVNULL)
        for item in items:
            frames = read_frames(Path(tmp), item["name"], item["angles"])
            sprites[item["name"]] = save(item["name"], frames, item["group"], request["px_per_unit"], [0, 0])
    index.write_text(json.dumps(dict(sorted(sprites.items())), indent=1) + "\n", encoding="utf-8")
    print(f"{len(items)} modèles rendus, {len(sprites)} sprites dans {index.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
