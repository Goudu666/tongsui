"""给半写实的人梳头、穿衣服：<名字>_wear.glb（hair、cloth 两块网格）、<名字>_cloth.png、<名字>_hide.json、wear.json。

    python3 tools/art/figures/dress.py mei_young --base 底模目录 --body 身子目录 --out 输出目录 [--only hair|cloth] [--keep]

底模目录里是 <名字>.glb（人物线程出的裸头和手，骨架以它为准）；身子目录里是 <名字>.npz（整个身子的体积，只当衣架用，不出图）。
--keep 不重新落布，沿用上一次落好的，改缝线、改贴图的时候快。衣服蒙皮在同名的骨架上；头发是硬的，挂在 head 骨底下。
季节衣服（looks.py 里带 of 的，名字是 <人>_<季节>）只出衣服：头、头发、身子还用原来那份。平常那身没盖住、这身盖住的皮写进 _hide.json；
平常那身盖住、这身露出来的皮（底模进游戏时已经剪掉了）单独一块网格 bare 放在同一个 glb 里。--game 是游戏里那份底模的目录，两边照它对。
_hide.json 是 skin 网格里被衣服盖住、应该删掉的三角序号（季节衣服的是点的位置，见 spots）。
"""
import argparse
import json
import os
import pickle
import struct
import time

import bpy  # noqa: F401
import numpy as np
from scipy.spatial import cKDTree

import bake
import glb
import groom
import looks
import taper
import wardrobe as W

ARM = ("el_", "eb_", "tw_", "hand_", "thumb", "index", "middle", "ring", "pinky")


def load(path):
    """读底模：{网格名: v n t j w}，和骨头表 [(名字, 父亲, None, 整体变换)]。"""
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j, b = json.loads(d[20:20 + n]), d[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        x = np.frombuffer(b, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return x.reshape(-1, c) if c > 1 else x
    M = {}
    for m in j["meshes"]:
        p = m["primitives"][0]
        A = p["attributes"]
        M[m["name"]] = dict(v=acc(A["POSITION"]), n=acc(A["NORMAL"]), t=acc(p["indices"]).reshape(-1, 3), j=acc(A["JOINTS_0"]), w=acc(A["WEIGHTS_0"]))
    s = j["skins"][0]
    inv = acc(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    par = {c: i for i, nd in enumerate(j["nodes"]) for c in nd.get("children", [])}
    bones = [(j["nodes"][i]["name"], s["joints"].index(par[i]) if par.get(i) in s["joints"] else -1, None, np.linalg.inv(inv[k])) for k, i in enumerate(s["joints"])]
    return M, bones


# 青年两人的头：深的一半、宽的一半、头顶到眼睛，还有画发型时用的头半径、头顶到头心
SKULL = {"mei": ((.0927, .0699, .1089), .092, .101), "qing": ((.1103, .0723, .1147), .091, .102)}


def skull(h, J, who):
    """头心和头半径。发型都按头半径画，换个岁数照青年那颗头的比例缩放。"""
    k = looks.LOOKS[who].get("fit")
    if k:  # 日漫脸的头：大小是定死的，头心从头骨原点往上量
        return J["head"] + np.array([0, .075, .012]) * k, .093 * k
    old, R, drop = SKULL["qing" if who.split("_")[0] == "qing" or who in looks.MEN else "mei"]
    top, eye = h[:, 1].max(), J["eye_l"][1]
    k = h[h[:, 1] > eye + .012]
    now = np.ptp(k[:, 2]) / 2, np.abs(k[:, 0]).max(), top - eye
    f = float(np.mean([x / y for x, y in zip(now, old)]))
    c = top - drop * f
    a = h[(np.abs(h[:, 1] - c) < .012) & (np.abs(h[:, 0]) < .03)]
    return np.array([0, c, (a[:, 2].min() + a[:, 2].max()) / 2 + .002]), R * f


def volume(z, names):
    """衣架：整个身子的网格、每个点归哪几根骨头。"""
    order = [str(x) for x in z["order"]]
    w = z["w"]
    full = np.zeros((len(w), len(names)), np.float32)
    for k, n in enumerate(order):
        if n in names:
            full[:, names.index(n)] += w[:, k]
    dom = full.argmax(1)
    J = {n: z["J"][k] for k, n in enumerate(order)}
    arm = np.array([n.startswith(ARM) for n in names])[dom]
    sh = np.array([n.startswith(("sh_", "sb_")) for n in names])[dom]
    s = J["sh_l"]
    arm |= sh & (z["v"][:, 1] < s[1] - .042 * np.ptp(z["v"][:, 1])) & (np.abs(z["v"][:, 0]) > abs(s[0]) - .02)
    return dict(v=z["v"].astype(float), n=z["n"].astype(float), t=z["t"], J=J, arm=arm, w=full)


def whole(M, B):
    """底模的 skin 本来就是脖子以下整身（日漫脸那一版），连上头就是衣架，不用另给 npz。"""
    names = [x[0] for x in B]
    P = [M["skin"], M["head"]]
    v, n = [np.vstack([p[k] for p in P]).astype(float) for k in ("v", "n")]
    t = np.vstack([P[0]["t"].astype(int), P[1]["t"].astype(int) + len(P[0]["v"])])
    w = np.zeros((len(v), len(names)), np.float32)
    np.add.at(w, (np.arange(len(v))[:, None], np.vstack([p["j"] for p in P]).astype(int)), np.vstack([p["w"] for p in P]))
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2])]
    return dict(v=v, n=n, t=t, w=w, order=np.array(names), J=np.array([x[3][:3, 3] for x in B]))


def bind(m, pieces, b, names):
    """衣服跟着哪几根骨头走：照最近的皮。袖子跟胳膊走，袖山那一段慢慢换成和身子那片一样，抬手才不会从肩头撕开；
    身子那片不认胳膊（不然一抬手衣襟跟着飞）；一条裤腿只认自己那边的腿，裆往上只跟胯走。"""
    has = lambda *q: np.array([n.startswith(q) for n in names])
    armish = has(*ARM, "sh_", "sb_")
    lower = has("th_", "kn_", "kb_", "an_", "ft_")
    full = np.zeros((len(m["v"]), len(names)), np.float32)
    H = np.ptp(b["v"][:, 1])
    J = b["J"]
    ss = lambda lo, hi, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x) - np.asarray(lo)) / (np.asarray(hi) - np.asarray(lo)), 0, 1))

    def near(x, ok):
        d, q = cKDTree(b["v"][ok]).query(x, k=16)
        # 垂在外头的离皮远，多看几个点，左右两条腿分得开才不会从中间劈开
        g = 1 / (d ** 2 + (.25 * d[:, :1]) ** 2 + (.010 * H / 1.7) ** 2)
        g /= g.sum(1, keepdims=True)
        w = np.einsum("ab,abc->ac", g, b["w"][ok][q])
        return w / np.maximum(w.sum(1, keepdims=True), 1e-6)
    done, rigid, vest = {}, {}, any(p["name"].startswith("armhole") for p in pieces)
    limb, trunk = np.nonzero(b["w"][:, armish].sum(1) > .35)[0], np.nonzero(~b["arm"])[0]
    for k, p in enumerate(pieces):
        i = np.nonzero(m["part"] == k)[0]
        x, n = m["v"][i], p["name"]
        if n.startswith("sleeve"):
            main = p if n in ("sleeve_l", "sleeve_r") else next(o for o in pieces if o["name"] == "sleeve" + n[-2:])
            X = main["X"]
            host = next((o for o in pieces if o["name"] == "shirt"), None) or next(o for o in pieces if o["name"] == "coat")
            v, w0 = done[host["name"]]
            # 袖窿那一圈抄旁边衣身的权重，像缝在一起；从袖子离开衣身的地方起，顺着布走一掌宽，慢慢交给胳膊
            start = np.full(X.shape[1], 2.0) if host.get("true") else W.socket(X, host["X"], host["close"], main.get("cap", .34))  # 重新排过的袖子，头一圈就是袖窿
            run = np.concatenate([np.zeros((1, X.shape[1])), np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=-1), axis=0)])
            t = ss(0, (.07 if host.get("true") else .09) * H / 1.7, run - np.array([np.interp(q, np.arange(len(X)), run[:, c]) for c, q in enumerate(start)]))
            t = t.reshape(-1)[cKDTree(X.reshape(-1, 3)).query(x)[1]][:, None]
            e, q = cKDTree(v).query(x, k=6)
            g = 1 / (e + .003) ** 2
            q = np.einsum("ab,abc->ac", g / g.sum(1, keepdims=True), w0[q])
            w = near(x, limb) * t + q * (1 - t)
        elif n.startswith(("leg", "shoe")):
            sd = n[-2:]
            w = near(x, np.nonzero(~b["arm"] & (b["v"][:, 0] * (1 if sd == "_l" else -1) > -.004))[0])
            w[:, lower & ~np.array([q.endswith(sd) for q in names])] = 0
            crotch = J["th_l"][1] - .045 * H  # 中缝两边在裆那里要走得一模一样
            stay = ss(crotch - .045 * H, crotch + .03 * H, x[:, 1]) * ss(.065, .0, np.abs(x[:, 0])) if n.startswith("leg") else 0 * x[:, 0]
            free = w[:, lower].sum(1)
            w[:, lower] *= (1 - stay)[:, None]
            w[:, names.index("hips")] += free * stay
        elif n.startswith("wrist"):  # 手表：只认自己那只胳膊
            w = near(x, limb)
        elif n.startswith("hairpin"):
            w = np.zeros((len(x), len(names)), np.float32)
            w[:, names.index("head")] = 1
        elif n.startswith(("armhole", "strap", "vee", "zip", "bib", "placket", "frog", "hemband", "belt", "shirtcollar")) and done:
            v, w0 = [np.vstack([q[a] for q in done.values()]) for a in (0, 1)]  # 缝在布上的小件跟着那块布走，不自己去找皮
            e, q = cKDTree(v).query(x, k=6)
            g = 1 / (e + .002) ** 2
            w = np.einsum("ab,abc->ac", g / g.sum(1, keepdims=True), w0[q])
            if n.startswith(("belt_cup", "belt_pad", "belt_disc", "belt_ring", "belt_buckle", "belt_tongue")):  # 耳罩是硬的，整只跟着一处走，不跟布一起拧
                c = rigid.setdefault(n[-1], w.mean(0))
                w = np.repeat(c[None], len(w), 0)
        else:
            w = near(x, trunk)
            w[:, has(*ARM)] = 0
            long = n == "coat" and x[:, 1].min() < J["th_l"][1] - .02 * H  # 过了胯的外套，不能像裤子那样劈成两半，后背正中会裂出一道
            if n in ("skirt", "waistband") or n == "coat" and any(o["name"] == "skirt" for o in pieces) or long:  # 罩在裙子外头的大衣下摆也照裙子走，不然一迈腿裙子从下摆戳出来。 裙子主要跟胯走，大腿只带动三四成，剩下的荡交给弹簧；全跟大腿就成了一块硬板
                leg = w[:, lower].sum(1)
                w[:, lower] = 0
                z0 = x[:, 2] - J["th_l"][2]
                # 前片几乎全跟大腿（坐下来大腿抬平，不然从裙子上头穿出来），后片只跟一半，走起来才荡
                rear = .42 if any(o["name"] == "skirt" for o in pieces) else .95  # 底下是裤子的，后片也得多跟，裤腿往后迈才不戳出来
                half = .05 if b.get("child") else .05 + (.05 if rear > .5 else .06) * (1 - ss(-.10, .0, z0))  # 身后左右两边换得慢一点，不然迈步的时候下摆拧成 S 形
                left = ss(-half, half, x[:, 0])
                go = rear + (.97 - rear) * ss(-.10 * H / 1.7, -.03 * H / 1.7, z0)
                w[:, names.index("th_l")] = go * leg * left
                w[:, names.index("th_r")] = go * leg * (1 - left)
                w[:, names.index("hips")] += (1 - go) * leg
            if vest and n in ("coat", "shirt"):  # 套着背心的：袖窿底下那个角不跟上臂走，不然背着手会翘起来
                up = has("sh_", "sb_")
                w[:, names.index("chest")] += .75 * w[:, up].sum(1)
                w[:, up] *= .25
            if p.get("true"):  # 腋窝往下的侧片不跟上臂走，不然一抬胳膊，腰和手肘之间拉出一片蝙蝠袖
                up = has("sh_", "sb_")
                k_ = (.9 * (1 - ss(J["sh_l"][1] - .17 * H / 1.7, J["sh_l"][1] - .05 * H / 1.7, x[:, 1])))[:, None]
                w[:, names.index("chest")] += (k_ * w[:, up]).sum(1)
                w[:, up] *= 1 - k_
            if n in ("coat", "shirt", "knit"):
                done[n] = (x, w)
        full[i] = w / w.sum(1, keepdims=True)
    o = np.argsort(-full, 1)[:, :4]
    w = np.take_along_axis(full, o, 1)
    return o, w / w.sum(1, keepdims=True)


def cover(pieces, skin, b, look, names):
    """衣服盖住的皮肤三角。"""
    v = skin["v"]
    J = b["J"]
    own = np.zeros((len(v), len(names)))  # 手垂着贴着胯，不能按离哪块皮近来分，要看它自己跟哪根骨头
    np.add.at(own, (np.arange(len(v))[:, None], skin["j"]), skin["w"])
    arm = np.array([q.startswith(ARM) for q in names])[own.argmax(1)] | b["arm"][cKDTree(b["v"]).query(v)[1]]
    hid = (v[:, 1] < J["chest"][1]) & ~arm
    if look.get("legs") is not None:  # 露着小腿的：只到裤脚、裙边、袜口
        lo, hi = look["legs"]
        hid &= (v[:, 1] > hi * J["kn_l"][1]) | (v[:, 1] < lo * J["kn_l"][1])
    for p in pieces:
        if p["name"] in ("coat", "knit", "shirt"):  # 一件一件地看，有一件盖住就算
            nv, nu = p["X"].shape[:2]
            T = np.repeat(np.linspace(0, 1, nv), nu)
            d, i = cKDTree(p["X"].reshape(-1, 3)).query(v)
            hid |= (d < .05) & (T[i] > .03) & (T[i] < .97) & ~arm
    if any(p["name"] == "roll" for p in pieces):
        hid |= (v[:, 1] < J["neck"][1] + .02) & ~arm
    s = [p for p in pieces if p["name"] in ("sleeve_l", "sleeve_r")]  # 袖口的贴边不算，不然手心也当成盖住了
    V, T = np.vstack([p["X"].reshape(-1, 3) for p in s]), np.concatenate([np.repeat(np.linspace(0, 1, p["X"].shape[0]), p["X"].shape[1]) for p in s])
    d, i = cKDTree(V).query(v)
    hid = np.where(arm, (d < .05) & (T[i] < (.965 if look.get("legs") else .90)), hid)
    # 日漫脸的头自带脖子，身子的皮到这儿为止；高出接缝、离脖子远的那几个点会从两边支出来，像尖角
    up = (v[:, 1] > J["neck"][1] + .026) & (np.abs(v[:, 0]) > .052) & (np.abs(v[:, 0]) < .09) & ~arm if look.get("fit") else np.zeros(len(v), bool)
    return np.nonzero(hid[skin["t"]].all(1) | up[skin["t"]].any(1))[0]


def sunk(M, H, G):
    """完整底模的脖子照 anime/make.py 的办法往里缩一圈，藏到头带的那截脖子里头。H 头的网格，G 游戏里的皮。
    返回 (缩过的点, 每个点比头的底边高出多少)。那边缩的时候绕的轴没存下来，挨个试，挑和 G 对得最齐的。"""
    v, t = M["v"], H["t"]
    ww = np.unique((H["v"] * 20000).round().astype(int), axis=0, return_inverse=True)[1].reshape(-1)  # 贴图接缝两边算一个点
    e = np.sort(np.concatenate([ww[t[:, [0, 1]]], ww[t[:, [1, 2]]], ww[t[:, [2, 0]]]]), 1)
    e, n = np.unique(e[e[:, 0] != e[:, 1]], axis=0, return_counts=True)
    h = H["v"][np.isin(ww, e[n == 1])]
    h = h[h[:, 1] < h[:, 1].min() + .05]  # 只要脖子底下那一圈
    ang = lambda p: np.arctan2(p[:, 0] - h[:, 0].mean(), p[:, 2] - h[:, 2].mean())
    o = np.argsort(ang(h))
    a, y = ang(h)[o], h[o, 1]
    up = v[:, 1] - np.interp(ang(v), np.r_[a - 2 * np.pi, a, a + 2 * np.pi], np.r_[y, y, y])
    k = np.clip(up / .012, 0, 1)
    k = .008 * k * k * (3 - 2 * k) * (np.abs(v[:, 0]) < .10)
    best = None
    for z in np.arange(-.06, .05, .002):
        r = v * [1, 0, 1] - [0, 0, z]
        q = v - r / np.maximum(np.linalg.norm(r, axis=1, keepdims=True), 1e-6) * k[:, None]
        far = (cKDTree(q).query(G["v"])[0] > 3e-4).sum()
        if best is None or far < best[0]:
            best = far, q
    return best[1], np.where(np.abs(v[:, 0]) < .10, up, -1)


def shown(M, G, H, hid):
    """季节衣服和平常那身露出来的皮差在哪儿。M 完整底模的皮，G 游戏里剪过的，hid 这身盖住的三角（M 里的序号）。
    返回 (G 里该去掉的三角, 该补上的一块网格或者 None)。两边的点次序不一定一样，按三角的中心对。"""
    q, up = sunk(M, H, G)
    M = dict(M, v=q.astype(np.float32))
    mid = lambda s: s["v"][s["t"]].mean(1)
    d, i = cKDTree(mid(M)).query(mid(G))
    same = d < 3e-4
    top = mid(M)[:, 1].max()
    if (mid(G)[~same][:, 1] < top - .13).any():  # 脖子根那一小片进游戏时照头又收过一回（anime/make.py），别处一点都不该差
        raise SystemExit("底模和游戏里的对不上，差 %.4f 米" % d.max())
    gone, have = np.zeros(len(M["t"]), bool), np.zeros(len(M["t"]), bool)
    gone[hid], have[i[same]] = True, True
    edge = np.zeros(len(M["v"]), bool)
    edge[M["t"][~gone]] = True
    gone &= ~(edge[M["t"]].any(1) & (up[M["t"]] > -.09).all(1))  # 领口里多留一圈，低头挺胸时领子离开脖子也看不见里头
    if (~same).any():  # 对不齐的那一圈连同边上一条都再垫一层，不然两块皮之间漏针眼
        have &= cKDTree(mid(G)[~same]).query(mid(M))[0] > .024
    have |= (up[M["t"]] > .022).all(1)  # 头带的脖子已经盖住了
    t = M["t"][~gone & ~have]
    if not len(t):
        return np.nonzero(gone[i] & same)[0], None
    use, new = np.unique(t, return_inverse=True)
    q = {k: M[k][use] for k in ("v", "n", "j", "w")}
    if (~same).any():  # 和脖子根那片叠着的一圈压在底下一点，不然两层皮抢着画，成一串碎点
        e = cKDTree(mid(G)[~same]).query(q["v"])[0]
        q["v"] = q["v"] - q["n"] * (.0016 * np.clip((.030 - e) / .012, 0, 1))[:, None]
    z = np.zeros((len(use), 2))
    line = np.stack([z[:, 0], np.clip((up[use] + .035) / .012, 0, 1)], 1)  # 贴着头底边的一圈不描（figure_line 的 cut），两块皮挨着，线会戳出来
    return np.nonzero(gone[i] & same)[0], dict(q, t=new.reshape(-1, 3), uv=z, uv2=line)


def spots(G, hid):
    """多盖住的三角换成点的位置（figure3d.gd 的 _cut）：台上那份皮减过面，三角的号对不上，点还是那些点。
    in 四周全盖住了，rim 在边上；1/32768 米一格，和 import/pack_person.gd 收点的格子一样。"""
    m = np.zeros(len(G["t"]), bool)
    m[hid] = True
    p = np.floor(np.asarray(G["v"], float) * 32768 + .5).astype(int)
    a, b = ({tuple(x) for x in p[np.unique(G["t"][q])]} for q in (m, ~m))
    flat = lambda s: [int(x) for q in sorted(s) for x in q]
    return {"in": flat(a - b), "rim": flat(a & b)} if m.any() else {}


def main():
    a = argparse.ArgumentParser()
    a.add_argument("name")
    a.add_argument("--base", required=True)
    a.add_argument("--body", default="")
    a.add_argument("--out", required=True)
    a.add_argument("--only", default="hair,cloth")
    a.add_argument("--keep", action="store_true")
    a.add_argument("--install", action="store_true", help="季节衣服做好直接放进 --game")
    a.add_argument("--game", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../client/art3d/humans"))
    o = a.parse_args()
    who = o.name
    at = lambda s: os.path.join(o.out, who + s)
    look = looks.LOOKS[who]
    own = look.get("of", who)  # 季节衣服借谁的身子
    M, B = load(os.path.join(o.base, own + ".glb"))
    J = {x[0]: x[3][:3, 3] for x in B}
    names = [x[0] for x in B]
    parts = pickle.load(open(at("_parts.pkl"), "rb")) if os.path.exists(at("_parts.pkl")) else {}
    if "cloth" in o.only:
        t = time.time()
        b = volume(np.load(os.path.join(o.body, own + ".npz")) if o.body else whole(M, B), names)
        if look.get("child"):
            b = W.childish(b)
        b["skull"] = skull(M["head"]["v"], J, own)  # 蝴蝶结要知道头在哪儿
        real, box = W.sew, at("_sewn.pkl")

        def sew(jobs):
            if o.keep and os.path.exists(box):
                return pickle.load(open(box, "rb"))
            r = real(jobs)
            pickle.dump(r, open(box, "wb"))
            return r
        W.sew = sew
        pieces = look["wear"](b)
        if "glasses" in look or "cap" in look or "hat" in look:
            w = M["white"]["v"]
            w = w[w[:, 0] > 0]
            b.update(eye=(w.min(0) + w.max(0)) / 2, eye_w=np.ptp(w[:, 0]) / 2, head=M["head"]["v"])
        if "glasses" in look:
            pieces = pieces + W.glasses(b, **look["glasses"])
        if "cap" in look:
            pieces = pieces + W.flat_cap(b, **look["cap"])
        if "hat" in look:  # 别的帽子：自己就是一个裁法
            pieces = pieces + look["hat"](b)
        m = bake.bake(pieces, b, at("_cloth.png"), look.get("side", 2048))
        m["j"], m["w"] = bind(m, pieces, b, names)
        m.pop("part")
        if look.get("taper"):
            m["v"] = taper.taper(m, J, *look["taper"])
        if look.get("collar"):
            m["v"] = taper.collar(m, J, *look["collar"])
        parts["cloth"] = m
        hid = cover(pieces, M["skin"], b, look, names)
        if own != who:
            game = load(os.path.join(o.game, own + ".glb"))[0]
            hid, bare = shown(M["skin"], game["skin"], game["head"], hid)
            parts.pop("bare", None)
            if bare:
                parts["bare"] = bare
            print("%s 多盖住 %d 面皮，补上 %d 面" % (who, len(hid), len(bare["t"]) if bare else 0))
            hid = spots(game["skin"], hid)
        if own != who and hid and len(hid["in"]) < 12:  # 只多盖住几个点：台上那份减过面，一片也对不上，不如不剪
            hid = {}
        json.dump(hid if own != who else [int(x) for x in hid], open(at("_hide.json"), "w"), separators=(",", ":"))
        # 长头发要落在衣服外头：领子、肩膀留一份给梳头的用
        s = [W.shell(p["X"], p["close"]) for p in pieces if p["name"].startswith(("coat", "collar", "sleeve", "shirt", "knit"))]
        parts["over"] = [np.vstack([x[k][::4] for x in s]) for k in (0, 1)]
        print("%s 衣服 %d 面 %.1f 秒" % (who, len(m["t"]), time.time() - t))
    if "hair" in o.only and own == who:
        t = time.time()
        h, s = M["head"], M["skin"]
        c, R = skull(h["v"], J, who)
        low = h["v"][:, 1] < c[1] - .98 * R
        bv, bn = np.vstack([s["v"], h["v"][low]]), np.vstack([s["n"], h["n"][low]])
        if "over" in parts:
            bv, bn = np.vstack([bv, parts["over"][0]]), np.vstack([bn, parts["over"][1]])
        near = (bv[:, 1] > c[1] - 8.2 * R) & (np.abs(bv[:, 0]) < 2.8 * R)
        sc = groom.Scalp((h["v"] - c) / R, h["t"], ((bv[near] - c) / R, bn[near]))
        sc.fit, sc.joint = look.get("fit", 1.0) / R, (J["head"] - c) / R  # 借来的发束按米存，从头骨原点量
        m = look["hair"](sc)
        parts["hair"] = dict(v=m["v"] * R + c - J["head"], n=m["n"], t=m["t"], uv=m["uv"], uv2=m["uv2"], col=m["col"], tan=m["tan"])
        print("%s 头发 %d 面 %.1f 秒，头心 %s 半径 %.4f" % (who, len(m["t"]), time.time() - t, c.round(3), R))
    pickle.dump(parts, open(at("_parts.pkl"), "wb"))
    glb.write(at("_wear.glb"), B, [(k, parts[k]) for k in ("hair", "cloth", "bare") if k in parts], {})
    f = os.path.join(o.out, "wear.json")
    tones = {n: dict(**({"hair": x["shade"]} if "of" not in x else {}), pal=x["pal"], weave=x["weave"], **({"under": x["under"]} if "under" in x else {})) for n, x in looks.LOOKS.items()}
    json.dump(tones, open(f, "w"), ensure_ascii=False, indent=1)
    if o.install:
        install(who, own, o.out, o.game, tones[who], look.get("tex", 1536))


def install(who, own, out, game, tone, side):
    """季节衣服放进游戏：网格、贴图（缩到 side，转 webp）、多盖住的皮，wear.json 里添上颜色。底模和平常那身一个字节都不动。
    贴图的导入设置照平常那张抄：不是 Basis 的话安装包里不压缩，一张就是五六兆；网格不过 import/person.gd，就没有台上用的省点那份。"""
    import shutil
    from PIL import Image
    shutil.copy(os.path.join(out, who + "_wear.glb"), game)
    hide = os.path.join(out, who + "_hide.json")
    if len(json.load(open(hide))):
        shutil.copy(hide, game)
    elif os.path.exists(os.path.join(game, who + "_hide.json")):
        os.remove(os.path.join(game, who + "_hide.json"))
    own_cloth = "cloth" not in tone  # 布的图和别的一身共用就不另存：一模一样的图存两份，安装包白大（arch.test.mjs 会拦）
    if own_cloth:
        im = Image.open(os.path.join(out, who + "_cloth.png"))
        im = Image.merge(im.mode, [b.resize((side, side), Image.LANCZOS) for b in im.split()])  # 四个通道各管一样，不能按透明度混着缩
        im.save(os.path.join(game, who + "_cloth.webp"), quality=93, method=4, exact=True)
    for ext, kind in ("_cloth.webp", 'importer="texture"\ntype="CompressedTexture2D"'), ("_wear.glb", 'importer="scene"\nimporter_version=1\ntype="PackedScene"'):
        t = os.path.join(game, who + ext + ".import")
        if not os.path.exists(t) and (own_cloth or ext != "_cloth.webp"):
            s = open(os.path.join(game, own + ext + ".import")).read()
            open(t, "w").write("[remap]\n\n" + kind + "\n\n" + s[s.index("[params]"):])
    f = os.path.join(game, "wear.json")
    have = json.load(open(f))
    have[who] = tone
    json.dump(have, open(f, "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
