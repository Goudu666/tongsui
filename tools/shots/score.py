#!/usr/bin/env python3
"""给场景截图打分：一张图七个数，外加一个总分。每个数从哪本书来、多少算好，写在 docs/SCENE_CRAFT.md。

    python3 tools/shots/score.py 图或目录 …                 # 一张一行，最后按图（文件名去掉 _数字）平均、从弱到强排
    python3 tools/shots/score.py --json 出.json 目录 …
    python3 tools/shots/score.py --notan /tmp/看 目录 …      # 顺手存一份三阶明度小样（眯着眼看的样子）

只看成片的像素，不管怎么渲染出来的；拿来比前后两版时要同一个机位、同一个钟点。
数字只管得了「有没有」，管不了「好不好看」：挑弱的用它，拍板还得看图。
"""
import json
import os
import re
import sys

import numpy as np
from PIL import Image, ImageFilter

W, H = 480, 270
# 名字 → (满分的下限, 满分的上限, 往下掉到 0 分, 往上掉到 0 分, 权重)
MARKS = {
    "三阶": (0.90, 1.00, 0.72, 9.0, 1.5),     # 糊掉细节以后，三块明度说得清这张图几成
    "大块": (0.30, 0.75, 0.10, 0.98, 1.0),    # 三阶小样里最大的两块连片占多少
    "光比": (2.0, 4.6, 0.7, 7.0, 1.5),        # 亮处比暗处亮几档（一档翻一倍）
    "冷暖": (12.0, 48.0, 0.0, 80.0, 1.5),     # 亮部和暗部在黄蓝、红绿上差多远（Lab）
    "颜色": (33.0, 82.0, 12.0, 125.0, 1.0),   # Hasler–Süsstrunk 色彩丰富度
    "歇眼": (0.34, 0.66, 0.12, 0.92, 1.0),    # 多少面积是安静的
    "聚拢": (1.25, 3.2, 0.7, 6.0, 1.5),       # 当中那块的细节比四边密几倍
}


def lab(rgb):
    c = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]])
    xyz = xyz / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1), xyz[..., 1]


def three(L):
    """把明度切成三块，切在哪儿让块里头最齐（三类 Otsu）。回每块的界和说得清几成"""
    h, _ = np.histogram(L, 64, (0, 100))
    p = h / h.sum()
    x = (np.arange(64) + 0.5) * 100 / 64
    P, M, S = np.cumsum(p), np.cumsum(p * x), np.cumsum(p * x * x)
    whole = S[-1] - M[-1] ** 2
    P0, M0, S0 = np.r_[0, P], np.r_[0, M], np.r_[0, S]

    def inside(a, b):
        w = P0[b] - P0[a]
        return np.where(w > 1e-9, (S0[b] - S0[a]) - (M0[b] - M0[a]) ** 2 / np.maximum(w, 1e-9), 0.0)

    i, j = np.meshgrid(np.arange(1, 63), np.arange(2, 64), indexing="ij")
    cost = np.where(j > i, inside(0, i) + inside(i, j) + inside(j, 64), 1e9)
    k = np.unravel_index(cost.argmin(), cost.shape)
    return x[i[k] - 1] + 0.78, x[j[k] - 1] + 0.78, 1 - cost[k] / max(whole, 1e-6)


def blobs(m):
    """连片：四邻，两遍扫。回各片的像素数，从大到小"""
    par = [0]
    lab_ = np.zeros(m.shape, int)

    def root(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a

    for y in range(m.shape[0]):
        for x in range(m.shape[1]):
            v = m[y, x]
            up = lab_[y - 1, x] if y and m[y - 1, x] == v else 0
            le = lab_[y, x - 1] if x and m[y, x - 1] == v else 0
            if up and le:
                a, b = root(up), root(le)
                par[max(a, b)] = min(a, b)
                lab_[y, x] = min(a, b)
            elif up or le:
                lab_[y, x] = up or le
            else:
                par.append(len(par))
                lab_[y, x] = len(par) - 1
    r = np.array([root(i) for i in range(len(par))])[lab_]
    return np.sort(np.unique(r, return_counts=True)[1])[::-1]


def measure(path, notan=""):
    im = Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS)
    rgb = np.asarray(im, float) / 255
    L, Y = lab(rgb)
    soft = np.asarray(im.filter(ImageFilter.GaussianBlur(W / 80)), float) / 255
    Ls, Ys = lab(soft)
    a, b, told = three(Ls[..., 0])
    tone = (Ls[..., 0] > a).astype(int) + (Ls[..., 0] > b)
    small = tone[::4, ::4]
    big = blobs(small)[:2].sum() / small.size
    lo, hi = np.percentile(Ys, [8, 92])
    ratio = np.log2((hi + 0.004) / (lo + 0.004))
    dark, light = Ls[tone == 0], Ls[tone == 2]
    warm = float(np.hypot(*(light[:, 1:].mean(0) - dark[:, 1:].mean(0)))) if len(dark) and len(light) else 0.0
    r, g, bl = (rgb * 255).transpose(2, 0, 1)
    rg, yb = r - g, (r + g) / 2 - bl
    vivid = np.hypot(rg.std(), yb.std()) + 0.3 * np.hypot(rg.mean(), yb.mean())
    lum = L[..., 0]
    edge = np.hypot(np.diff(lum, axis=1)[:-1], np.diff(lum, axis=0)[:, :-1])
    t = edge[: H // 15 * 15 - 15, : W // 15 * 15 - 15]
    t = t.reshape(t.shape[0] // 15, 15, t.shape[1] // 15, 15).mean((1, 3))
    calm = float((t < 1.6).mean())
    gy, gx = t.shape
    mid = t[gy // 4: gy - gy // 8, gx // 4: gx - gx // 4]
    rim = np.concatenate([t[:, : gx // 6].ravel(), t[:, -(gx // 6):].ravel(), t[: gy // 7].ravel()])
    if notan:
        os.makedirs(notan, exist_ok=True)
        ramp = np.array([28, 128, 236], np.uint8)
        Image.fromarray(ramp[tone]).save(os.path.join(notan, os.path.basename(path).rsplit(".", 1)[0] + ".png"))
    out = {"三阶": told, "大块": big, "光比": ratio, "冷暖": warm, "颜色": vivid, "歇眼": calm, "聚拢": mid.mean() / (rim.mean() + 0.35)}
    return {k: float(v) for k, v in out.items()}


def mark(m):
    """每项 0 到 10，再按权重平均"""
    pts = {}
    for k, (lo, hi, zero, top, w) in MARKS.items():
        v = m[k]
        s = 1.0 if lo <= v <= hi else ((v - zero) / (lo - zero) if v < lo else (top - v) / (top - hi))
        pts[k] = 10 * min(1.0, max(0.0, s))
    return sum(pts[k] * MARKS[k][4] for k in pts) / sum(x[4] for x in MARKS.values()), pts


def main():
    args, out, notan, files = sys.argv[1:], "", "", []
    while args:
        a = args.pop(0)
        if a == "--json":
            out = args.pop(0)
        elif a == "--notan":
            notan = args.pop(0)
        elif os.path.isdir(a):
            files += sorted(os.path.join(a, f) for f in os.listdir(a) if f.lower().endswith((".png", ".jpg", ".webp")))
        else:
            files.append(a)
    rows, sums = {}, {}
    print("%-14s %5s  %s" % ("图", "总分", "  ".join(MARKS)))
    for f in files:
        name = os.path.basename(f).rsplit(".", 1)[0]
        m = measure(f, notan)
        s, pts = mark(m)
        rows[name] = {"总分": round(s, 2), "量": {k: round(v, 3) for k, v in m.items()}, "分": {k: round(v, 1) for k, v in pts.items()}}
        sums.setdefault(re.sub(r"_\d+$", "", name), []).append((s, pts))
        print("%-14s %5.2f  %s" % (name, s, "  ".join("%5.2f" % m[k] for k in MARKS)))
    print("\n按图，从弱到强：")
    for n, l in sorted(sums.items(), key=lambda kv: np.mean([x[0] for x in kv[1]])):
        weak = sorted(MARKS, key=lambda k: np.mean([x[1][k] for x in l]))[:3]
        print("%-12s %5.2f  最欠：%s" % (n, np.mean([x[0] for x in l]), "、".join("%s %.1f" % (k, np.mean([x[1][k] for x in l])) for k in weak)))
    if rows:
        print("平均 %.2f（%d 张）" % (np.mean([r["总分"] for r in rows.values()]), len(rows)))
    if out:
        json.dump(rows, open(out, "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
