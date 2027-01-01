"""下水穿的一身，五个岁数两个人一个版：袖子盖过胳膊肘的泳衣，盖过膝盖的泳裤，光脚。名字是 <人>_swim，figure3d.gd 的 outfit 照「swim」找。

版子用 wardrobe.py 的 _young，去掉鞋袜。水面上多半只露出肩背和头，贴图、网格都做得省（looks.py 的 tex、every）。

    python3 tools/art/figures/dress.py qing_young_swim --base 底模目录 --out 输出目录 --only cloth --install     # 大人六身
    python3 tools/art/figures/swim.py qing_teen mei_teen qing_childhood mei_childhood --base 底模目录 --out 输出目录  # 小孩、少年四身

小孩和少年的底模没有身子（human/make.py 的 minor：只有脖子、手、小臂、小腿），没法照着裁，也不该去做一个。
他们穿的是青年小满那身改小的（hand_down）：照骨头一段一段缩，肩多宽、腿多长跟各人的骨架，比身子宽松。
"""
import numpy as np

import seasons as Y
import wardrobe as W
from wardrobe import lerp, piece


def suit(body, girl, wide=1.0):
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        out = [piece("neckband", W.cuff(K, 0, .045, .0034 * k), True, "accent", (4, 6))]
        out += [Y.sleeve_hem(S, n, "accent", .09, .0030 * k) for n, S in (("l", SL), ("r", SR))]
        for n, L in zip("lr", s.legs):  # 裤脚一道边
            out.append(piece("legcuff_" + n, W.cuff(L, .930, 1.0, .0040 * k), True, "accent", (4, 6)))
        return out
    chest = [("accent", .300, .335, 0, 1), ("inner", .350, .385, 0, 1)]  # 胸口两道杠
    r = W._young(body, girl, dict(slot="top", hem=-.045, neck=.006, dip=W.NECK if body.get("child") else .022, ease=lerp([0, .3, .6, 1], [.005, .011 * wide, .016 * wide, .020 * wide])),
                 dict(ease=lerp([0, .09, .18, .4, 1], [.003, .007, .014, .018, .020]), short=.66),
                 dict(kind="shorts", rise=.115, sock=.30, ease=lerp([0, .15, .3, .6, 1], [.006, .016, .028, .036, .038])), None, more, dict(shirt=chest))
    return [dict(p, every=tuple(max(a, b) for a, b in zip(p["every"], (7, 8)))) for p in r if not p["name"].startswith(("shoe", "legsock"))]


def boy(body):
    """小满：青绿的泳衣，藏青大裤衩，胸口一道青一道白。"""
    return suit(body, False)


def girl(body):
    """阿蘅：梅红的泳衣，藏青过膝泳裤，胸口一道深一道白。"""
    return suit(body, True)


COLLAR = {"mei_teen": (-.005, .012), "qing_teen": (-.004, .016), "mei_childhood": (-.027, -.004), "qing_childhood": (-.030, -.004)}      # 立领上沿：前、后。下巴底下不能顶着
SNUG = {"teen": 1.04, "childhood": 1.16}  # 改小以后再放宽几成：孩子肚子圆


def hand_down(m, A, B, wide):
    """m 是照骨架 A 裁好的衣服，改到骨架 B 上。一段骨头一个变换（长短照骨头，粗细照身高，再放宽 wide），按蒙皮的权重混。"""
    names = [b[0] for b in A]
    ja, jb = ({b[0]: b[3][:3, 3].astype(float) for b in q} for q in (A, B))
    k = jb["neck"][1] / ja["neck"][1]
    tail = {"sh": "el", "el": "hand", "th": "kn", "kn": "an"}
    half = {"sb": "sh", "eb": "el", "tw": "el", "hb": "th", "kb": "kn"}
    M = np.zeros((len(names), 3, 3))
    at = np.zeros((len(names), 2, 3))
    across = jb["sh_l"][0] / ja["sh_l"][0]
    for i, n in enumerate(names):
        a, _, sd = n.partition("_")
        a = half.get(a, a)
        if a in tail:
            p, q = a + "_" + sd, tail[a] + "_" + sd
            u, v = ja[q] - ja[p], jb[q] - jb[p]
            lu, lv = np.linalg.norm(u), np.linalg.norm(v)
            u, v = u / lu, v / lv
            c = np.cross(u, v)
            K = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]])
            R = np.eye(3) + K + K @ K / (1 + u @ v)
            M[i] = R @ (np.eye(3) * k * wide + np.outer(u, u) * (lv / lu - k * wide))
            at[i] = ja[p], jb[p]
        elif a in ("an", "ft"):  # 鞋：底贴着地，孩子的脚比照身高缩的大一点
            p = "an_" + sd
            M[i] = np.diag([k * 1.14, jb[p][1] / ja[p][1], k * 1.14])
            at[i] = ja[p], jb[p]
        else:  # 躯干整个一起缩：左右照肩宽，上下照胯到脖子
            up = (jb["neck"][1] - jb["hips"][1]) / (ja["neck"][1] - ja["hips"][1])
            M[i] = np.diag([across * (1 + (wide - 1) * .5), up, k * wide])
            at[i] = ja["hips"], jb["hips"]
    jt = {b[0]: i for i, b in enumerate(B)}
    v = np.zeros((len(m["v"]), 3))
    n = np.zeros_like(v)
    t = np.zeros_like(v)
    for c in range(4):
        i, w = m["j"][:, c], m["w"][:, c:c + 1]
        v += w * (np.einsum("nij,nj->ni", M[i], m["v"] - at[i, 0]) + at[i, 1])
        n += w * np.einsum("nij,nj->ni", np.linalg.inv(M).transpose(0, 2, 1)[i], m["n"])
        t += w * np.einsum("nij,nj->ni", M[i], m["tan"][:, :3])
    unit = lambda x: x / np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-9)
    j = np.array([jt[x] for x in names])[m["j"]]
    return dict(m, v=v.astype(np.float32), n=unit(n).astype(np.float32), tan=np.column_stack([unit(t), m["tan"][:, 3]]).astype(np.float32), j=j.astype(m["j"].dtype))


def collar(m, M, B, top):
    """改小的那几身脖子底下空着一圈：底模的脖子到锁骨上头就没了，青年小满的圆领又开得低。领圈往里再接一截立领，一直贴到脖子上。
    m 是衣服，M、B 是这个人的底模和骨架。top 是立领上沿前后比脖子那节高多少（米）。"""
    J = {x[0]: x[3][:3, 3] for x in B}
    v, t = m["v"], m["t"]
    key = {}
    idx = np.array([key.setdefault(tuple(np.round(p, 5)), len(key)) for p in v])
    par = np.arange(len(key))

    def root(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a
    for a, b, c in idx[t]:
        par[root(a)] = root(b)
        par[root(b)] = root(c)
    comp = np.array([root(i) for i in idx])
    band = max((np.nonzero(comp == k)[0] for k in np.unique(comp)), key=lambda q: v[q][:, 1].min())      # 整块都在脖子跟前的只有领圈
    n = len(band) // 2
    rows = band[:n], band[n:]
    neck = np.vstack([M["skin"]["v"], M["head"]["v"]])
    ids = [("skin", i) for i in range(len(M["skin"]["v"]))] + [("head", i) for i in range(len(M["head"]["v"]))]
    c = np.array([0, (J["neck"][2] + J["head"][2]) / 2])
    polar = lambda q: (np.arctan2(q[:, 0] - c[0], q[:, 2] - c[1]), np.hypot(q[:, 0] - c[0], q[:, 2] - c[1]))
    edge = min(rows, key=lambda r: polar(v[r])[1].mean())                 # 靠里那一行
    a, r = polar(v[edge])
    na, nr = polar(neck)
    ok = nr < .056                                                        # 再往外是下巴和肩膀
    front, back = top
    rise = lambda x: J["neck"][1] + (front + back) / 2 + (front - back) / 2 * np.cos(x)        # 上沿前低后高，是个斜着的平口
    ring = ok & (np.abs(neck[:, 1] - rise(na)) < .012)
    wave = lambda x: np.column_stack([np.ones_like(x), np.cos(x), np.cos(2 * x)])              # 脖子的一圈：左右一样的椭圆，个别凸出来的点拽不动它
    R = wave(a) @ np.linalg.lstsq(wave(na[ring]), nr[ring], rcond=None)[0]
    R = R + (front > -.02) * max(0, np.quantile(nr[ring] - wave(na[ring]) @ np.linalg.lstsq(wave(na[ring]), nr[ring], rcond=None)[0], .85))      # 套在外头，不是从中间穿过去
    under = (nr < .080) & (neck[:, 1] < rise(na) + .002) & (neck[:, 1] > J["neck"][1] - .06)
    skin = np.column_stack([na[under], neck[under, 1], nr[under]])

    def clear(yy):
        """这一圈的高度上，皮鼓到哪儿。"""
        out = np.zeros(len(a))
        for i in range(len(a)):
            near = (np.abs((skin[:, 0] - a[i] + np.pi) % (2 * np.pi) - np.pi) < .35) & (np.abs(skin[:, 1] - yy[i]) < .009)
            out[i] = skin[near, 2].max() if near.any() else 0
        o = np.argsort(a[:-1])
        ring = out[o]
        ring = np.maximum(ring, np.maximum(np.roll(ring, 1), np.roll(ring, -1)))
        for _ in range(2):
            ring = np.maximum(ring, (np.roll(ring, 1) + ring + np.roll(ring, -1)) / 3)
        out[o] = ring
        out[-1] = out[0]
        return out
    y = rise(a)
    neck, ids = neck[ring], [ids[i] for i in np.nonzero(ring)[0]]
    nears = [int(np.argmin(((neck - p) ** 2).sum(1))) for p in np.column_stack([np.sin(a) * R + c[0], y, np.cos(a) * R + c[1]])]
    out = {k: [x] for k, x in m.items() if k != "t"}
    tri = [t]
    base = len(v)
    prev = edge
    steps = (.40, .75, 1.0, .97)
    for s, u in enumerate(steps):
        w = min(u, 1.0) if s < 3 else 1.0
        rad = r * (1 - w) ** 1.3 + (R + .0035) * (1 - (1 - w) ** 1.3) if s < 3 else R + .0005      # 先往上立、再贴住；末一圈折进去，看不见边
        yy = v[edge][:, 1] * (1 - w) + y * w - (.004 if s == 3 else 0)
        if s < 2 and front > -.02:                                        # 小孩的脖子叫下巴挡着，领子贴着原来的领圈就行，不用让皮
            rad = np.maximum(rad, clear(yy) + .004)
        p = np.column_stack([np.sin(a) * rad + c[0], yy, np.cos(a) * rad + c[1]])
        nn = np.column_stack([np.sin(a), np.full(n, .35 if s < 2 else .1), np.cos(a)])
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
        for k in out:
            q = m[k][edge].copy()
            if k == "v":
                q = p
            elif k == "n":
                q = nn
            out[k].append(q.astype(m[k].dtype))
        if s >= 2:                                                        # 上沿跟着脖子走
            for i, g in enumerate(nears):
                part, z = ids[g]
                out["j"][-1][i], out["w"][-1][i] = M[part]["j"][z], M[part]["w"][z]
        cur = np.arange(n) + base + s * n
        for i in range(n - 1):
            tri += [np.array([[prev[i], prev[i + 1], cur[i + 1]], [prev[i], cur[i + 1], cur[i]]])]
        prev = cur
    m = {k: np.concatenate(x) for k, x in out.items()}
    f = np.concatenate(tri).astype(t.dtype)
    new = f[len(t):]
    side = np.einsum("ij,ij->i", np.cross(m["v"][new[:, 1]] - m["v"][new[:, 0]], m["v"][new[:, 2]] - m["v"][new[:, 0]]), m["n"][new[:, 0]])
    if side.sum() < 0:
        f[len(t):] = new[:, ::-1]
    return dict(m, t=f)


def main():
    import argparse
    import json
    import os

    import dress
    import glb
    import looks
    import rehair
    a = argparse.ArgumentParser()
    a.add_argument("names", nargs="+")
    a.add_argument("--base", required=True)
    a.add_argument("--out", required=True)
    a.add_argument("--from", dest="donor", default="qing_young")
    a.add_argument("--game", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../client/art3d/humans"))
    o = a.parse_args()
    cloth = dict(rehair.parts(os.path.join(o.out, o.donor + "_swim_wear.glb")))["cloth"]
    A = dress.load(os.path.join(o.base, o.donor + ".glb"))[1]
    for own in o.names:
        who = own + "_swim"
        M, B = dress.load(os.path.join(o.base, own + ".glb"))
        m = collar(hand_down(cloth, A, B, SNUG[own.split("_")[1]]), dress.load(os.path.join(o.game, own + ".glb"))[0], B, COLLAR[own])
        J = {x[0]: x[3][:3, 3] for x in B}
        game = dress.load(os.path.join(o.game, own + ".glb"))[0]
        s = M["skin"]
        arm = np.array([x[0].startswith(dress.ARM) for x in B])[s["j"][np.arange(len(s["v"])), s["w"].argmax(1)]]
        hem = m["v"][np.abs(m["v"][:, 0] - J["kn_l"][0]) < .2][:, 1].min()
        slv = m["v"][np.array([x[0].startswith(("el_", "eb_", "tw_")) for x in B])[m["j"][np.arange(len(m["v"])), m["w"].argmax(1)]]][:, 1].min()
        up = J["neck"][1] - .02
        over = np.where(arm, s["v"][:, 1] > slv + .012, (s["v"][:, 1] > hem + .012) & (s["v"][:, 1] < up))
        hid, bare = dress.shown(s, game["skin"], game["head"], np.nonzero(over[s["t"]].all(1))[0])
        glb.write(os.path.join(o.out, who + "_wear.glb"), B, [("cloth", m)] + ([("bare", bare)] if bare else []), {})
        json.dump(dress.spots(game["skin"], hid), open(os.path.join(o.out, who + "_hide.json"), "w"), separators=(",", ":"))
        x = looks.LOOKS[who]
        dress.install(who, own, o.out, o.game, dict(pal=x["pal"], weave=x["weave"], cloth=o.donor + "_swim"), x["tex"])
        print("%s 盖住 %d 面皮，补上 %d 面" % (who, len(hid), len(bare["t"]) if bare else 0))


if __name__ == "__main__":
    main()
