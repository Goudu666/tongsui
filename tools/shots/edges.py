#!/usr/bin/env python3
"""人和背景分不分得开：沿着两个人的轮廓一段一段比里外的明度（Lab 的 L），差不到 10 就算「糊在一起」。
先拍：godot … -s ../tools/shots/scene3d.gd -- --scene=* --film=1 --masks --shots=表.json --out=目录
再量：python3 tools/shots/edges.py 目录 [另一个目录]   两个目录就并排比（改前、改后）
量法和 12-24 那份读书笔记里的「轮廓丢失」一样，及格线是中位数 15% 以下。"""
import os
import sys

import cv2
import numpy as np

WIDE = 960


def lost(shot: str, mask: str) -> tuple[float, float]:
    """(轮廓丢失几成, 人里外的明度差中位数)"""
    im = cv2.imread(shot)
    h = round(im.shape[0] * WIDE / im.shape[1])
    lab = cv2.cvtColor(cv2.resize(im, (WIDE, h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255, cv2.COLOR_BGR2Lab)
    m = cv2.resize(cv2.imread(mask), (WIDE, h), interpolation=cv2.INTER_NEAREST).astype(int)
    fig = ~((m[..., 0] > 200) & (m[..., 1] < 60) & (m[..., 2] > 200))
    fig = cv2.erode(fig.astype(np.uint8), np.ones((3, 3)))
    light = cv2.blur(lab[..., 0], (5, 5))
    dist = cv2.distanceTransform(fig, cv2.DIST_L2, 5) - cv2.distanceTransform(1 - fig, cv2.DIST_L2, 5)
    nx, ny = cv2.Sobel(dist, cv2.CV_32F, 1, 0), cv2.Sobel(dist, cv2.CV_32F, 0, 1)
    gaps = []
    for c in cv2.findContours(fig, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0]:
        if len(c) < 80:
            continue
        for x, y in c[::3, 0]:
            n = np.hypot(nx[y, x], ny[y, x]) + 1e-6
            u, v = nx[y, x] / n, ny[y, x] / n
            inside = light[int(np.clip(y + v * 6, 0, h - 1)), int(np.clip(x + u * 6, 0, WIDE - 1))]
            outside = light[int(np.clip(y - v * 8, 0, h - 1)), int(np.clip(x - u * 8, 0, WIDE - 1))]
            gaps.append(abs(inside - outside))
    g = np.array(gaps)
    return float((g < 10).mean()), float(np.median(g))


def main() -> None:
    dirs = sys.argv[1:]
    names = sorted(n for n in os.listdir(dirs[0]) if os.path.exists(f"{dirs[0]}/{n}/mask.png"))
    rows = [[lost(f"{d}/{n}/0000.jpg", f"{d}/{n}/mask.png") for d in dirs] for n in names]
    for n, row in zip(names, rows):
        print(f"{n:22s}", "   ".join(f"丢 {a:4.0%} 差 {b:4.0f}" for a, b in row))
    print(f"{'中位数':19s}", "   ".join(f"丢 {np.median([r[k][0] for r in rows]):4.0%} 差 {np.median([r[k][1] for r in rows]):4.0f}" for k in range(len(dirs))))


if __name__ == "__main__":
    main()
