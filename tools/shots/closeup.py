"""给近景打分：python3 tools/shots/closeup.py 旧目录 新目录
两边都是 figures3d.gd --id --close --plain --size=900x900 --yaw=25 拍的（纯绿底，一人一张，名字一样）。

  毛边   剪影边上比四个像素还细的碎条和细缝，占剪影边长的几成。梢头该是尖的，不该是锯齿和毛刺
  划痕   头发里一两个像素的碎亮暗，和成束的大明暗比，占几成。小：看得见束；大：一头白噪点
  起伏   脸上照到光的那一片，从最暗到最亮差多少（0 到 255，抹匀了再量，去掉两头各 5%）。零就是一张平纸
"""
import glob
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd


def score(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g > 150) & (g - np.maximum(r, b) > 60)
    lum = a @ np.array([.30, .55, .15], np.float32)
    skin = ~bg & (r > 150) & (r - b > 14) & (r - g > 26) & (r - g < 125)
    skin = nd.binary_opening(skin, iterations=3)
    lab, n = nd.label(skin)
    face = lab == 1 + np.argmax(nd.sum(skin, lab, range(1, n + 1)))
    ys = np.where(face.any(1))[0]
    chin = ys[-1]
    body = ~bg
    body[chin:] = False
    ball = np.hypot(*np.mgrid[-2:3, -2:3]) <= 2.3
    thin = (nd.binary_closing(body, ball) & ~body) | (body & ~nd.binary_opening(body, ball))
    thin[chin - 4:] = False
    rim = body & ~nd.binary_erosion(body)
    frizz = thin.sum() / max(rim[:chin - 4].sum(), 1)
    hair = nd.binary_erosion(body & ~nd.binary_dilation(skin, iterations=4), iterations=8)
    hair[ys[0] + int(.45 * (chin - ys[0])):] = False          # 眼睛往上，躲开五官和领子
    f = lum - nd.gaussian_filter(lum, 1.2)
    m = nd.gaussian_filter(lum, 1.2) - nd.gaussian_filter(lum, 14)
    scratch = f[hair].std() / max(m[hair].std(), 1e-3)
    in_ = nd.binary_erosion(face, iterations=6)
    w = in_.astype(np.float32)
    low = nd.gaussian_filter(lum * w, 5) / np.maximum(nd.gaussian_filter(w, 5), 1e-3)
    lit = in_ & (lum > np.percentile(lum[in_], 60) - 22)       # 明暗那一刀以内
    q = low[lit]
    return frizz * 100, scratch * 100, np.percentile(q, 95) - np.percentile(q, 5)


if __name__ == "__main__":
    A, B = sys.argv[1:3]
    out = []
    print("%-34s %18s %18s %18s" % ("", "毛边 %", "划痕 %", "起伏"))
    for p in sorted(glob.glob(os.path.join(A, "*.png"))):
        x, y = score(p), score(os.path.join(B, os.path.basename(p)))
        out.append((x, y))
        print("%-34s " % os.path.basename(p)[:-4] + " ".join("%7.1f -> %6.1f" % k for k in zip(x, y)))
    x, y = np.mean(out, 0)
    print("%-34s " % "平均" + " ".join("%7.1f -> %6.1f" % k for k in zip(x, y)))
