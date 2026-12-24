"""人体：从 CC0 底模揉出一个人。形变 → 细分 → 摆成垂手 → 骨架和权重。

坐标：米，脚底在原点，脸朝 +Z，+X 是本人的左手。骨头名字沿用人物动作层的那一套，另加眼球和分开的手指。
"""
import json
import os

import numpy as np
from scipy import sparse

HERE = os.path.dirname(os.path.abspath(__file__))
_B = np.load(os.path.join(HERE, "base.npz"))
META = json.loads(bytes(_B["meta"]).decode())
F, FT, G, UV = _B["f"].astype(int), _B["ft"].astype(int), _B["g"].astype(int), _B["t"].astype(float)
GROUP = {n: i for i, n in enumerate(META["groups"])}
NV = len(_B["v"])


def target(name):
    a, b = META["targets"][name]
    out = np.zeros((NV, 3))
    np.add.at(out, _B["ti"][a:b].astype(int), _B["td"][a:b] / 1000.0)
    return out


def group(name):
    return np.unique(F[G == GROUP[name]])


def grow(sex, age, weight="averageweight", muscle="averagemuscle", ideal=1.0):
    """性别、年龄、胖瘦的大形。age：child / young / old，或 (a, b, t) 在两段之间取。"""
    if isinstance(muscle, float):
        return grow(sex, age, weight, "averagemuscle", ideal) * muscle + grow(sex, age, weight, "minmuscle", ideal) * (1 - muscle)
    if isinstance(age, tuple):
        a, b, t = age
        return grow(sex, a, weight, muscle, ideal) * (1 - t) + grow(sex, b, weight, muscle, ideal) * t
    u = "%s-%s-%s-%s" % (sex, age, muscle, weight)
    v = _B["v"].astype(float) + target("macro/universal-" + u) + target("macro/asian-%s-%s" % (sex, age))
    return v + ideal * target("macro/" + u + "-idealproportions")


def morph(v, face):
    v = v.copy()
    for k, w in face.items():
        d, n = k.split("/")
        for q in (("l" + n[1:], "r" + n[1:]) if n.startswith("*-") else (n,)):
            v += w * target(d + "/" + q)
    return v


# ---- 细分（Catmull-Clark），写成稀疏矩阵：表情的位移走同一个矩阵 ----
def catmull(f, n, linear=False):
    nf = len(f)
    e = np.stack([f, np.roll(f, -1, 1)], 2).reshape(-1, 2)
    es = np.sort(e, 1)
    uq, inv, cnt = np.unique(es, axis=0, return_inverse=True, return_counts=True)
    inv = inv.reshape(-1)
    ne = len(uq)
    fi = np.repeat(np.arange(nf), 4)
    A_f = sparse.csr_matrix((np.full(nf * 4, 0.25), (fi, f.reshape(-1))), (nf, n))
    mid = sparse.csr_matrix((np.full(ne * 2, 0.5), (np.repeat(np.arange(ne), 2), uq.reshape(-1))), (ne, n))
    if linear:
        A_e, A_v = mid, sparse.identity(n, format="csr")
    else:
        ef = sparse.csr_matrix((np.ones(nf * 4), (inv, fi)), (ne, nf))
        inner = (cnt == 2).astype(float)
        A_e = sparse.diags(0.5 * inner) @ mid + sparse.diags(0.25 * inner) @ ef @ A_f + sparse.diags(1 - inner) @ mid
        val_f = np.bincount(f.reshape(-1), minlength=n).astype(float)
        ve = sparse.csr_matrix((np.ones(ne * 2), (uq.reshape(-1), np.repeat(np.arange(ne), 2))), (n, ne))
        val = np.maximum(np.asarray(ve.sum(1)).reshape(-1), 1)
        vf = sparse.csr_matrix((np.ones(nf * 4), (f.reshape(-1), fi)), (n, nf))
        rim_e = 1 - inner
        rim = np.asarray(ve @ rim_e).reshape(-1) > 0
        i_v = sparse.diags((~rim).astype(float))
        smooth = sparse.diags(1 / val / np.maximum(val_f, 1)) @ vf @ A_f + sparse.diags(2 / val / val) @ ve @ mid + sparse.diags((val - 3) / val)
        edge = sparse.diags(0.25 * np.ones(n)) @ ve @ sparse.diags(rim_e) @ mid + sparse.diags(0.5 * np.ones(n))
        A_v = i_v @ smooth + sparse.diags(rim.astype(float)) @ edge
    ei = inv.reshape(-1, 4) + n
    ff = np.arange(nf) + n + ne
    q = np.stack([np.stack([f[:, k], ei[:, k], ff, ei[:, k - 1]], 1) for k in range(4)], 1).reshape(-1, 4)
    return q, sparse.vstack([A_v, A_e, A_f]).tocsr()


class Surf:
    """一片曲面：从若干底模面片细分 k 次。at(v) 给出顶点，uv 按 (点, 贴图点) 拆开。"""

    def __init__(s, faces, uvfaces, level):
        s.src = np.unique(faces)
        m = np.zeros(NV, int)
        m[s.src] = np.arange(len(s.src))
        f = m[faces]
        s.ut = np.unique(uvfaces)
        mt = np.zeros(len(UV), int)
        mt[s.ut] = np.arange(len(s.ut))
        ft = mt[uvfaces]
        S, T, n, nt = sparse.identity(len(s.src), format="csr"), sparse.identity(len(s.ut), format="csr"), len(s.src), len(s.ut)
        for _ in range(level):
            f, a = catmull(f, n)
            ft, b = catmull(ft, nt, True)
            S, T = a @ S, b @ T
            n, nt = S.shape[0], T.shape[0]
        # 再往下细分两回只取原来那些点：等于落到极限曲面上
        g, m2, L = f, n, sparse.identity(n, format="csr")
        for _ in range(2):
            g, a = catmull(g, m2)
            L = a @ L
            m2 = L.shape[0]
        s.S = (L[:n] @ S).tocsr()
        s.W = S
        pair, inv = np.unique(np.stack([f.reshape(-1), ft.reshape(-1)], 1), axis=0, return_inverse=True)
        s.pick, s.uv = pair[:, 0], (T @ UV[s.ut])[pair[:, 1]]
        s.q = inv.reshape(-1, 4)
        s.f = f
        s.t = np.concatenate([s.q[:, [0, 1, 2]], s.q[:, [0, 2, 3]]])

    def at(s, v):
        return (s.S @ v[s.src])[s.pick]

    def normals(s, v):
        p = s.S @ v[s.src]
        a, b = p[s.f[:, 2]] - p[s.f[:, 0]], p[s.f[:, 3]] - p[s.f[:, 1]]
        c = np.cross(a, b)
        n = np.zeros_like(p)
        for k in range(4):
            np.add.at(n, s.f[:, k], c)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        return n[s.pick]

    def weights(s, w):
        return (s.W @ w[s.src])[s.pick]


# ---- 骨架 ----
PARENT = {"root": None, "hips": "root", "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
for _n in "lr":
    PARENT.update({k + "_" + _n: v if v in ("chest", "hips", "head") else v + "_" + _n for k, v in {
        "cl": "chest", "sh": "cl", "sb": "cl", "el": "sh", "eb": "sh", "tw": "el", "hand": "el",
        "thumb1": "hand", "thumb2": "thumb1", "index1": "hand", "index2": "index1", "middle1": "hand", "middle2": "middle1",
        "ring1": "hand", "ring2": "ring1", "pinky1": "hand", "pinky2": "pinky1",
        "th": "hips", "hb": "hips", "kn": "th", "kb": "th", "an": "kn", "ft": "an", "eye": "head"}.items()})
ORDER = list(PARENT)

# 底模的骨头归到哪一节
OWN = {"root": "hips", "pelvis": "hips", "spine05": "hips", "spine04": "spine", "spine03": "spine", "spine02": "chest", "spine01": "chest", "breast": "chest",
       "neck01": "neck", "neck02": "neck", "neck03": "neck", "clavicle": "cl", "shoulder01": "cl", "upperarm01": "sh", "upperarm02": "sh",
       "lowerarm01": "el", "lowerarm02": "tw", "wrist": "hand", "metacarpal": "hand", "upperleg01": "th", "upperleg02": "th", "lowerleg01": "kn", "lowerleg02": "kn",
       "foot": "an", "toe": "ft", "finger1-1": "thumb1", "finger1-2": "thumb1", "finger1-3": "thumb2"}
for _i, _k in enumerate(["index", "middle", "ring", "pinky"]):
    OWN.update({"finger%d-1" % (_i + 2): _k + "1", "finger%d-2" % (_i + 2): _k + "2", "finger%d-3" % (_i + 2): _k + "2"})
AT = {"hips": "joint-pelvis", "spine": "joint-spine-4", "chest": "joint-spine-2", "neck": "joint-neck", "head": "joint-head", "cl": "clavicle", "sh": "shoulder",
      "el": "elbow", "hand": "hand", "th": "upper-leg", "kn": "knee", "an": "ankle", "ft": "toe-3-1",
      "thumb1": "finger-1-1", "thumb2": "finger-1-3", "index1": "finger-2-1", "index2": "finger-2-2", "middle1": "finger-3-1", "middle2": "finger-3-2",
      "ring1": "finger-4-1", "ring2": "finger-4-2", "pinky1": "finger-5-1", "pinky2": "finger-5-2"}


HANDS = tuple(f + i for f in ("thumb", "index", "middle", "ring", "pinky") for i in ("", "1", "2"))


def weights():
    """底模 163 根骨头的权重折到我们的骨架上。脸上的肌肉骨都归头，表情走形变键。"""
    w = np.zeros((NV, len(ORDER)))
    for i, b, x in zip(_B["wi"].astype(int), _B["wb"].astype(int), _B["ww"].astype(float)):
        n = META["bones"][b]
        side = "_l" if n.endswith(".L") else "_r" if n.endswith(".R") else ""
        k = n[:-2] if side else n
        o = OWN.get(k) or OWN.get(k.split("-")[0].rstrip("0123456789")) or ("head" if k != "eye" else "eye")
        full = o + side if o in ("cl", "sh", "el", "tw", "hand", "th", "kn", "an", "ft", "eye") or o[-1] in "12" else o
        w[i, ORDER.index(full)] += x
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    # 关节两边对半的地方交给半角骨，弯的时候不塌
    for a, b, h in (("cl", "sh", "sb"), ("sh", "el", "eb"), ("hips", "th", "hb"), ("th", "kn", "kb")):
        for s in "_l", "_r":
            ia, ib, ih = ORDER.index(a + s if a != "hips" else a), ORDER.index(b + s), ORDER.index(h + s)
            m = np.minimum(w[:, ia], w[:, ib])
            w[:, ia] -= m
            w[:, ib] -= m
            w[:, ih] += 2 * m
    return w


def joints(v):
    J = {"root": np.zeros(3)}
    for k, g in AT.items():
        if g.startswith("joint-"):
            J[k] = v[group(g)].mean(0)
        else:
            J[k + "_l"], J[k + "_r"] = v[group("joint-l-" + g)].mean(0), v[group("joint-r-" + g)].mean(0)
    for s in "_l", "_r":
        J["sb" + s], J["eb" + s], J["hb" + s], J["kb" + s] = J["sh" + s], J["el" + s], J["th" + s], J["kn" + s]
        J["tw" + s] = J["el" + s] * 0.45 + J["hand" + s] * 0.55
        e = v[group("helper%s-eye" % s.replace("_", "-"))]
        lo, hi = e.min(0), e.max(0)
        J["eye" + s] = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2] + (hi[1] - lo[1]) / 2])
    return J


def _to(a, b):
    """把方向 a 转到 b 的最短旋转。"""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    c = np.cross(a, b)
    K = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]])
    return np.eye(3) + K + K @ K / (1 + a @ b)


class Figure:
    """体型：底模的「理想比例」肩宽头小，是健美杂志的身材。这里收肩、薄胸背、细脖子、小手，再把头放大到七头身出头。
    c：shoulder（肩和胸收窄几成）、chest（胸背薄几成）、head（头放大几倍）、neck（脖子细几成）、hands（手收几成）、
    legs（腿拉长几成，总高不变，腰线就上去了）、waist（腰收几成）、feet（脚收几成）。"""

    def __init__(s, v, w, c):
        J = joints(v)
        i = lambda *n: w[:, [k for k, o in enumerate(ORDER) if o.split("_")[0] in n]].sum(1)
        b = group("body")
        from scipy.spatial import cKDTree
        near = b[cKDTree(v[b]).query(v)[1]]           # 辅助面片（关节、牙）没有权重，跟着最近的皮肤走
        bare = w.sum(1) < 0.5
        pick = lambda a: np.where(bare, a[near], a)
        arm = pick(i("sh", "eb", "el", "tw", "hand", *HANDS) + 0.6 * i("sb") + 0.35 * i("cl"))
        s.J, s.c = J, c
        s.arm = np.clip(arm, 0, 1)
        s.head = pick(i("head", "eye"))
        s.hand = {q: pick(w[:, [k for k, o in enumerate(ORDER) if o.endswith("_" + q) and o.split("_")[0] in ("hand",) + HANDS]].sum(1)) for q in "lr"}
        s.neck = pick(i("neck"))
        s.foot = {q: pick(w[:, [k for k, o in enumerate(ORDER) if o.endswith("_" + q) and o.split("_")[0] in ("an", "ft")]].sum(1)) for q in "lr"}
        s.high = soft(J["spine"][1], J["chest"][1] + 0.6 * (J["sh_l"][1] - J["chest"][1]), v[:, 1]) * (1 - s.head)

    def __call__(s, v):
        c, J = s.c, s.J
        v = v.copy()
        for q in "lr":
            v += (v - J["hand_" + q]) * (s.hand[q] * -c.get("hands", 0))[:, None]
            v[:, [0, 2]] += (v - J["an_" + q])[:, [0, 2]] * (s.foot[q] * -c.get("feet", 0))[:, None]
        tall = J["head"][1] - J["an_l"][1]
        if c.get("waist"):
            y0 = J["spine"][1] * .55 + J["chest"][1] * .45
            nip = c["waist"] * np.exp(-((v[:, 1] - y0) / (.075 * tall)) ** 2) * (1 - s.arm)
            v[:, 0] -= v[:, 0] * nip
            v[:, 2] -= (v[:, 2] - J["spine"][2]) * nip * .6
        if c.get("belly"):                            # 肚子：肚脐上下往前鼓一个圆，两边也带宽一点；占身高的几分之几
            y0 = J["hips"][1] * .45 + J["spine"][1] * .55
            z0 = J["spine"][2]
            up = v[:, 1] - y0
            o = np.exp(-(up / np.where(up > 0, .105 * tall, .080 * tall)) ** 2) * (1 - s.arm)
            f = soft(-.02, .09, v[:, 2] - z0)
            v[:, 2] += c["belly"] * tall * o * f * np.clip(1 - (v[:, 0] / (.17 * tall)) ** 2, 0, 1) ** .5
            v[:, 0] += v[:, 0] * c["belly"] * 1.6 * o
        if c.get("legs"):                             # 胯以下往下拉，胯以上整块挪；胳膊跟着上身走
            hip, d = J["th_l"][1], .02 * tall
            low = hip - d * np.logaddexp(0, (hip - v[:, 1]) / d)
            v[:, 1] += c["legs"] * (low * (1 - s.arm) + hip * s.arm - hip)
        sx, a = J["sh_l"][0], c.get("shoulder", 0)
        sg, ax = np.sign(v[:, 0]), np.abs(v[:, 0])
        body = (1 - s.arm) * s.high * np.minimum(ax, sx)
        v[:, 0] -= sg * a * (body + s.arm * sx)
        cz = J["chest"][2]
        v[:, 2] -= (v[:, 2] - cz) * c.get("chest", 0) * s.high * (1 - s.neck)
        n0 = J["neck"] * 0.5 + J["head"] * 0.5
        thin = c.get("neck", 0) * s.neck
        v[:, 0] -= v[:, 0] * thin
        v[:, 2] -= (v[:, 2] - n0[2]) * thin
        h = c.get("head", 1) - 1
        return v + (v - J["head"]) * (h * s.head)[:, None]


def drop_arms(v, w, slope=0.0):
    """底模胳膊是张开的：蒙皮转到垂手直腿，手心朝腿，手指放松地顺下去。slope 是锁骨再往下放几度：底模端着肩，穿上衣服像挂在衣架上。返回新顶点、新关节、每节的旋转。"""
    J = joints(v)
    R = {k: np.eye(3) for k in ORDER}
    P = {"root": np.zeros(3)}
    down = np.array([0, -1.0, 0])
    aim = {}
    for s, x in ("_l", 1.0), ("_r", -1.0):
        aim["sh" + s] = ("el" + s, np.array([0.13 * x, -1, -0.03]))
        aim["el" + s] = ("hand" + s, np.array([0.05 * x, -1, 0.10]))
        aim["hand" + s] = ("middle1" + s, np.array([-0.02 * x, -1, 0.10]))
        aim["th" + s] = ("kn" + s, np.array([-0.015 * x, -1, 0.01]))
        aim["kn" + s] = ("an" + s, np.array([-0.005 * x, -1, -0.03]))
        if slope:
            d, a = J["sh" + s] - J["cl" + s], np.radians(-slope * x)
            aim["cl" + s] = ("sh" + s, np.array([d[0] * np.cos(a) - d[1] * np.sin(a), d[0] * np.sin(a) + d[1] * np.cos(a), d[2]]))
    for k in ORDER[1:]:
        p = PARENT[k]
        base = R[p]
        if k in aim:
            c, d = aim[k]
            r = _to(J[c] - J[k], d) @ np.eye(3)
            if k[:4] == "hand":                       # 手背朝外、虎口朝前
                x = 1.0 if k.endswith("_l") else -1.0
                across = r @ (J["index1" + k[4:]] - J["pinky1" + k[4:]])
                ax = d / np.linalg.norm(d)
                want = np.array([0.18 * -x, 0, 1.0])
                a = across - ax * (across @ ax)
                b = want - ax * (want @ ax)
                a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
                t = np.arctan2(np.cross(a, b) @ ax, a @ b)
                K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
                r = (np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K) @ r
            R[k] = r
        elif k[:2] in ("an", "ft"):
            R[k] = np.eye(3)
        else:
            R[k] = base
        P[k] = P[p] + R[p] @ (J[k] - J[p])
    for s in "_l", "_r":                              # 半角骨、拧转骨
        for h, a, b in ("sb", "cl", "sh"), ("eb", "sh", "el"), ("hb", "hips", "th"), ("kb", "th", "kn"):
            m = R[a + s if a != "hips" else a] + R[b + s]
            u, _, vt = np.linalg.svd(m)
            R[h + s] = u @ vt
        m = R["el" + s] * 0.45 + R["hand" + s] * 0.55
        u, _, vt = np.linalg.svd(m)
        R["tw" + s] = u @ vt
    out = np.zeros_like(v)
    for i, k in enumerate(ORDER):
        m = w[:, i] > 0
        out[m] += w[m, i:i + 1] * ((v[m] - J[k]) @ R[k].T + P[k])
    lost = w.sum(1) < 0.5                             # 没权重的辅助面片
    out[lost] = v[lost]
    lift = out[group("body")][:, 1].min()
    out[:, 1] -= lift
    for k in P:
        if k != "root":
            P[k] = P[k] - np.array([0, lift, 0])
    return out, P, R


# 睑缘前唇那一圈，从内眦到外眦：睫毛根、眼线、卧蚕都从这儿量
UPPER = [11490, 11485, 11484, 11483, 11465, 11466, 11467, 11468, 11469, 11470, 11471]
LOWER = [6853, 6856, 13378, 6831, 6828, 6825, 6820, 6817, 13379]


def _mirror():
    from scipy.spatial import cKDTree
    v = _B["v"].astype(float)
    return cKDTree(v).query(v * [-1, 1, 1])[1]


MIRROR = _mirror()                                    # 左右对称的点号：右眼的睑缘从左眼找


CANTHUS = 7795, 7753                                  # 内眦、外眦（本人左眼）


SKIN = np.zeros(NV, bool)
SKIN[group("body")] = True


def rough_normals(v):
    f = F[G == GROUP["body"]]
    c = np.cross(v[f[:, 2]] - v[f[:, 0]], v[f[:, 3]] - v[f[:, 1]])
    n = np.zeros_like(v)
    for k in range(4):
        np.add.at(n, f[:, k], c)
    return n


def _smooth(times=3):
    f = F[G == GROUP["body"]]
    i, j = f.reshape(-1), np.roll(f, -1, 1).reshape(-1)
    a = sparse.csr_matrix((np.ones(len(i)), (i, j)), (NV, NV))
    a = ((a + a.T) > 0).astype(float) + sparse.identity(NV)
    a = sparse.diags(1 / np.asarray(a.sum(1)).reshape(-1)) @ a
    m = a
    for _ in range(times - 1):
        m = a @ m
    return m


SMOOTH = _smooth()


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# 量脸用的点：眉间、鼻下点、口裂上下、颏下点、鼻尖、鼻翼
GLABELLA, SUBNASALE, STOMION, MENTON, TIP, ALA, GONION_BACK = 136, 343, (474, 494), 5211, 297, (7101, 7051, 7052, 7053, 11685), 62


def canon(v, c, k):
    """把脸收到标准比例（c 里都是毫米，k 是底模单位到毫米）。返回和表情共用的变形函数。

    先按高度重排三庭（眼、鼻下、口裂、颏各到各的位置），再按高度收宽窄（颧、口、颏三处定宽，中间圆滑过渡），
    最后在鼻翼、口裂两处各自调宽。都是整片的平滑变形，不会起棱。"""
    from scipy.interpolate import PchipInterpolator
    b = group("body")
    e = v[group("helper-l-eye")]
    ey, ez = (e[:, 1].min() + e[:, 1].max()) / 2, e[:, 2].max()
    sub, chin = v[SUBNASALE, 1], v[MENTON, 1]
    sto = (v[STOMION[0], 1] + v[STOMION[1], 1]) / 2
    ys = [ey - q / k for q in (0, c["sub"], c["sto"], c["chin"])]
    fy = PchipInterpolator([chin - 200 / k, chin - 60 / k, chin, sto, sub, ey, ey + 40 / k, ey + 300 / k],
                           [chin - 200 / k, chin - 60 / k, ys[3], ys[2], ys[1], ey, ey + 40 / k, ey + 300 / k], extrapolate=True)

    def width(y):
        m = (np.abs(v[b][:, 1] - y) < 4 / k) & (v[b][:, 2] > ez - GONION_BACK / k)
        return 2 * np.abs(v[b][m][:, 0]).max() * k
    # 正面轮廓：颧弓最宽，往下一路外凸着收到颏（高度、占颧宽的几成）；hold 是管多严，老人的腮肉要留着，管松一点
    zy = max(width(y) for y in np.linspace(ey - 25 / k, ey, 8))
    st = [(chin + 9 / k, c["w_tip"]), ((sto + chin) / 2, c["w_chin"]), (sto, c["w_sto"]), (sub, c["w_sub"])]
    g = c["zyg"] / zy
    fx = PchipInterpolator([chin - 200 / k, chin - 60 / k, chin - 12 / k] + [y for y, _ in st] + [ey - 12 / k, ey + 30 / k, ey + 90 / k, ey + 300 / k],
                           [1, 1, ((st[0][1] * c["zyg"] / width(st[0][0]) / g) ** c.get("hold", 1) * g + 1) / 2] + [(r * c["zyg"] / width(y) / g) ** c.get("hold", 1) * g for y, r in st] + [g, (g * 2 + 1) / 3, (g + 2) / 3, 1], extrapolate=True)
    al = 2 * max(v[i, 0] for i in ALA) * k * float(fx(sub))
    head = lambda q: soft(chin - 120 / k, chin - 20 / k, q[:, 1])
    sy = (v[STOMION[0]] * [0, 1, 1]) + [0, fy(sto) - v[STOMION[0], 1], 0]

    tip = v[TIP, 1]
    vy = fy(v[:, 1])
    jaw = (SKIN * soft(12 / k, 36 / k, np.abs(v[:, 0])) * (np.abs(v[:, 0]) < 1.2) * soft(ys[3] - 45 / k, ys[3] - 15 / k, vy) * (1 - soft(ys[2] + 14 / k, ys[2] + 38 / k, vy)) * soft(ez - 95 / k, ez - 75 / k, v[:, 2]))[:, None] * c.get("jaw", .8)

    def f(q):
        q = q.copy()
        arm = (np.abs(q[:, 0]) > 1.2) | (q[:, 1] < chin - 58 / k)  # 肩膀、胳膊、脖子往下不动
        x, y = q[:, 0] * np.where(arm, 1, fx(q[:, 1])), np.where(arm, q[:, 1], fy(q[:, 1]))
        ny = fy(sub) + 5 / k                          # 鼻翼
        t = np.exp(-((y - ny) / (11 / k)) ** 2) * (1 - soft(17 / k, 34 / k, np.abs(x))) * soft(ez - 20 / k, ez + 2 / k, q[:, 2])
        x = x * (1 + (c["alar"] / al - 1) * t)
        my = sy[1]                                    # 口裂：宽和厚薄
        t = np.exp(-((y - my) / (14 / k)) ** 2) * (1 - soft(26 / k, 48 / k, np.abs(x))) * soft(ez - 35 / k, ez - 12 / k, q[:, 2])
        x = x * (1 + (c["mouth"] - 1) * t)
        t = (1 - soft(6 / k, 20 / k, np.abs(y - my))) * (1 - soft(24 / k, 42 / k, np.abs(x))) * soft(ez - 35 / k, ez - 12 / k, q[:, 2])
        y = my + (y - my) * (1 + (c["lip"] - 1) * t)
        z = q[:, 2].copy()                            # 侧脸：鼻尖、嘴、颏各往前往后挪几毫米
        for cy, wy, wx, back, n in ((fy(tip), 10, 17, 24, "nose_z"), (my, 13, 34, 38, "mouth_z"), (ys[3] + 9 / k, 13, 30, 38, "chin_z")):
            t = np.exp(-((y - cy) / (wy / k)) ** 2) * np.exp(-(x / (wx / k)) ** 2) * soft(ez - back / k, ez - (back - 24) / k, z)
            z = z + c.get(n, 0) / k * t
        t = np.exp(-((y - fy(sub) - 3 / k) / (12 / k)) ** 2) * soft(64 / k, 72 / k, np.abs(x)) * (1 - soft(ez - 70 / k, ez - 55 / k, z)) * ~arm
        x = x - np.sign(x) * t * c.get("lobe", 4.5) / k   # 耳垂贴着脸，不往外翻
        q = np.stack([x, y, z], 1)
        for w in (1, -c.get("back", .85)) * c.get("jaws", 3):                       # 下颌缘收窄以后会折出一道棱，抹圆；一收一放（Taubin），脸不跟着瘦
            q = q + (SMOOTH @ q - q) * jaw * w
        return q
    return f


def _laplace():
    f = F[G == GROUP["body"]]
    i, j = f.reshape(-1), np.roll(f, -1, 1).reshape(-1)
    a = sparse.csr_matrix((np.ones(len(i)), (i, j)), (NV, NV))
    a = ((a + a.T) > 0).astype(float)
    return sparse.diags(1 / np.maximum(np.asarray(a.sum(1)).reshape(-1), 1)) @ a - sparse.identity(NV)


class Eyes:
    """底模东亚脸的睑裂只有十九毫米，真人三十上下。以内眦为定点往外、上下撑开，眼球一起放大，睑缘贴回新的球面；
    四周的皮肤用双调和变形（弯得最少的那张曲面）接过去，所以不起棱、不留沟。

    k = (睑裂宽, 内眦间距, 高放大几倍, 眼球放大几倍, 往前送多少)，长度都是底模单位。
    眼球放得比真的大（半径两厘米），往后坐：球面才够平，眼睛不鼓。眼睑离眼球多远照旧，所以不会穿、也不会露缝。"""

    def __init__(s, v, k):
        from scipy.sparse.linalg import splu
        s.k = k
        L = _laplace()
        c0, R0, cin, cout, hi = s._eye(v, "l")
        q = np.linalg.norm(v - c0, axis=1) / R0
        m = (cin + cout) / 2
        r = np.linalg.norm((v - [m[0], m[1], hi - 0.03]) * [1, 1.15, 0.6], axis=1)
        x = (v[:, 0] - cin[0]) / (cout[0] - cin[0])
        lid = SKIN & (q < 1.22) & (v[:, 2] > c0[2] - 0.5 * R0) & (x > -0.12) & (x < 1.08)
        lid[UPPER] = lid[LOWER] = True
        both = lambda a: a | a[MIRROR]                # 两只眼一起解，中线上才不打架；右眼用左眼那套点的镜像，两边一样
        s.half = {"l": np.flatnonzero(lid)}
        s.half["r"] = MIRROR[s.half["l"]]
        s.cons = np.concatenate([s.half["l"], s.half["r"]])
        fixed = both(lid)
        s.ids = np.flatnonzero(SKIN & both(r < 0.52) & ~fixed)
        M = L[SKIN & both(r < 0.60)]
        A = M[:, s.ids]
        s.lu, s.B = splu((A.T @ A).tocsc()), A.T @ M[:, s.cons]

    @staticmethod
    def _eye(v, n):
        e = group("helper-%s-eye" % n)
        lo, hi = v[e].min(0), v[e].max(0)
        R0 = (hi[1] - lo[1]) / 2
        cin, cout = [v[i if n == "l" else MIRROR[i]] for i in CANTHUS]
        return np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2] + R0]), R0, cin, cout, hi[2]

    def __call__(s, v):
        ew, ic, ky, kb, dz = s.k
        out, D, balls = v.copy(), [], []
        for n in "l", "r":
            c0, R0, cin, cout, hi = s._eye(v, n)
            kx = ew / abs(cout[0] - cin[0])
            dx = np.sign(cin[0]) * ic / 2 - cin[0]
            m = (cin + cout) / 2
            R1 = R0 * kb
            c1 = np.array([cin[0] + dx + (m[0] - cin[0]) * kx, m[1] + (c0[1] - m[1]) * ky, hi + dz - R1])
            p = v[s.half[n]]
            q = np.linalg.norm(p - c0, axis=1) / R0
            new = np.stack([p[:, 0] + (p[:, 0] - cin[0]) * (kx - 1) + dx, p[:, 1] + (p[:, 1] - m[1]) * (ky - 1), p[:, 2] + dz], 1)
            want = np.where(q > 1.0, R1 * 1.016 + (q - 1.0) * R0 * 0.85, q * R1)  # 皮的厚薄照旧，不跟着眼球放大
            new[:, 2] = c1[2] + np.sqrt(np.maximum(want ** 2 - ((new[:, :2] - c1[:2]) ** 2).sum(1), 0))
            D.append(new - p)
            balls.append((c1, R1))
            e = group("helper-%s-eye" % n)
            out[e] = c1 + (v[e] - c0) * kb
        D = np.concatenate(D)
        out[s.cons] = v[s.cons] + D
        y = v[s.ids] + s.lu.solve(-(s.B @ D))
        for c1, R1 in balls:                         # 眼球不许从颞侧的皮里戳出来
            w = y - c1
            g = np.linalg.norm(w, axis=1)
            y = np.where(((g < R1 * 1.05) & (w[:, 2] > 0))[:, None], c1 + w * (R1 * 1.05 / g)[:, None], y)
        out[s.ids] = y
        return out


def regions():
    """面片分到：头（带自己的贴图）、口腔、身上的皮肤、牙。"""
    from scipy.sparse.csgraph import connected_components
    b = np.where(G == GROUP["body"])[0]
    n = len(UV)
    q = FT[b]
    g = sparse.csr_matrix((np.ones(len(b) * 3), (q[:, :3].reshape(-1), q[:, 1:].reshape(-1))), (n, n))
    lab = connected_components(g, False)[1][q[:, 0]]
    c = UV[q].mean(1)
    face = lab[np.argmin(np.hypot(c[:, 0] - 0.88, c[:, 1] - 0.485))]
    mouth = lab[np.argmin(np.hypot(c[:, 0] - 0.84, c[:, 1] - 0.08))]
    t = np.isin(G, [GROUP["helper-upper-teeth"], GROUP["helper-lower-teeth"]])
    v = _B["v"].astype(float)
    skin = b[(lab != face) & (lab != mouth)]
    for n in "l", "r":                               # 眼眶里头那只袋子看不见，还会从放大的眼球前面戳出来
        skin = skin[np.linalg.norm(v[F[skin]].mean(1) - v[group("helper-%s-eye" % n)].mean(0), axis=1) > 0.42]
    return dict(head=b[lab == face], mouth=b[lab == mouth], skin=skin, teeth=np.where(t)[0])


# ---- 头的贴图坐标：底模的那张把脸挤在中间一小块，这里把脸推开、后脑收小（每轴单调，不会重叠） ----
_CX, _CV, _KV, _KX = 0.895, 0.4855, 4.6, 8.0


def head_uv(uv):
    a, b = uv[:, 1] - _CV, _CX - uv[:, 0]
    g = lambda t, k: t / (1 + k * np.abs(t))
    top, low = g(0.258, _KX), g(-0.104, _KX)
    return np.stack([0.5 + 0.495 * g(a, _KV) / g(0.348, _KV), 0.995 - 0.99 * (g(b, _KX) - low) / (top - low)], 1)
