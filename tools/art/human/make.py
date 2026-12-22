"""捏半写实的人：python3 tools/art/human/make.py [名字 ...] [--out 目录] [--size 贴图边长]

加 --wear 目录：头发衣服做好了，合起来放进游戏（client/art3d/humans）。贴图转成 webp，被衣服盖住的皮肤删掉。

出 <名字>.glb（head 带 ARKit 形变键、eyes、lash、mouth、teeth、skin，全部蒙皮）、三张脸的贴图、<名字>.json。
"""
import json
import os
import sys
import time

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import body  # noqa: E402
import paint  # noqa: E402
import person  # noqa: E402

# muscles3d.gd 用不到的表情键，不导出
UNUSED = ("tongueOut", "mouthClose", "cheekPuff", "jawForward", "jawLeft", "jawRight", "mouthLeft", "mouthRight", "mouthRollLower", "mouthRollUpper")
OUT = os.path.join(HERE, "../../../client/art3d/humans")


def landmarks(v, S, masks, girl):
    """面部定位点（本人左半边），单位米。"""
    at = lambda i: v[i].copy()
    up, lo = v[body.UPPER], v[body.LOWER]
    lm = dict(upper=up, lower=lo, inner=v[body.CANTHUS[0]].copy(), outer=v[body.CANTHUS[1]].copy(), tip=at(297), philtrum=at(343), chin=at(5211), glabella=at(169))
    e = v[body.group("helper-l-eye")]
    lm["eye"] = np.array([(e[:, 0].min() + e[:, 0].max()) / 2, (e[:, 1].min() + e[:, 1].max()) / 2, e[:, 2].max()])
    lm["fold"] = 0.0030 if girl else 0.0022
    lm["low"] = lo[len(lo) // 2]
    # 唇：从分区图反查哪些点是唇
    p, uv = (S.S @ v[S.src])[S.pick], S.uv
    m = np.asarray(masks["lips"])
    q = m[np.clip(((1 - uv[:, 1]) * m.shape[0]).astype(int), 0, m.shape[0] - 1), np.clip((uv[:, 0] * m.shape[1]).astype(int), 0, m.shape[1] - 1)] > 128
    L = p[q]
    lm["mouth"] = np.array([0, (v[474][1] + v[494][1]) / 2, v[466][2]])
    c = L[np.argmax(L[:, 0])]
    lm["corner"], lm["mouth_w"] = c, c[0]
    lm["seam"] = ([0, c[0] * 0.5, c[0]], [lm["mouth"][1], lm["mouth"][1] * 0.75 + c[1] * 0.25, c[1]])
    lm["ala"] = v[7101].copy()
    lm["cheek"] = np.array([lm["eye"][0] + 0.010, lm["tip"][1] + 0.008, lm["eye"][2] - 0.004])
    lm["brow_y"] = lm["eye"][1] + 0.02
    lm["mid"] = np.array([0, (lm["eye"][1] + lm["mouth"][1]) / 2, 0])
    return lm


def occlusion(p, n, meshes, rays=72, far=0.16):
    """每个顶点朝外打一把射线，看多少被挡住；朝里打一把，量那里的肉有多厚。"""
    import bpy  # noqa: F401  mathutils 由它带进来
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    V = np.concatenate([m[0] for m in meshes])
    off = np.cumsum([0] + [len(m[0]) for m in meshes])
    T = np.concatenate([m[1] + o for m, o in zip(meshes, off)])
    tree = BVHTree.FromPolygons(V.tolist(), T.tolist())
    i = np.arange(rays) + 0.5
    ph, z = np.pi * (1 + 5 ** 0.5) * i, 1 - 2 * i / rays
    D = np.stack([np.cos(ph) * np.sqrt(1 - z * z), np.sin(ph) * np.sqrt(1 - z * z), z], 1)
    ao, th = np.ones(len(p)), np.ones(len(p))
    for k in range(len(p)):
        a = p[k] + n[k] * 0.0006
        c = D @ n[k]
        s = tot = 0.0
        for d, w in zip(D[c > 0.08], c[c > 0.08]):
            h = tree.ray_cast(Vector(a), Vector(d), far)
            tot += w
            s += w if h[0] is None else w * min(1, h[3] / far) ** 0.6
        ao[k] = s / tot
        h = tree.ray_cast(Vector(p[k] - n[k] * 0.0008), Vector(-n[k]), 0.03)
        th[k] = 1.0 if h[0] is None else h[3] / 0.03
    return ao, th


def lashes(v, lm_pts, eye, girl, upper):
    """睫毛：一根一根的细弯片，根绑在睑缘上。返回网格和每个点跟着哪个睑缘点走。"""
    rng = np.random.default_rng(3)
    P, N, T, own, tip = [], [], [], [], []
    ids = body.UPPER if upper else body.LOWER
    q = v[ids]
    n = (96 if girl else 62) if upper else (30 if girl else 14)
    L0 = (0.0052 if girl else 0.0036) if upper else (0.0018 if girl else 0.0012)
    for i in range(n):
        t = np.clip((i + rng.uniform(-0.3, 0.3)) / (n - 1), 0.02, 1)
        f = t * (len(q) - 1)
        a = min(int(f), len(q) - 2)
        r = q[a] * (1 - f + a) + q[a + 1] * (f - a)
        out = (r - eye) * [0.45, 0.7, 1]             # 往前伸为主，不是炸开的一圈
        out /= np.linalg.norm(out)
        side = np.array([(t - 0.42) * 1.15, 0, 0])
        up = np.array([0, 1.0 if upper else -0.8, 0])
        L = L0 * (0.55 + 0.6 * np.sin(np.pi * min(1, 0.18 + t * 0.72))) * rng.uniform(0.8, 1.1)
        d0 = out * 1.0 + side * 0.5 - up * 0.22
        d0 /= np.linalg.norm(d0)
        clump = np.array([rng.normal(0, 0.14), 0, 0])
        pts = [r + (d0 * s + (up * 0.62 + side * 0.45 + clump) * s * s * 0.8) * L for s in (0, 0.33, 0.66, 1)]
        wd = np.cross(pts[1] - pts[0], out)
        wd = np.array([1.0, 0, 0]) - d0 * d0[0]
        wd /= np.linalg.norm(wd)
        k = len(P)
        for s, pt in zip((0, 1, 2, 3), pts):
            h = (0.00018 if girl else 0.00015) * (1 if upper else 0.7) * (1 - s / 3.4)
            P += [pt - wd * h, pt + wd * h]
            N += [out, out]
            tip += [s / 3, s / 3]
            own += [(ids[a], ids[a + 1], f - a)] * 2
        for s in range(3):
            T += [[k + 2 * s, k + 2 * s + 1, k + 2 * s + 3], [k + 2 * s, k + 2 * s + 3, k + 2 * s + 2]]
    return np.array(P), np.array(N), np.array(T), own, np.array(tip)


IRIS = 0.0077                                         # 虹膜半径：真人六毫米；头本身放大了一成二，再像戴了美瞳那样大一圈


def ball(c, r, iris):
    """眼球：半个球多一点，前面角膜微微鼓起。UV 是正面看出去的方向，虹膜在着色器里画。"""
    P, N, U, T = [], [], [], []
    A, B = 30, 40
    for i in range(A + 1):
        th = np.pi * 0.5 * (i / A) ** 1.2
        for j in range(B):
            ph = 2 * np.pi * j / B
            d = np.array([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), np.cos(th)])
            bump = 0.0009 / r * np.clip(1 - (np.sin(th) / (iris * 1.12 / r)) ** 2, 0, 1) if th < 1.2 else 0
            P.append(c + d * r * (1 + bump))
            N.append(d)
            U.append(d[:2])
    for i in range(A):
        for j in range(B):
            a, b = i * B + j, i * B + (j + 1) % B
            T += [[a, a + B, b + B], [a, b + B, b]]
    return np.array(P), np.array(N), np.array(T), np.array(U)


SHOWN = {"neck", "head", "el", "tw", "hand", "kn", "an", "ft"} | {f + i for f in ("thumb", "index", "middle", "ring", "pinky") for i in ("", "1", "2")}


def bite(q, sto, show):
    """牙的位置和牙缝。上切牙露在口裂下两到四毫米（show），下牙收在上牙里头。返回新位置和 UV2：x 是第几颗牙（缝在整数上，中线是 0），y 是冠高（切缘 0、牙龈 1）。"""
    q, uv = q.copy(), np.zeros((len(q), 2))
    cut = (q[:, 1].min() + q[:, 1].max()) / 2
    for up in True, False:
        m = q[:, 1] > cut if up else q[:, 1] <= cut
        p = q[m]
        lo, hi = p[:, 1].min(), p[:, 1].max()
        p[:, 1] += (sto - show - lo) if up else (sto - show - 0.0020 - hi)
        p[:, 2] -= 0.0008 if up else 0.0030
        # 牙弓近似抛物线，弧长按解析式走，牙宽照真人的一颗一颗分
        a = (p[:, 2].max() - p[:, 2].min()) / np.abs(p[:, 0]).max() ** 2
        x = np.linspace(0, 0.034, 200)
        arc = np.interp(np.abs(p[:, 0]), x, np.cumsum(np.r_[0, np.hypot(np.diff(x), np.diff(a * x * x))]))
        edge = np.cumsum([0, 8.6, 6.6, 7.6, 7.0, 6.8, 10, 10, 10] if up else [0, 5.4, 6.0, 6.9, 7.0, 7.1, 11, 11, 11]) / 1000
        uv[m] = np.stack([np.interp(arc, edge, np.arange(len(edge))) * np.sign(p[:, 0]), (p[:, 1] - p[:, 1].min()) / (hi - lo) if up else (p[:, 1].max() - p[:, 1]) / (hi - lo)], 1)
        q[m] = p
    return q, uv


def top4(w):
    j = np.argsort(-w, 1)[:, :4]
    x = np.take_along_axis(w, j, 1)
    x /= np.maximum(x.sum(1, keepdims=True), 1e-9)
    return j, x


def vnormals(p, t):
    n = np.zeros_like(p)
    c = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    for k in range(3):
        np.add.at(n, t[:, k], c)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def grow(c):
    i = c.get("ideal", 0.45)                          # 「理想比例」用几成：腿长留着，宽肩不要
    v = body.grow(c["sex"], c["age"], c["weight"], float(c["muscle"]), i)
    if c.get("fat"):                                  # 胖几成：在匀称和胖之间取
        v = v * c["fat"] + body.grow(c["sex"], c["age"], "averageweight", float(c["muscle"]), i) * (1 - c["fat"])
    if c.get("slim"):
        v = v * (1 - c["slim"]) + body.grow(c["sex"], c["age"], "minweight", float(c["muscle"]), i) * c["slim"]
    return v


def shape(c):
    """一个人的脸和身子（底模坐标），外加「把任意一版底模点变成这个人」的函数，表情的位移走同一个函数。"""
    raw = body.morph(grow(c), c["face"])
    b = body.group("body")
    k = c["height"] / np.ptp(raw[b][:, 1])
    q, fig = c["canon"], c.get("figure", {})
    k /= fig.get("head", 1)                           # canon 里的毫米说的是放大以后的头
    f = body.canon(raw, q, k * 1000 * fig.get("head", 1))
    m = 1 / 1000 / k / fig.get("head", 1)
    eyes = body.Eyes(f(raw), (q["eye_w"] * m, q["ic"] * m, q["eye_h"], q["ball"], q["out"] * m))
    faced = eyes(f(raw))
    form = body.Figure(faced, body.weights(), fig)
    big = lambda a: form(eyes(f(a)))
    k = c["height"] / np.ptp(big(raw)[b][:, 1])
    return raw, big, k


def make(name, out, size, wear=None):
    t0 = time.time()
    c = person.CAST[name]
    girl = c["sex"] == "female" and not c.get("minor") and c.get("lines", 0) < .8   # 上了妆的样子：密睫毛、眼线、唇色
    masks = {k: Image.open(os.path.join(HERE, "masks", k + ".png")) for k in ("lips", "eyelids", "ears")}
    raw, big, k = shape(c)
    v = big(raw)
    base = v.copy()
    b = body.group("body")
    w = body.weights()
    v, J, R = body.drop_arms(v * k, w)
    units = {}
    for u in body.META["targets"]:
        if u.startswith("unit/") and u[5:] not in UNUSED:
            units[u[5:]] = (big(raw + body.target(u)) - base) * k
    reg = body.regions()
    if c.get("minor"):                                # 未成年人不出身子：只留露在衣服外头的脖子、手、小臂、小腿，别处就是衣服本身
        d = np.array(body.ORDER)[np.argmax(w[body.F[reg["skin"]]].sum(1), 1)]
        reg["skin"] = reg["skin"][[n.split("_")[0] in SHOWN for n in d]]
    S = {n: body.Surf(body.F[f], body.FT[f], (c.get("level", 1) if n == "head" else 1 if n == "teeth" else 0)) for n, f in reg.items()}
    H = S["head"]

    def settle(q):                                    # 控制点落到极限曲面上：睑缘这种尖棱，两者能差出三毫米
        q = q.copy()
        q[H.src] = H.S[:len(H.src)] @ q[H.src]
        return q
    vs = settle(v)
    lm = landmarks(vs, H, masks, girl)
    meshes = []

    def add(n, p, nn, t, uv, uv2, W, morphs=None):
        j, x = top4(W)
        m = dict(v=p, n=nn, t=t, uv=uv, uv2=uv2, j=j, w=x)
        if morphs:
            m["morph"] = morphs
        meshes.append((n, m))
    hp, hn = H.at(v), H.normals(v)
    huv = body.head_uv(H.uv)
    huv[:, 1] = 1 - huv[:, 1]                         # 贴图往下长
    solid = [(S[n].at(v), S[n].t) for n in S]
    ep, el = {}, {}
    for s in "_l", "_r":
        e = v[body.group("helper%s-eye" % s.replace("_", "-"))]
        lo, hi = e.min(0), e.max(0)
        r = (hi[1] - lo[1]) / 2
        J["eye" + s] = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2] + r])
        ep[s] = ball(J["eye" + s], r, c.get("iris_r", IRIS))
        eye_r = r
        solid.append((ep[s][0], ep[s][2]))
    ao, th = occlusion(hp, hn, solid)
    # 曲率：法线变化除以走过的距离，1/r，按 1/(8 毫米) 归一
    e = np.concatenate([H.t[:, [0, 1]], H.t[:, [1, 2]], H.t[:, [2, 0]]])
    L = np.linalg.norm(hp[e[:, 0]] - hp[e[:, 1]], axis=1) + 1e-6
    cu = np.linalg.norm(hn[e[:, 0]] - hn[e[:, 1]], axis=1) / L
    acc, cnt = np.zeros(len(hp)), np.zeros(len(hp))
    for a in 0, 1:
        np.add.at(acc, e[:, a], cu)
        np.add.at(cnt, e[:, a], 1)
    curv = np.clip(acc / np.maximum(cnt, 1) * 0.008, 0, 1)
    print("  形 %.1f 秒" % (time.time() - t0), flush=True)
    at, hit = paint.raster(huv, H.t, np.concatenate([hp, hn, H.uv, np.stack([ao, th, curv], 1)], 1).astype(np.float32), size)
    P, N = at[..., :3], at[..., 3:6]
    col, h, mask, lip = paint.skin(P, N, at[..., 6:8], at[..., 8], at[..., 9], at[..., 10], lm, c, masks)
    # 身上那块皮没有贴图，颜色照脖子接缝那一圈取，接起来才看不出
    ed = np.sort(np.concatenate([H.t[:, [0, 1]], H.t[:, [1, 2]], H.t[:, [2, 0]]]), 1)
    ed, cnt = np.unique(ed, axis=0, return_counts=True)
    rim = np.unique(ed[cnt == 1])
    low = rim[hp[rim, 1] < lm["chin"][1]]
    px = np.clip((huv[low] * size).astype(int), 2, size - 3)
    c = dict(c, skin="#%02X%02X%02X" % tuple(int(x * 255 + 0.5) for x in np.median(col[px[:, 1], px[:, 0]], 0)))
    print("  颈色", c["skin"], len(low))
    im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    im(col).save(os.path.join(out, name + "_skin.png"))
    im(paint.height_normal(h, P)).save(os.path.join(out, name + "_normal.png"))
    im(mask).save(os.path.join(out, name + "_mask.png"))
    print("  贴图 %.1f 秒" % (time.time() - t0), flush=True)
    morph = {n: H.at(d) for n, d in units.items()}
    morph = {n: d for n, d in morph.items() if np.abs(d).max() > 1e-5}
    n0 = hn
    mm = {}
    for n, d in morph.items():
        mm[n] = (d, H.normals(v + units[n]) - n0)
    nape = rim[(hp[rim, 1] < lm["chin"][1] + 0.07) & (hp[rim, 2] < lm["chin"][2] - 0.045)]   # 接缝绕到耳后要高过下巴，嘴和眼的洞在前头
    fr, tuck = hem_of(hp, hn, H.t, np.union1d(low, nape))
    grow_ = lambda a: np.concatenate([a, a[fr]])
    mm = {n: (grow_(d), grow_(e_)) for n, (d, e_) in mm.items()}
    add("head", np.concatenate([hp, tuck[0]]), grow_(hn), np.concatenate([H.t, tuck[1]]), grow_(huv), grow_(np.stack([ao, th], 1)), grow_(H.weights(w)), mm)
    # 眼球
    pp, nn, tt, uu, u2, ww, o = [], [], [], [], [], [], 0
    for x, s in enumerate(("_l", "_r")):
        p, n, t, q = ep[s]
        W = np.zeros((len(p), len(body.ORDER)))
        W[:, body.ORDER.index("eye" + s)] = 1
        pp.append(p), nn.append(n), tt.append(t + o), uu.append(q), u2.append(np.full((len(p), 2), x)), ww.append(W)
        o += len(p)
    add("eyes", *[np.concatenate(a) for a in (pp, nn, tt, uu, u2, ww)])
    m = meshes[-1][1]                                 # 法线放眼轴、切线放右向，着色器靠它们转虹膜
    m["n"], m["tan"] = np.tile([0.0, 0, 1], (o, 1)), np.tile([1.0, 0, 0, 1], (o, 1))
    # 睫毛：左右两只、上下两排
    mir = body.MIRROR
    pp, nn, tt, tp, own, o = [], [], [], [], [], 0
    for up in True, False:
        p, n, t, w0, tip = lashes(vs, lm, J["eye_l"], girl, up)
        for flip in 1, -1:
            pp.append(p * [flip, 1, 1]), nn.append(n * [flip, 1, 1]), tt.append((t if flip > 0 else t[:, ::-1]) + o), tp.append(tip)
            own += [(a, b_, f) if flip > 0 else (mir[a], mir[b_], f) for a, b_, f in w0]
            o += len(p)
    ia, ib, fr = np.array([q[0] for q in own]), np.array([q[1] for q in own]), np.array([q[2] for q in own])[:, None]
    W = np.zeros((o, len(body.ORDER)))
    W[:, body.ORDER.index("head")] = 1
    lm_m = {n: (d[ia] * (1 - fr) + d[ib] * fr, np.zeros((o, 3))) for n, d in ((n, settle(d)) for n, d in units.items())}
    lm_m = {n: q for n, q in lm_m.items() if np.abs(q[0]).max() > 1e-5}
    tp = np.concatenate(tp)
    add("lash", np.concatenate(pp), np.concatenate(nn), np.concatenate(tt), np.stack([tp, tp], 1), np.stack([tp, tp], 1), W, lm_m)
    for n in "mouth", "teeth", "skin":
        s = S[n]
        q = s.at(v)
        uv2 = np.ones((len(q), 2))
        if n == "teeth":
            q, uv2 = bite(q, lm["mouth"][1], 0.0022 if c["sex"] == "female" else 0.0046)
        m = {a: (s.at(d), np.zeros((len(q), 3))) for a, d in units.items()} if n != "skin" else {}
        m = {a: d for a, d in m.items() if np.abs(d[0]).max() > 1e-5}
        Ww = s.weights(w)
        if n != "skin":
            Ww[:] = 0
            Ww[:, body.ORDER.index("head")] = 1
        t, qn, quv = s.t, s.normals(v), s.uv * [1, -1] + [0, 1]
        if n == "skin" and wear:                      # 衣服盖住的皮肤删掉
            gone = np.array(json.load(open(os.path.join(wear, name + "_hide.json"))), int)
            keep = np.ones(len(t), bool)
            keep[gone] = False
            edge = np.zeros(len(q), bool)
            edge[t[keep]] = True                      # 领口那一圈多留一排，领子晃开也不露洞
            keep |= edge[t].any(1) & (np.linalg.norm(q[t].mean(1) - J["neck"], axis=1) < 0.10)
            t = t[keep]
            on, t = np.unique(t, return_inverse=True)
            t = t.reshape(-1, 3)
            q, qn, quv, uv2, Ww = q[on], qn[on], quv[on], uv2[on], Ww[on]
        add(n, q, qn, t, quv, uv2, Ww, m)
    bones = []
    for n in body.ORDER:
        X = np.eye(4)
        X[:3, 3] = J[n]
        bones.append((n, body.ORDER.index(body.PARENT[n]) if body.PARENT[n] else -1, J[n], X))
    write(os.path.join(out, name + ".glb"), bones, meshes)
    d = lambda a, b_: float(np.linalg.norm(J[a] - J[b_]))
    top = v[b][:, 1].max()
    spec = dict(height=float(c["height"]), hr=float(top - J["head"][1]) * 0.5, head_c=[0.0, float((top - J["head"][1]) * 0.45), 0.01], hip_y=float(J["hips"][1]), torso=float(J["sh_l"][1] - J["hips"][1]), shoulder_y=float(J["sh_l"][1]),
                sh_half=float(J["sh_l"][0]) + 0.045, hip_half=float(J["th_l"][0]) / 0.52, waist=0.12 if girl else 0.14, thigh=d("th_l", "kn_l"), shin=d("kn_l", "an_l"), ankle=float(J["an_l"][1]), foot=0.23 if girl else 0.26,
                upper=d("sh_l", "el_l"), fore=d("el_l", "hand_l"), hand=d("hand_l", "middle2_l") * 1.45, arm_r=0.04, leg_r=0.065, depth=0.66, neck=d("neck", "head"))
    meta = dict(human=True, spec=spec, joints={n: [round(float(x), 6) for x in (J[n] - J[body.PARENT[n]] if body.PARENT[n] else J[n])] for n in body.ORDER},
                eye_r=float((v[body.group("helper-l-eye")][:, 1].max() - v[body.group("helper-l-eye")][:, 1].min()) / 2), iris=c["iris"], iris_r=round(c.get("iris_r", IRIS) / eye_r, 3), skin=c["skin"], pal={})
    with open(os.path.join(out, name + ".json"), "w") as f:
        json.dump(meta, f, ensure_ascii=False, separators=(",", ":"))
    import subprocess
    subprocess.run([sys.executable, os.path.join(HERE, "../figures/lids.py"), os.path.join(out, name)], check=True)  # 眼皮的账
    print("%s  %s 面  %d 个形变键  %.1f 秒" % (name, {n: len(m["t"]) for n, m in meshes}, len(mm), time.time() - t0), flush=True)


def hem_of(p, n, t, rim):
    """脖子接缝：头细分过、身子没有，两条边上的点对不齐，会漏出一串针眼。给头这一边加一圈九毫米的贴边，掖到身子的皮里头。
    返回贴边的点各抄哪个点、（位置，三角）。"""
    on = np.zeros(len(p), bool)
    on[rim] = True
    e = np.concatenate([t[:, [0, 1, 2]], t[:, [1, 2, 0]], t[:, [2, 0, 1]]])
    key = np.sort(e[:, :2], 1) @ [len(p), 1]
    _, inv, cnt = np.unique(key, return_inverse=True, return_counts=True)
    e = e[(cnt[inv.reshape(-1)] == 1) & on[e[:, 0]] & on[e[:, 1]]]
    d = np.zeros_like(p)
    for a in 0, 1:
        np.add.at(d, e[:, a], (p[e[:, 0]] + p[e[:, 1]]) / 2 - p[e[:, 2]])
    src = np.unique(e[:, :2])
    d = d[src] - n[src] * (d[src] * n[src]).sum(1, keepdims=True)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    new = np.full(len(p), -1)
    new[src] = np.arange(len(src)) + len(p)
    a, b = e[:, 0], e[:, 1]
    return src, (p[src] + d * 0.009 - n[src] * 0.0014, np.concatenate([np.stack([b, a, new[a]], 1), np.stack([b, new[a], new[b]], 1)]))


def publish(name, out, wear):
    """头发衣服和身子放到一处，贴图转 webp（一张两兆的法线图压到三百来 KB）。"""
    import shutil
    for q in "skin", "normal", "mask":
        p = os.path.join(out, "%s_%s.png" % (name, q))
        Image.open(p).save(p[:-3] + "webp", quality=93, method=4, exact=True)
        os.remove(p)
    Image.open(os.path.join(wear, name + "_cloth.png")).save(os.path.join(out, name + "_cloth.webp"), quality=93, method=4, exact=True)
    shutil.copy(os.path.join(wear, name + "_wear.glb"), out)
    for f in "wear.json", "hair_cards.png":
        shutil.copy(os.path.join(wear, f), out)


def write(path, bones, meshes):
    sys.path.insert(0, os.path.join(HERE, "../figures"))
    import glb
    glb.write(path, bones, meshes, {})


if __name__ == "__main__":
    args = sys.argv[1:]
    opt = {"--out": "", "--size": "2048", "--wear": ""}
    for q in list(opt):
        if q in args:
            i = args.index(q)
            opt[q] = args[i + 1]
            del args[i:i + 2]
    out, wear = opt["--out"] or OUT, opt["--wear"]
    os.makedirs(out, exist_ok=True)
    for nm in args or list(person.CAST):
        make(nm, out, int(opt["--size"]), wear)
        if wear:
            publish(nm, out, wear)
