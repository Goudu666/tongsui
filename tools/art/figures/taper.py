"""裤腿往裤脚收（锥形裤 tapered leg）：python3 tools/art/figures/taper.py 做好的_wear.glb... 膝盖几成 裤脚几成 [后跟让几米]

落布是照腿往外撑的，小腿肚多粗裤子就多粗，正面看是两根柱子。这里不重新落布，只把裤子那一件横着往腿的中线收：
短裤、裙子不动。大腿根不动，膝盖收到 mid，裤脚收到 low；碰着鞋的地方停下，脚跟不会顶出来。dress.py 做新衣服的时候顺手就收（looks.py 的 taper）。
"""
import json
import struct
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

from bake import SLOTS

FEET = [SLOTS.index(k) for k in ("shoes", "sole", "socks")]


def leg_of(m):
    """哪些点是裤子：连成一片、大半是裤子料的（裤线、贴的条颜色不同，但和裤子连着）。"""
    slot = np.floor(m["col"][:, 0] * 16).astype(int)
    _, w = np.unique(np.round(m["v"] * 2e4).astype(np.int64), axis=0, return_inverse=True)
    w = w.ravel()
    t = w[m["t"]]
    n = w.max() + 1
    e = np.vstack([t[:, :2], t[:, 1:]])
    c = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1][w]
    size = np.bincount(c)
    share = np.bincount(c, slot == SLOTS.index("bottom")) / np.maximum(size, 1)
    return (share[c] > .4) & (size[c] > 200), np.isin(slot, FEET)


def patches(m, pants, low, top):
    """缝在裤子上的补丁：不和裤子连着的小片，整片都在 low 和 top 之间（再低就是鞋带、鞋眼了）、都贴着裤子。返回这些点，和每个点跟着哪个裤子上的点走。"""
    _, w = np.unique(np.round(m["v"] * 2e4).astype(np.int64), axis=0, return_inverse=True)
    w = w.ravel()
    t = w[m["t"]]
    n = w.max() + 1
    e = np.vstack([t[:, :2], t[:, 1:]])
    c = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1][w]
    far, near = cKDTree(m["v"][pants]).query(m["v"])
    slot = np.floor(m["col"][:, 0] * 16).astype(int)
    out = np.ones(c.max() + 1, bool)
    out[c[pants | (far > .02) | (m["v"][:, 1] > top) | (m["v"][:, 1] < low) | np.isin(slot, FEET)]] = False
    q = np.flatnonzero(out[c])
    return q, np.flatnonzero(pants)[near[q]]


def taper(m, J, mid=.90, low=.78, heel=.0):
    """m 是衣服的网格（v、t、col），J 是关节位置。heel 是裤脚后头多让开鞋跟几米（弯着膝盖站，鞋跟会往裤脚里顶）。返回收过的点。"""
    v = m["v"].astype(float).copy()
    pants, feet = leg_of(m)
    if (pants & (np.abs(v[:, 0]) < .004) & (v[:, 1] < J["kn_l"][1] * .5 + J["th_l"][1] * .5)).any():
        return v.astype(np.float32)                         # 膝盖上头中间还有布：是裙子，不收
    for n, sg in ("l", 1), ("r", -1):
        th, kn, an = J["th_" + n], J["kn_" + n], J["an_" + n]
        q = np.flatnonzero(pants & (v[:, 0] * sg > .004) & (v[:, 1] < th[1]))
        if not len(q):
            continue
        y = v[q, 1]
        hem = y.min()
        if hem > kn[1] * .5:
            continue                                        # 短裤，裤口本来就该敞着
        k = np.interp(y, [hem, hem + (kn[1] - hem) * .45, kn[1], th[1] - .02], [low, (low + mid) / 2 - .01, mid, 1.0])
        ax = np.stack([np.interp(y, [an[1], kn[1], th[1]], [an[i], kn[i], th[i]]) for i in (0, 2)], 1)
        # 轴用裤腿自己每一圈的中心，前后不偏（小腿往后鼓，照骨头收会把裤脚拽到前头）
        bins = np.linspace(hem, th[1], 40)
        b = np.clip(np.digitize(y, bins) - 1, 0, 38)
        for i, c in (0, 0), (1, 2):
            lo, hi = [np.array([f(v[q[b == j], c]) if (b == j).any() else np.nan for j in range(39)]) for f in (np.min, np.max)]
            mc = (lo + hi) / 2
            ok = ~np.isnan(mc)
            ax[:, i] = np.interp(y, (bins[:-1] + bins[1:])[ok] / 2, np.convolve(np.pad(mc[ok], 2, mode="edge"), np.ones(5) / 5, "valid"))
        d = v[q][:, [0, 2]] - ax
        r = np.linalg.norm(d, axis=1)
        want = r * k
        s = v[feet & (v[:, 0] * sg > 0)]
        s = s[s[:, 1] < hem + .16]
        if len(s):  # 鞋面、鞋帮在哪儿：同一个高度、同一个方向上最靠外的那点，再留四毫米
            a = np.arctan2(d[:, 0], d[:, 1])
            sax = np.stack([np.interp(s[:, 1], np.sort(y), ax[np.argsort(y), i]) for i in (0, 1)], 1)
            sd = s[:, [0, 2]] - sax
            sr, sa = np.linalg.norm(sd, axis=1), np.arctan2(sd[:, 0], sd[:, 1])
            tree = cKDTree(np.stack([np.sin(sa) * .05, np.cos(sa) * .05, s[:, 1]], 1))
            near = tree.query_ball_point(np.stack([np.sin(a) * .05, np.cos(a) * .05, y], 1), .012)
            need = np.array([sr[i].max() + .004 if len(i) else 0 for i in near])
            need += (need > 0) * heel * np.clip(-1.4 * np.cos(a), 0, 1)
            want = np.minimum(np.maximum(want, need), np.maximum(r, want) + .008 + heel)  # 本来就透出鞋跟的，最多往外让八毫米
        v[q[:, None], [0, 2]] = ax + d * (want / np.maximum(r, 1e-6))[:, None]
    q, at = patches(m, pants, J["kn_l"][1] * .4, J["th_l"][1] - .04)
    v[q] += v[at] - m["v"][at]
    return v.astype(np.float32)


def collar(m, J, y0, front, back):
    """高领往下压：y0 以上、贴着脖子的那圈，前头压到原来的 front 成，后头压到 back 成。头放大以后下巴会从高领里戳出来。"""
    v = m["v"].astype(float).copy()
    nk = J["neck"]
    r = np.hypot(v[:, 0] - nk[0], v[:, 2] - nk[2])
    top = np.isin(np.floor(m["col"][:, 0] * 16).astype(int), [SLOTS.index(k) for k in ("inner", "accent")])
    q = top & (v[:, 1] > y0) & (r < .12)
    f = np.clip((v[:, 2] - nk[2]) / .05, 0, 1)
    v[q, 1] = y0 + (v[q, 1] - y0) * (back + (front - back) * f[q])
    return v.astype(np.float32)


def repin(m, J, c, R, new):
    """换了发型，簪子挪到新地方：做好的衣服不重做，只把那根红簪子转过去。c、R 是头心和半径，new 是新的两头（头半径为一）。"""
    v = m["v"].astype(float).copy()
    q = np.flatnonzero((np.floor(m["col"][:, 0] * 16).astype(int) == SLOTS.index("stripe")) & (v[:, 1] > J["head"][1] - .06))    # 低的髻，珠子在头骨原点以下
    x = v[q]
    d = np.linalg.svd(x - x.mean(0), full_matrices=False)[2][0]
    d = d * np.sign(d[0])
    s = (x - x.mean(0)) @ d
    a, b = c + np.array(new) * R
    e = (b - a) / np.linalg.norm(b - a)
    k = np.cross(d, e)                                        # 转过去，粗细不变，长短按新的两头
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    side = (x - x.mean(0) - np.outer(s, d)) @ (np.eye(3) + K + K @ K / (1 + d @ e)).T
    v[q] = (a + b) / 2 + side + np.outer(s * np.linalg.norm(b - a) / np.ptp(s), e)
    return v.astype(np.float32)


def shift(m, J, c, R, by):
    """换了发型，蝴蝶结跟着扎头发的地方挪：高过眼睛、整个悬在头骨以上、不到二十厘米的小件，照 by（头半径为一）挪，右边的左右反过来。再跑 rehair.py --press 按到头发上。"""
    v = m["v"].astype(float).copy()
    w = np.unique(np.round(v * 2e4).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    t = w[m["t"]]
    e = np.vstack([t[:, :2], t[:, 1:]])
    k = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (w.max() + 1,) * 2), directed=False)[1][w]
    for i in np.unique(k[v[:, 1] > c[1] + .3 * R]):
        q = k == i
        if v[q, 1].min() > c[1] - R and np.ptp(v[q], 0).max() < .20:
            v[q] += np.array(by) * [np.sign(v[q, 0].mean()) if abs(v[q, 0].mean()) > .02 else 0, 1, 1] * R
    return v.astype(np.float32)


def hat(m, J, c, big):
    """换了发型，头发从帽子里钻出来：帽子照头心 c 放大到 big 倍。整片都在头骨原点以上的那几片才算帽子。"""
    v = m["v"].astype(float).copy()
    _, w = np.unique(np.round(v * 2e4).astype(np.int64), axis=0, return_inverse=True)
    w = w.ravel()
    t = w[m["t"]]
    n = w.max() + 1
    e = np.vstack([t[:, :2], t[:, 1:]])
    k = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1][w]
    low = np.full(k.max() + 1, 9.0)
    np.minimum.at(low, k, v[:, 1])
    q = low[k] > J["head"][1]
    v[q] = c + (v[q] - c) * big
    return v.astype(np.float32)


def crown(m, J):
    """前进帽的侧面以前是几段直线连的，有一道硬棱：抹顺了。整片在头骨以上、高过八厘米的那一件才算帽身，帽口、帽檐不动。法线跟着重算。"""
    v, t = m["v"].astype(float), m["t"]
    head = J["head"][1]
    w = np.unique(np.round(v * 2e4).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    f, n = w[t], w.max() + 1
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    k = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1]
    p = np.zeros((n, 3))
    p[w] = v
    did = np.zeros(n, bool)
    for i in np.unique(k[p[:, 1] > head + .05]):
        q = k == i
        if p[q, 1].min() < head or np.ptp(p[q, 1]) < .08 or np.ptp(p[q, 0]) < .14:
            continue
        g, c = np.unique(np.sort(e[q[e[:, 0]]], 1), axis=0, return_counts=True)
        rim = np.zeros(n, bool)
        rim[g[c == 1]] = True
        A = coo_matrix((np.ones(2 * len(g)), (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 0]])), (n, n)).tocsr()
        deg = np.maximum(np.asarray(A.sum(1)).ravel(), 1)[:, None]
        go = q & ~rim
        for lam in (.5, -.53) * 9:                          # 一收一放（Taubin），抹掉棱、不缩小
            p[go] += lam * ((A @ p) / deg - p)[go]
        did |= go
    x = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    fn = np.zeros((n, 3))
    for i in range(3):
        np.add.at(fn, f[:, i], x)
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    on = did[w]
    out, nn = v.copy(), m["n"].copy()
    out[on] = p[w[on]]
    if on.any():
        nn[on] = fn[w[on]] * np.sign((fn[w[on]] * nn[on]).sum(1).mean())
    m["n"][:] = nn
    return out.astype(np.float32)


def patch(path, how, *k):
    """改做好的 glb：只动位置和法线（how 改了 m["n"] 才动）两段，别的字节原样。"""
    d = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    at = 28 + n
    kind = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}

    def acc(i):
        a = j["accessors"][i]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        o = at + j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(d, kind[a["componentType"]], a["count"] * c, o).reshape(-1, c), o
    p = next(m for m in j["meshes"] if m["name"] == "cloth")["primitives"][0]
    s = j["skins"][0]
    J = {j["nodes"][i]["name"]: np.linalg.inv(b.reshape(4, 4).T)[:3, 3] for i, b in zip(s["joints"], acc(s["inverseBindMatrices"])[0])}
    v, o = acc(p["attributes"]["POSITION"])
    col = acc(p["attributes"]["COLOR_0"])[0]
    nn, no = acc(p["attributes"]["NORMAL"])
    m = dict(v=v.copy(), n=nn.copy(), t=acc(p["indices"])[0].reshape(-1, 3).astype(int), col=col / 255 if col.dtype == np.uint8 else col)
    w = how(m, J, *k)
    del v, nn
    a = j["accessors"][p["attributes"]["POSITION"]]
    a["min"], a["max"] = [float(x) for x in w.min(0)], [float(x) for x in w.max(0)]
    head = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
    head += b" " * (-len(head) % 4)
    d[o:o + w.nbytes] = w.astype("<f4").tobytes()
    d[no:no + m["n"].nbytes] = m["n"].astype("<f4").tobytes()
    body = bytes(d[at - 8:])
    open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 20 + len(head) + len(body)) + struct.pack("<I", len(head)) + b"JSON" + head + body)
    print("%s 动了 %d 个点，最多 %.1f 厘米" % (path.split("/")[-1], (np.abs(w - m["v"]).max(1) > 1e-4).sum(), np.abs(w - m["v"]).max() * 100))


if __name__ == "__main__":
    if sys.argv[1] == "--collar":                           # taper.py --collar 从多高起（米） 前头几成 后头几成 文件...
        for f in sys.argv[5:]:
            patch(f, collar, *map(float, sys.argv[2:5]))
    elif sys.argv[1] == "--repin":                          # taper.py --repin side|top 头心x 头心y 头心z 头半径 文件...（头心、半径是 dress.py 打出来的那行）
        from wardrobe import STICK
        x = list(map(float, sys.argv[3:7]))
        for f in sys.argv[7:]:
            patch(f, repin, np.array(x[:3]), x[3], STICK[sys.argv[2]])
    elif sys.argv[1] == "--hat":                            # taper.py --hat 几倍 头心x 头心y 头心z 文件...（头心同上）
        for f in sys.argv[6:]:
            patch(f, hat, np.array(list(map(float, sys.argv[3:6]))), float(sys.argv[2]))
    elif sys.argv[1] == "--shift":                          # taper.py --shift 头心x 头心y 头心z 头半径 挪x 挪y 挪z 文件...（头半径为一；换过发型只挪一次）
        x = list(map(float, sys.argv[2:9]))
        for f in sys.argv[9:]:
            patch(f, shift, np.array(x[:3]), x[3], x[4:])
    elif sys.argv[1] == "--crown":                          # taper.py --crown 文件...（老的前进帽，跑一次就够；新做的帽子已经是顺的）
        for f in sys.argv[2:]:
            patch(f, crown)
    else:
        files = [x for x in sys.argv[1:] if x.endswith(".glb")]
        for f in files:
            patch(f, taper, *map(float, sys.argv[1 + len(files):]))
