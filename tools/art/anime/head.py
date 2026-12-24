"""日漫脸的头：读抽好的底（head_*.npz），细分一层，按每个人的参数改脸型，形变键换成 ARKit 的名字。

坐标是底模自己的（米，没缩放），放到身上由 make.py 管。五官各是一块：face（脸、耳、脖子、后脑连成一张皮）、
white 眼白、iris 虹膜、line 眼线、lash 睫毛、brow 眉、mouth 口腔。
"""
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SOLO = ("white", "iris", "line", "lash", "brow", "mouth")
HAIR_EDGE = 5e-5


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Mesh:
    """一块网格：点、法线、贴图坐标、三角、形变（形变数 × 点 × 3）。"""

    def __init__(s, v, n, uv, t, m, tag=None):
        s.v, s.n, s.uv, s.t, s.m = v, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), uv, t, m
        s.tag = np.zeros(len(v), int) if tag is None else tag

    def finer(s):
        """每条边加一个中点，按两头的法线拱起来（PN 三角的边）：原来的点一个不动，眼线和眼眶不会错开。
        贴图接缝两边的点位置相同、法线相同，拱出来也相同，不裂。"""
        e = np.concatenate([s.t[:, [0, 1]], s.t[:, [1, 2]], s.t[:, [2, 0]]])
        u, inv = np.unique(np.sort(e, 1), axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        a, b = u[:, 0], u[:, 1]
        d = s.v[b] - s.v[a]
        dot = lambda x, y: (x * y).sum(1, keepdims=True)
        mid = (s.v[a] + s.v[b]) / 2 - (dot(d, s.n[a]) * s.n[a] - dot(d, s.n[b]) * s.n[b]) / 8
        k, o = len(s.t), len(s.v)
        i, j, l = inv[:k] + o, inv[k:2 * k] + o, inv[2 * k:] + o
        t = np.concatenate([np.stack(q, 1) for q in ((s.t[:, 0], i, l), (s.t[:, 1], j, i), (s.t[:, 2], l, j), (i, j, l))])
        half = lambda x: np.concatenate([x, (x[a] + x[b]) / 2])
        return Mesh(np.concatenate([s.v, mid]), half(s.n), half(s.uv), t, np.concatenate([s.m, (s.m[:, a] + s.m[:, b]) / 2], 1), np.concatenate([s.tag, np.maximum(s.tag[a], s.tag[b])]))

    def warp(s, f, wide=None, which=()):
        """整块过一遍变形函数；形变键和法线跟着走。which 这几个键改用 wide 来捏：窄眼睛的人眯着笑，照着压扁的眼捏出来是一条波浪线，得按睁大的眼捏，弧才拱得起来。"""
        h = 1e-4
        v = f(s.v)
        J = np.stack([(f(s.v + np.eye(3)[k] * h) - v) / h for k in range(3)], 2)   # 点 × 输出 × 输入
        n = np.linalg.solve(np.swapaxes(J, 1, 2), s.n[:, :, None])[:, :, 0]
        m = [f(s.v + d) - v for d in s.m]
        for i in which:
            k = soft(0, .0015, np.linalg.norm(s.m[i], axis=1))[:, None]   # 没动的点（另一只眼）不跟着变
            m[i] = m[i] * (1 - k) + (wide(s.v + s.m[i]) - v) * k
        return Mesh(v, n, s.uv, s.t, np.stack(m) if len(m) else s.m, s.tag)


def shut(f):
    """底模的嘴闭着也留一条毫米宽的缝，从缝里看得见牙：把上下两排边捏到一条线上。返回口裂上一处处的点（捏到一起的几个算一处），从右嘴角到左嘴角。"""
    t = f.weld[f.t]                                   # 按焊好的点找洞，贴图接缝不算边
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    e, c = np.unique(e, axis=0, return_counts=True)
    p = np.zeros((f.weld.max() + 1, 3))
    p[f.weld] = f.v
    r = np.unique(e[c == 1])
    r = r[(np.abs(p[r, 0]) < .035) & (p[r, 2] > p[:, 2].max() - .035) & (np.abs(p[r, 1] - np.median(p[r][np.abs(p[r, 0]) < .012][:, 1])) < .006)]
    r = r[np.argsort(p[r, 0])]
    out, i = [], 0
    while i < len(r):
        q = [k for k in r[i:] if p[k, 0] - p[r[i], 0] < 4e-4]
        m = np.isin(f.weld, q)
        f.v[m, 1:] = p[q][:, 1:].mean(0)
        out.append(np.where(m)[0])
        i += len(q)
    return out


def load(kind):
    d = np.load(os.path.join(HERE, "head_%s.npz" % kind))
    get = lambda n: [d[n + q].astype(float) if q != "_t" else d[n + q] for q in ("_v", "_n", "_uv", "_t")]
    zero = lambda v: np.zeros((len(d["targets"]),) + v.shape)
    V, N, U, T, M, G, o = [], [], [], [], [], [], 0
    for i, n in enumerate(("face", "ear", "neck1", "neck0")):
        v, nn, uv, t = get(n)
        V.append(v), N.append(nn), U.append(uv), T.append(t + o), G.append(np.full(len(v), i))
        M.append(d[n + "_m"].astype(float) if n + "_m" in d else zero(v))
        o += len(v)
    v, n = np.concatenate(V), np.concatenate(N)
    # 接缝两边的法线取平均，脸和脖子才是一张皮
    _, w = np.unique((v * 20000).round().astype(int), axis=0, return_inverse=True)
    w = w.reshape(-1)
    s = np.zeros((w.max() + 1, 3))
    np.add.at(s, w, n)
    skin = Mesh(v, s[w], np.concatenate(U), np.concatenate(T), np.concatenate(M, 1), np.concatenate(G))
    skin.weld = w
    out = {"face": skin}
    for n in SOLO:
        v, nn, uv, t = get(n)
        out[n] = Mesh(v, nn, uv, t, d[n + "_m"].astype(float))
    return out, {k[3:]: d[k].astype(float) for k in d.files if k.startswith("at_")}, [str(x) for x in d["targets"]]


# ---- 脸型 ----

class Face:
    """把底模的头捏成这个人。c 里的长度都是毫米，角度是度；不写的就是不动。"""

    def __init__(s, parts, c):
        s.c = c
        f = parts["face"]
        w = parts["white"].v
        L = w[w[:, 0] > 0]
        s.eye = np.array([(L[:, 0].min() + L[:, 0].max()) / 2, (L[:, 1].min() + L[:, 1].max()) / 2, 0])
        i = parts["iris"].v
        s.iris = i[i[:, 0] > 0].mean(0)
        v = f.v[(f.tag == 0)]
        mid = v[np.abs(v[:, 0]) < 1e-3]
        s.nose = mid[np.argmax(mid[:, 2])]
        s.chin = mid[np.argmin(mid[:, 1] - 0.4 * mid[:, 2])]
        m = parts["mouth"].v
        s.mouth = np.array([0, m[:, 1].max(), m[:, 2].max()])
        s.top = f.v[:, 1].max()

    def __call__(s, p, iris=False):
        c, mm = s.c, 1e-3
        p = p.copy()
        x0, y0 = np.abs(p[:, 0]), p[:, 1].copy()
        sg = np.sign(p[:, 0])
        front = soft(-0.005, 0.045, p[:, 2] - s.nose[2] + 0.10)          # 只动脸，后脑、耳朵不动
        # 下半张脸：眼底到颏，按高度收宽、拉长
        h = np.clip((s.eye[1] - 0.012 - y0) / (s.eye[1] - 0.012 - s.chin[1]), 0, 1.15)
        wide = np.interp(h, [0, .30, .55, .80, 1.0, 1.15], [1, c.get("cheek", 1), c.get("jaw", 1), c.get("chin_side", 1), c.get("chin", 1), c.get("chin", 1)])
        p[:, 0] = sg * x0 * (1 + (wide - 1) * front)
        under = 1 - soft(0.0, 0.05, s.chin[2] - p[:, 2] - 0.02)          # 颏底往后渐收，脖子不跟着拉长
        p[:, 1] -= c.get("long", 0) * mm * h * soft(0, .5, h) * np.maximum(under, 0) * front
        p[:, 2] += c.get("chin_out", 0) * mm * np.exp(-((h - 1) / .16) ** 2) * np.exp(-(x0 / .016) ** 2) * front
        # 眼：绕眼心放大、转、挪
        e = np.stack([x0 - s.eye[0], y0 - s.eye[1]], 1)
        g = np.exp(-np.maximum(np.hypot(e[:, 0] / 1.35, e[:, 1]) - 0.017, 0) ** 2 / (2 * .011 ** 2)) * front
        a = np.radians(c.get("tilt", 0))
        sx, sy = c.get("eye_w", 1), c.get("eye_h", 1)
        if iris:
            sx = sy = c.get("iris", 1)
            i = np.stack([x0 - s.iris[0], y0 - s.iris[1]], 1)
            q = i * [sx, sy] + (s.iris - s.eye)[:2] * [c.get("eye_w", 1), 1] + [0, c.get("iris_y", 0) * mm]
        else:
            q = np.stack([e[:, 0] * sx, np.where(e[:, 1] > 0, e[:, 1] * sy, e[:, 1] * c.get("eye_low", 1))], 1)
            q[:, 1] += np.tan(a) * e[:, 0] * sx
            q[:, 1] -= c.get("droop", 0) * mm * soft(.006, .022, e[:, 0])   # 眼尾往下带
        d = q - e + np.array([c.get("eye_x", 0), c.get("eye_y", 0)]) * mm
        p[:, 0] += sg * d[:, 0] * g
        p[:, 1] += d[:, 1] * g
        p[:, 2] += c.get("eye_z", 0) * mm * g - np.maximum(e[:, 0], 0) * c.get("wrap", 0) * g
        # 耳：底模的耳朵又大又招风，收小贴住
        if c.get("ear"):
            e = c["ear"]
            r = soft(.080, .090, x0) * (1 - soft(.0, .012, p[:, 2] - s.nose[2] + .115))
            p[:, 0] += sg * (np.minimum(x0, .086) + np.maximum(x0 - .086, 0) * e - x0) * r
            p[:, 1] += (y0 - s.eye[1] + .012) * (.5 + .5 * e - 1) * r
        # 眉
        b = np.exp(-((y0 - s.eye[1] - .038) / .010) ** 2) * front
        p[:, 1] += (c.get("brow_y", 0) * mm + np.tan(np.radians(c.get("brow_tilt", 0))) * (x0 - s.eye[0])) * b
        # 鼻
        r = np.exp(-((x0 / .013) ** 2 + ((y0 - s.nose[1]) / .020) ** 2)) * soft(.02, .0, s.nose[2] - p[:, 2])
        p[:, 2] += c.get("nose_z", 0) * mm * r
        p[:, 1] += c.get("nose_y", 0) * mm * r
        # 鼻头：蒜头鼻往两边宽、往前鼓（光收鼻梁不收鼻头，街坊就都是同一个小尖鼻子）
        r = np.exp(-((x0 / .017) ** 2 + ((y0 - s.nose[1] + .001) / .010) ** 2)) * soft(.030, .008, s.nose[2] - p[:, 2])
        p[:, 0] += sg * x0 * (c.get("nose_w", 1) - 1) * r
        # 鼻头大了是圆的：最尖那一点往回收，两边鼓出来，侧面看是个球，不是个尖
        w = max(c.get("nose_w", 1) - 1, 0)
        p[:, 2] += (w * 3.0 * np.exp(-(x0 / .011) ** 2 - ((y0 - s.nose[1] + .004) / .008) ** 2) - w * 4.2 * np.exp(-(x0 / .0045) ** 2 - ((y0 - s.nose[1]) / .0040) ** 2)) * mm
        # 眉骨往前、苹果肌往外往前：侧着看才有起伏
        p[:, 2] += c.get("brow_z", 0) * mm * np.exp(-((y0 - s.eye[1] - .021) / .008) ** 2 - (x0 / .046) ** 4) * front
        r = np.exp(-(((x0 - .042) / .019) ** 2 + ((y0 - s.eye[1] + .033) / .015) ** 2)) * front
        p[:, 0] += sg * c.get("apple", 0) * mm * .7 * r
        p[:, 2] += c.get("apple", 0) * mm * .7 * r
        # 四分之三侧面的外轮廓：眉尾鼓、眼窝凹、颧骨再鼓、到腮收。不捏的话那一侧是一条直线，脸就是个蛋（contour 几成，孩子脸圆，少一点）
        o = (y0 - s.eye[1]) / mm
        w = 1.7 * np.exp(-((o - 21) / 9) ** 2) - 2.3 * np.exp(-((o - 1) / 8.5) ** 2) + 1.9 * np.exp(-((o + 21) / 9.5) ** 2) - .9 * np.exp(-((o + 42) / 11) ** 2)
        r = w * c.get("contour", 1) * mm * soft(.030, .050, x0) * front * (1 - soft(.066, .076, x0))
        p[:, 0] += sg * .75 * r
        p[:, 2] += .66 * r
        # 太阳穴、额角的宽窄
        p[:, 0] += sg * x0 * (c.get("temple", 1) - 1) * soft(.004, .030, y0 - s.eye[1]) * front
        # 嘴
        r = np.exp(-((x0 / .030) ** 2 + ((y0 - s.mouth[1]) / .010) ** 2) ** 2) * front
        p[:, 1] += c.get("mouth_y", 0) * mm * r
        p[:, 0] += sg * x0 * (c.get("mouth_w", 1) - 1) * r
        return p


# ---- 形变键：底模的喜怒哀惊、眨眼、AIUEO，拆成左右，换成 ARKit 的名字 ----

def keys(parts, names, at, kind):
    ix = {n: i for i, n in enumerate(names)}
    left = {n: soft(-.004, .004, q.v[:, 0])[:, None] for n, q in parts.items()}

    def mix(spec, side=0, only=None):
        out = {}
        for n, q in parts.items():
            d = sum((w * q.m[ix[k]] for k, w in spec.items() if k in ix), np.zeros_like(q.v))
            if side:
                d = d * (left[n] if side > 0 else 1 - left[n])
            if only is not None:
                d = d * only(q.v)[:, None]
            out[n] = d
        return out
    K = {}
    eye_y = parts["white"].v[:, 1].mean()
    low = lambda v: 1 - soft(eye_y - .006, eye_y + .002, v[:, 1])
    far = lambda v: .65 * soft(at["eye_x"] - .030, at["eye_x"] + .030, np.abs(v[:, 0]))
    ups = lambda v: soft(-.0002, .0006, v[:, 1] - at["mouth_y"])
    for s, q, l in (1, "Left", "L"), (-1, "Right", "R"):
        K["eyeBlink" + q] = mix({"EYE_Close_" + l: 1})
        K["eyeHappy" + q] = mix({"EYE_Joy_" + l: 1})
        K["eyeSquint" + q] = mix({"EYE_Joy_" + l: .45}, only=low)
        K["cheekSquint" + q] = mix({"EYE_Joy_" + l: .22}, only=low)
        K["eyeWide" + q] = mix({"EYE_Surprised": 1}, s)
        K["browDown" + q] = mix({"BRW_Angry": 1}, s)
        K["browOuterUp" + q] = mix({"BRW_Surprised": 1}, s, far)
        K["mouthSmile" + q] = mix({"MTH_Fun": 1}, s)
        K["mouthFrown" + q] = mix({"MTH_Sorrow": .8} if kind == "boy" else {"MTH_Angry": 1}, s)
        K["mouthUpperUp" + q] = mix({"MTH_I": .5}, s, ups)
        K["mouthLowerDown" + q] = mix({"MTH_I": .5}, s, lambda v: 1 - ups(v))
        K["mouthStretch" + q] = mix({"MTH_I": .5}, s)
    K["browInnerUp"] = mix({"BRW_Sorrow": .9})
    K["jawOpen"] = mix({"MTH_A": 1})
    K["mouthPucker"] = mix({"MTH_U": .8})
    K["mouthFunnel"] = mix({"MTH_O": 1})
    K["mouthGrin"] = mix({"MTH_Joy": 1})
    K["mouthTri"] = mix({"MTH_A": .34, "MTH_E": .12})
    K["mouthHe"] = mix({"MTH_Sorrow": .8})
    for sg, q in (1, "Left"), (-1, "Right"):          # 整张嘴往一边歪
        K["mouth" + q] = {n: np.stack([sg * .007 * np.exp(-((v.v[:, 0] / .030) ** 2 + ((v.v[:, 1] - at["mouth_y"]) / .014) ** 2) ** 2)] + [np.zeros(len(v.v))] * 2, 1) * (n in ("face", "mouth")) for n, v in parts.items()}
    K["mouthSmirkLeft"] = {n: a * 1.15 + b * .1 for (n, a), b in zip(K["mouthSmileLeft"].items(), K["mouthFrownRight"].values())}
    return K
