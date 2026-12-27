"""脸和脸差几样：十个主角的五官尺寸列成表，两两比，差得看得出来的有几样。

    python3 tools/art/anime/grid.py [模型目录]

画漫画的老办法：两个人的脸至少要有三样不一样，才不是「换了头发的同一个人」。尺寸都除以头高，角度按度。
一样算不算「看得出来」照 STEP：宽窄长短差出百分之六，角度差两度半。同一个人的不同岁数也这么比。
"""
import itertools
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "../figures")]
import cast  # noqa: E402
import rehair  # noqa: E402

WHO = [a + b for b in ("_childhood", "_teen", "_young", "_middle", "_old") for a in ("qing", "mei")]
NAMES = dict(face="脸长", cheek="颧宽", jaw="腮宽", chin="下巴宽", eye_w="眼宽", eye_h="眼高", gap="眼距", nose="鼻位", nose_w="鼻宽", mouth="嘴宽", brow="眉高", thick="眉粗", tilt="眼斜")
ANGLE = {"tilt"}


def grid(path, name):
    p = dict(rehair.parts(os.path.join(path, name + ".glb")))
    h, w = p["head"], p["white"]["v"]
    f = h["v"][h["uv2"][:, 0] > .5]                    # 脸和耳朵
    L = w[w[:, 0] > 0]
    eye = (L.min(0) + L.max(0)) / 2
    mid = f[(np.abs(f[:, 0]) < .002) & (f[:, 2] > eye[2] - .03)]
    chin = mid[:, 1].min()
    tall = h["v"][:, 1].max() - chin
    down = eye[1] - chin
    nose = mid[np.argmax(np.where(mid[:, 1] < eye[1] - .2 * down, mid[:, 2], -9))]
    t = h["t"][(h["uv2"][h["t"], 0] > .5).all(1)]

    def wide(k):                                       # 眼到下巴走到几成那一刀，正面看脸有多宽；耳朵在后头，不算
        y = eye[1] - k * down
        a, b = h["v"][t[:, [0, 1, 2]]].reshape(-1, 3), h["v"][t[:, [1, 2, 0]]].reshape(-1, 3)
        q = (a[:, 1] > y) != (b[:, 1] > y)
        u = ((y - a[q, 1]) / (b[q, 1] - a[q, 1]))[:, None]
        c = a[q] + (b[q] - a[q]) * u
        return 2 * np.abs(c[c[:, 2] > eye[2] - .055 * tall / .24][:, 0]).max()
    al = f[(np.abs(f[:, 1] - nose[1]) < .012 * tall / .24) & (f[:, 2] > nose[2] - .017 * tall / .24)]
    b = p["brow"]["v"]
    b = b[b[:, 0] > 0]
    ink = cast.CAST[name]["ink"]["brow"]
    c = cast.CAST[name]["face"]
    u = L[:, 0] - eye[0]
    out = L[u > .75 * u.max()][:, 1].mean() - L[u < .75 * u.min()][:, 1].mean()
    return dict(face=down / tall, cheek=wide(.35) / tall, jaw=wide(.62) / tall, chin=wide(.88) / tall, eye_w=np.ptp(L[:, 0]) / tall, eye_h=np.ptp(L[:, 1]) / tall, gap=2 * L[:, 0].min() / tall,
                nose=(eye[1] - nose[1]) / down, nose_w=2 * np.abs(al[:, 0]).max() / tall, mouth=c.get("mouth_w", 1) * .2, brow=(b[:, 1].mean() - eye[1]) / tall, thick=max(ink["w"]) / 100, tilt=np.degrees(np.arctan2(out, 1.5 * u.max())))


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "../../../client/art3d/humans")
    G = {n: grid(path, n) for n in WHO}
    print("%-16s" % "" + "".join("%7s" % NAMES[k] for k in NAMES))
    for n in WHO:
        print("%-16s" % n + "".join("%9.3f" % G[n][k] for k in NAMES))
    rows = []
    for a, b in itertools.combinations(WHO, 2):
        d = [NAMES[k] for k in NAMES if (abs(G[a][k] - G[b][k]) > 2.5 if k in ANGLE else abs(np.log(G[a][k] / G[b][k])) > .06)]
        rows.append((len(d), a, b, d))
    rows.sort(key=lambda r: r[0])
    for r in rows[:14]:
        print("%2d 样  %s ~ %s  %s" % (r[0], r[1], r[2], " ".join(r[3])))
    print("差不到五样的 %d 对，平均差 %.1f 样，一共 %d 对" % (sum(r[0] < 5 for r in rows), np.mean([r[0] for r in rows]), len(rows)))


if __name__ == "__main__":
    main()
