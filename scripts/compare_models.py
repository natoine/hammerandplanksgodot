#!/usr/bin/env python3
"""Compare la stabilité et la vitesse des modèles de pose sur des vidéos de personnes cadrées en buste.

    .venv/bin/python scripts/compare_models.py video1.webm video2.mp4 [--gpu] [--seconds 12]

Deux mesures de l'inclinaison des épaules, sans filtre :
- bruit : tremblement d'une image à l'autre sur la vidéo d'origine (degrés, écart type, mouvement lent retiré) ;
- suivi : la même vidéo est tournée d'un angle connu (sinus de ±20° en 4 s). Le gain idéal est 1 ; l'écart
  est l'erreur RMS (degrés) par rapport à l'angle imposé. Tourner l'image n'imite pas un corps qui se penche :
  un test avec de vrais joueurs reste nécessaire.
"""
from __future__ import annotations

import argparse
import math
import time
from pathlib import Path

import cv2
import numpy as np

from pose_reference import PoseModel, RoiTracker, tilt_deg

MODELS = Path(__file__).resolve().parent.parent / "models"
CANDIDATES = {"ancien": "compare/instanthmr.onnx", "medium-commercial": "instanthmr-medium-commercial.onnx",
              "commercial-fit1": "instanthmr-medium-commercial-fit1.onnx",
              "commercial-fit2": "instanthmr-medium-commercial-fit2.onnx"}


def read_frames(path: Path, start: float, seconds: float) -> tuple[list[np.ndarray], float]:
    """Images RGB ramenées à 480 lignes, comme une webcam, à 30 images/s au plus."""
    video = cv2.VideoCapture(str(path))
    if not video.isOpened():
        raise SystemExit(f"vidéo illisible : {path}")
    fps = video.get(cv2.CAP_PROP_FPS) or 30
    step = max(1, round(fps / 30))
    frames, i = [], 0
    while True:
        ok, bgr = video.read()
        if not ok or i / fps >= start + seconds:
            break
        if i / fps >= start and i % step == 0:
            h, w = bgr.shape[:2]
            frames.append(cv2.cvtColor(cv2.resize(bgr, (round(w * 480 / h), 480), interpolation=cv2.INTER_AREA),
                                       cv2.COLOR_BGR2RGB))
        i += 1
    if len(frames) < 30:
        raise SystemExit(f"moins de 30 images dans {path}")
    return frames, fps / step


def rotate(image: np.ndarray, degrees: float) -> np.ndarray:
    """Tourne l'image dans le sens horaire vu à l'écran pour un angle positif."""
    h, w = image.shape[:2]
    return cv2.warpAffine(image, cv2.getRotationMatrix2D((w / 2, h / 2), -degrees, 1), (w, h),
                          borderMode=cv2.BORDER_REPLICATE)


def run(model: PoseModel, frames, angles=None) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    tracker, t3, t2, ms = RoiTracker(), [], [], []
    for i, frame in enumerate(frames):
        if angles is not None:
            frame = rotate(frame, angles[i])
        h, w = frame.shape[:2]
        start = time.perf_counter()
        j3d, j2d = model.run(frame, tracker.current(w, h))
        tracker.update(j2d, w, h)
        ms.append((time.perf_counter() - start) * 1e3)
        t3.append(tilt_deg(j3d))
        t2.append(tilt_deg(np.column_stack([j2d, np.zeros(len(j2d))])))
    return np.array(t3), np.array(t2), np.array(ms)


def noise(tilt: np.ndarray) -> float:
    """Écart type du bruit, estimé sur les différences secondes : insensible aux mouvements lents."""
    d = tilt[2:] - 2 * tilt[1:-1] + tilt[:-2]
    return float(np.sqrt(np.nanmean(d ** 2) / 6))


def tracking(still: np.ndarray, rotated: np.ndarray, angles: np.ndarray) -> tuple[float, float]:
    delta = rotated - still
    ok = np.isfinite(delta)
    if ok.sum() < 10:
        return math.nan, math.nan
    sign = -1  # image tournée dans le sens horaire : l'épaule gauche du joueur (à droite de l'image) descend
    gain = float(np.polyfit(sign * angles[ok], delta[ok], 1)[0])
    return gain, float(np.sqrt(np.mean((delta[ok] - sign * angles[ok]) ** 2)))


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("videos", nargs="+", type=Path)
    p.add_argument("--gpu", action="store_true", help="WebGPU au lieu du processeur")
    p.add_argument("--threads", type=int, default=4)
    p.add_argument("--start", type=float, default=0)
    p.add_argument("--seconds", type=float, default=12)
    a = p.parse_args()
    print(f"{'vidéo':22} {'modèle':18} {'bruit 3D':>8} {'bruit 2D':>8} {'gain 3D':>8} {'écart 3D':>8} "
          f"{'gain 2D':>8} {'écart 2D':>8} {'perdues':>8} {'ms méd.':>8} {'ms p95':>7}")
    for video in a.videos:
        frames, fps = read_frames(video, a.start, a.seconds)
        angles = 20 * np.sin(2 * np.pi * np.arange(len(frames)) / fps / 4)
        for name, file in CANDIDATES.items():
            if not (MODELS / file).is_file():
                print(f"{name} absent : python3 scripts/fetch.py models compare")
                continue
            model = PoseModel(MODELS / file, MODELS / "mhr-body.onnx", a.gpu, a.threads)
            s3, s2, ms = run(model, frames)
            r3, r2, ms_r = run(model, frames, angles)
            g3, e3 = tracking(s3, r3, angles)
            g2, e2 = tracking(s2, r2, angles)
            lost = np.mean(~np.isfinite(np.concatenate([s3, r3])))
            t = np.concatenate([ms[5:], ms_r])
            print(f"{video.stem[:22]:22} {name:18} {noise(s3):8.2f} {noise(s2):8.2f} {g3:8.2f} {e3:8.2f} {g2:8.2f} "
                  f"{e2:8.2f} {lost:8.1%} {np.median(t):8.1f} {np.percentile(t, 95):7.1f}", flush=True)


if __name__ == "__main__":
    main()
