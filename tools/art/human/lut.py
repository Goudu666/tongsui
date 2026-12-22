"""预积分皮肤（Penner 2011）：横轴 N·L，纵轴曲率 1/r，查出光在皮下走过一圈以后各色剩多少。
六个高斯是 GPU Gems 3 第 14 章 d'Eon 与 Luebke 量的皮肤散射剖面（方差单位 mm²）。输出按 sRGB 编码，着色器在 sRGB 里合成。
  python3 tools/art/human/lut.py
"""
import os

import numpy as np
from PIL import Image

G = [(0.0064, (0.233, 0.455, 0.649)), (0.0484, (0.100, 0.336, 0.344)), (0.187, (0.118, 0.198, 0.0)),
     (0.567, (0.113, 0.007, 0.007)), (1.99, (0.358, 0.004, 0.0)), (7.41, (0.078, 0.0, 0.0))]


def lut(w=256, h=64):
    th = np.arccos(np.linspace(-1, 1, w))
    x = np.linspace(-np.pi, np.pi, 721)
    out = np.zeros((h, w, 3))
    for j in range(h):
        r = 1 / max(1e-3, (j + 0.5) / h / 8.0)              # 曲率 1 = 半径 8 毫米
        d = 2 * r * np.sin(np.abs(x) / 2)
        R = sum(np.exp(-d * d / (2 * v))[:, None] / (2 * np.pi * v) * np.array(c) for v, c in G)
        L = np.maximum(np.cos(th[:, None] + x[None]), 0)
        out[j] = (L[..., None] * R[None]).sum(1) / R.sum(0)
    return out


a = np.clip(lut(), 0, 1)
a = np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)
Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../client/art3d/figures/skin_lut.png"))
