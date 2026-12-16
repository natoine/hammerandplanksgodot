"""Chaîne de pose de référence en Python : comparaison des modèles et images témoins pour l'extension C++.

Découpage, `cliff_cond` et passage en 3D portés de instanthmr/inference.py (InstantHMR, Apache-2.0,
https://github.com/Naturalpad-studio/InstantHMR, commit 6b187ea). Suivi de zone porté de RoiTracker.kt.
"""
from __future__ import annotations

import math
from pathlib import Path

import cv2
import numpy as np
import onnxruntime as ort

ort.set_default_logger_severity(3)

MEAN = np.array([0.485, 0.456, 0.406], np.float32)
STD = np.array([0.229, 0.224, 0.225], np.float32)
CROP_EXPAND = 1.2
FOCAL_DIAGONAL = 1.05
DETECTOR_TO_GT_BOX = 1 / 0.866
LEFT_SHOULDER, RIGHT_SHOULDER = 5, 6
UPPER_BODY = [0, 1, 2, 3, 4, 5, 6, 7, 8, 67, 68, 69]


def webgpu_options() -> ort.SessionOptions:
    import onnxruntime_ep_webgpu as webgpu

    if not any(d.ep_name == webgpu.get_ep_name() for d in ort.get_ep_devices()):
        ort.register_execution_provider_library("webgpu", webgpu.get_library_path())
    devices = [d for d in ort.get_ep_devices() if d.ep_name == webgpu.get_ep_name()]
    options = ort.SessionOptions()
    options.add_provider_for_devices(devices[:1], {})
    return options


def session(path: Path, gpu: bool, threads: int) -> ort.InferenceSession:
    if gpu:
        return ort.InferenceSession(str(path), webgpu_options())
    options = ort.SessionOptions()
    options.intra_op_num_threads = threads
    return ort.InferenceSession(str(path), options, providers=["CPUExecutionProvider"])


class RoiTracker:
    """La boîte de l'image suivante est déduite des points du haut du corps ; image entière au départ."""

    def __init__(self, margin=0.35, smoothing=0.5, min_side=0.15):
        self.margin, self.smoothing, self.min_side, self.box = margin, smoothing, min_side, None

    def current(self, w: int, h: int) -> np.ndarray:
        return np.array([0, 0, w, h], np.float64) if self.box is None else self.box

    def update(self, joints: np.ndarray, w: int, h: int) -> None:
        p = joints[UPPER_BODY].astype(np.float64)
        if not np.isfinite(p).all():
            self.box = None
            return
        (x1, y1), (x2, y2) = p.min(0), p.max(0)
        side = max(x2 - x1, y2 - y1)
        if side < self.min_side * min(w, h) or not (0 <= (x1 + x2) / 2 <= w and 0 <= (y1 + y2) / 2 <= h):
            self.box = None
            return
        m = side * self.margin
        new = np.array([x1 - m, y1 - m, x2 + m, y2 + 2 * m])
        self.box = new if self.box is None else self.box + (new - self.box) * self.smoothing


class PoseModel:
    def __init__(self, path: Path, body: Path, gpu: bool = False, threads: int = 4):
        self.net = session(path, gpu, threads)
        meta = self.net.get_modelmeta().custom_metadata_map
        self.size = int(meta.get("image_size", 224))
        # L'ancien modèle n'a pas de métadonnées et attend un vecteur CLIFF en pixels normalisés.
        self.cliff_focal = meta.get("cliff_focal", "false") == "true"
        self.crops = int(meta.get("crops", 0))
        self.scales = [float(s) for s in meta["crop_scales"].split(",")] if self.crops else [1.0]
        self.has_3d = any(o.name == "joints_3d" for o in self.net.get_outputs())
        # Le corps reste sur le processeur : 2 ms, plus rapide que sur GPU.
        self.body = None if self.has_3d else session(body, False, threads)

    def crop(self, image: np.ndarray, box: np.ndarray, scale: float, focal: float):
        h, w = image.shape[:2]
        x1, y1, x2, y2 = box
        cx, cy, size = (x1 + x2) / 2, (y1 + y2) / 2, max(x2 - x1, y2 - y1) * scale
        if self.cliff_focal:
            cliff = [math.atan((cx - w / 2) / focal), math.atan((cy - h / 2) / focal), size / focal]
        else:
            cliff = [2 * cx / w - 1, 2 * cy / h - 1, size / max(w, h)]
        side = size * CROP_EXPAND
        ix1, iy1 = math.floor(cx - side / 2), math.floor(cy - side / 2)
        ix2, iy2 = math.ceil(cx - side / 2 + side), math.ceil(cy - side / 2 + side)
        s = self.size
        sx, sy = (ix2 - ix1) / s, (iy2 - iy1) / s
        m = np.array([[sx, 0, ix1 + 0.5 * sx - 0.5], [0, sy, iy1 + 0.5 * sy - 0.5]])
        out = cv2.warpAffine(image, m, (s, s), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP,
                             borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0))
        return out, cliff, (ix1, iy1, ix2 - ix1, iy2 - iy1)

    def run(self, rgb: np.ndarray, box: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        """Points 3D (70, 3) en mètres et points 2D (70, 2) en pixels de l'image."""
        h, w = rgb.shape[:2]
        focal = FOCAL_DIAGONAL * math.hypot(w, h)
        if self.crops:
            center, half = (box[:2] + box[2:]) / 2, (box[2:] - box[:2]) * DETECTOR_TO_GT_BOX / 2
            box = np.concatenate([center - half, center + half])
        crops, cliffs, squares = zip(*(self.crop(rgb, box, s, focal) for s in self.scales))
        feeds = {"cliff_cond": np.array(cliffs, np.float32)}
        if self.crops:
            feeds |= {"image": np.stack(crops), "crop_box": np.array(squares, np.float32),
                      "cam": np.array([[focal, w / 2, h / 2]], np.float32)}
        else:
            feeds["image"] = ((crops[0].astype(np.float32) / 255 - MEAN) / STD).transpose(2, 0, 1)[None]
        names = ["mhr_params", "shape_params", "joints_2d"] + (["joints_3d"] if self.has_3d else [])
        out = dict(zip(names, self.net.run(names, feeds)))
        j2d = out["joints_2d"][0]
        if not self.crops:
            x, y, sw, sh = squares[0]
            j2d = (j2d + 1) * 0.5 * np.array([sw, sh]) + np.array([x, y])
        j3d = out["joints_3d"] if self.has_3d else self.body.run(
            ["joints_3d"], {k: out[k] for k in ("mhr_params", "shape_params")})[0]
        return j3d[0], j2d


def tilt_deg(joints: np.ndarray) -> float:
    """Inclinaison de la ligne des épaules, positive vers la droite du joueur ; NaN si peu fiable (voir BodyTilt.kt)."""
    d = joints[LEFT_SHOULDER] - joints[RIGHT_SHOULDER]
    planar, length = math.hypot(d[0], d[1]), float(np.linalg.norm(d))
    if not np.isfinite(d).all() or length == 0 or planar / length < 0.5 or d[0] <= 0:
        return math.nan
    return -math.degrees(math.atan2(d[1], d[0]))
