"""把落好的细布烘到粗网格上：法线、AO、凹槽，一个人的衣服一张 2048。

通道：R G 切线空间的法线（0.5 是平），B 环境光遮蔽（AO），A 凹凸（cavity，0.5 是平，暗是沟、亮是棱）。
顶点：uv 贴图坐标；uv2 布面上的米数（着色器拿来铺料子的纹路）；col = (料子格 / 16, 有没有明线, 离吊着它的那条边多远（米，下摆和裤脚拿来晃）, 描边粗细)；tan 横着的布纹。
"""
import bpy  # noqa: F401
import numpy as np
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from scipy.sparse import coo_matrix, identity
from scipy.sparse.linalg import factorized

import drape as D
from drape import unit

SLOTS = ["skin", "top", "inner", "bottom", "shoes", "sole", "accent", "ink", "paper", "metal", "trim", "leather", "stripe", "socks", "extra", "extra2"]


def pack(sizes, side, pad=6):
    """一排排往里码，高的先码。放不下就整体缩小。返回 [(x, y, w, h)]。"""
    k = 6.0
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    while True:
        out, x, y, row = [None] * len(sizes), 0, 0, 0
        for i in order:
            w, h = [int(n * k) for n in sizes[i]]
            if x + w + pad * 2 > side:
                x, y, row = 0, y + row, 0
            out[i] = (x + pad, y + pad, w, h)
            x += w + pad * 2
            row = max(row, h + pad * 2)
        if y + row <= side and max(o[0] + o[2] for o in out) <= side:
            return out
        k *= .985


def pick(n, every):
    return np.unique(np.round(np.linspace(0, n - 1, max(2, int(round((n - 1) / every)) + 1))).astype(int))




def lift(A, y, x, order=1):
    return np.stack([map_coordinates(A[..., c], [y, x], order=order, mode="nearest") for c in range(A.shape[-1])], -1)


def dirs(n=20):
    i = np.arange(n) + .5
    z = np.sqrt(1 - i / n * .96)
    a = i * 2.39996
    return np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1)


def occlude(pieces, body, far=.16, skip=2):
    """AO：每个点朝外打二十条光线，看几条跑得出去。"""
    # 胳膊会动，它投在身上的暗不能烘死：袖子只和袖子算，别的只和别的算
    arm = np.asarray(body["arm"], bool)
    T = np.asarray(body["t"])
    trees = {}
    for sleeve in (False, True):
        V, F, base = [np.asarray(body["v"], float)], [T[arm[T].any(1) == sleeve]], len(body["v"])
        for p in pieces:
            if p["name"].startswith("sleeve") != sleeve or p["name"].startswith("shoesock"):  # 袜子里那只脚和袜筒是插在一起的，算进去脚腕就黑一圈
                continue
            nv, nu = p["X"].shape[:2]
            q = D.quads(nv, nu, p["close"]) + base
            V.append(p["X"].reshape(-1, 3))
            F.append(np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))
            base += nv * nu
        trees[sleeve] = BVHTree.FromPolygons(np.vstack(V).tolist(), np.vstack(F).tolist())
    S = dirs()
    for p in pieces:
        tree = trees[p["name"].startswith("sleeve")]
        X, N = p["X"][::skip, ::skip], p["N"][::skip, ::skip]
        n = N.reshape(-1, 3)
        t = unit(np.cross(n, np.where(np.abs(n[:, 1:2]) > .9, [[1.0, 0, 0]], [[0, 1.0, 0]])))
        b = np.cross(n, t)
        o = (X.reshape(-1, 3) + n * .0025).tolist()
        d = S[None, :, 0, None] * t[:, None] + S[None, :, 1, None] * b[:, None] + S[None, :, 2, None] * n[:, None]
        hit = np.zeros(len(o))
        for i, dd in enumerate(d.tolist()):
            for q in dd:
                h = tree.ray_cast(o[i], q, far)
                if h[0] is not None:
                    hit[i] += 1 - .7 * h[3] / far
        a = (1 - hit / len(S)).reshape(X.shape[:2])
        md = ("nearest", "wrap" if p["close"] else "nearest")
        w = (a > .15).astype(float)  # 埋在别的布底下的点是全黑的，和露着的点一插值，衣摆底下就是一块锯齿状的黑：埋着的按旁边露着的算，暗一点就够
        near = gaussian_filter(a * w, 2.0, mode=md) / np.maximum(gaussian_filter(w, 2.0, mode=md), 1e-3)
        p["ao"] = gaussian_filter(np.where(w > 0, a, near * .72), .9, mode=md)
        if p["name"].startswith("sleeve"):
            p["ao"] = np.maximum(p["ao"], .45)            # 胳膊垂着时窝在里头的地方，抬起手来就露在外头，烘死的黑会成一块块黑斑
        p["skip"] = skip


def emboss(px, relief, Y, fb):
    """缝线、口袋、扣子：布料模拟落不出来的小高低，直接加到法线和凹凸上。
    relief(s, r, W, H) 给高度（米）：s 横着量了多少米、r 竖着量了多少米，W、H 是这一件的总长。"""
    h, w = px.shape[:2]
    across = np.linalg.norm(np.diff(Y, axis=1), axis=-1).sum(1)
    down = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Y.mean(1), axis=0), axis=-1))])
    long = np.linalg.norm(np.diff(Y, axis=0), axis=-1).sum(0).mean()
    down *= long / max(down[-1], 1e-6)
    v = np.linspace(0, len(across) - 1, h)
    W = np.interp(v, np.arange(len(across)), gaussian_filter(across, 3))[:, None]
    r = np.interp(v, np.arange(len(down)), down)[:, None]
    s = np.linspace(0, 1, w)[None] * W
    D.THREAD.clear()
    z = gaussian_filter(relief(s, np.broadcast_to(r, s.shape), W, long), .7)
    du = np.gradient(z, axis=1) / (W / w)
    dv = np.gradient(z, axis=0) / (long / h)
    # 竖着那个方向，贴图往下是 +v，和切线空间的第二根轴可能是反的
    way = np.sign((np.gradient(map_coordinates_grid(Y, h, w), axis=0) * fb).sum(-1).mean())
    n = px[..., :2] * 2 - 1
    nz = np.sqrt(np.clip(1 - (n ** 2).sum(-1), .05, 1))
    n = np.stack([n[..., 0] / nz - du, n[..., 1] / nz - dv * way], -1)
    n = np.clip(n, -1.6, 1.6)
    n = n / np.sqrt(1 + (n ** 2).sum(-1, keepdims=True))
    low = gaussian_filter(z, 5) - z
    out = px.copy()
    out[..., :2] = n * .5 + .5
    out[..., 2] = px[..., 2] * (1 - .55 * np.clip(low / .0012, 0, 1))
    out[..., 3] = np.clip(px[..., 3] - np.clip(low / .0025, -.35, .45), .05, .88)
    if D.THREAD:
        t = np.max(D.THREAD, 0)
        out[..., 3] = out[..., 3] * (1 - t) + t
    return out


def map_coordinates_grid(X, h, w):
    y, x = np.meshgrid(np.linspace(0, X.shape[0] - 1, h), np.linspace(0, X.shape[1] - 1, w), indexing="ij")
    return lift(X, y, x)


def thin(name):
    """描边粗细：扣子细一半，贴在布上的袋盖、鞋带不描，不然一圈黑墨把针脚全糊住。"""
    if name.startswith(("placket_", "shoelace", "zip_back", "belt_disc", "belt_ring", "belt_tail", "belt_eye", "belt_soft", "lapel")):
        return 0.0
    if name.startswith(("collar", "shirtcollar")):  # 领尖描粗了会戳出一根黑刺
        return .5
    return .4 if name.startswith(("zip_", "shoesole", "shoeline", "sleevebtn", "hairpin", "belt_wire", "belt_buckle", "belt_tongue", "shoerim", "shoestrap", "shoebtn")) else 1.0


def taper(name, rows):
    """描边在下摆、袖口、裤脚、袜口收笔：外扩的那层壳到了开口的边上会多戳出来一截，像一对小钩子。"""
    w = np.full(rows, thin(name))
    if name.startswith(("coat", "shirt", "knit", "skirt", "sleeve_", "leg")) and rows > 5:
        w[-3:] *= [.80, .50, .12]
        if name.startswith("legsock"):
            w[:2] *= [.12, .55]
    return w


def grain(X):
    """布纹（grain line）：真衣服的经线是竖着的，到肩上翻过去；网格的圈绕着领口走，照圈铺，斜纹会绕成唱片。
    每一点先说好竖纹朝哪、横纹朝哪，再解一张最贴合的米数。正中竖线是零，往两边数；身前身后在侧缝对折。"""
    nv, nu = X.shape[:2]
    n = np.cross(np.gradient(X, axis=1), np.gradient(X, axis=0))
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-12
    if (n * (X - X.mean(1, keepdims=True))).sum() < 0:
        n = -n
    n = gaussian_filter1d(gaussian_filter1d(n, 5, axis=0, mode="nearest"), 5, axis=1, mode="nearest")
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-12
    f = np.where(n[..., 2:] >= 0, 1.0, -1.0)
    g = np.array([0, -1.0, 0]) + f * np.array([0, 0, .25])
    g = g - n * (g * n).sum(-1, keepdims=True)
    g /= np.linalg.norm(g, axis=-1, keepdims=True) + 1e-12
    t = f * np.cross(n, g)
    ids = np.arange(nv * nu).reshape(nv, nu)
    i, j = np.concatenate([ids[:, :-1].ravel(), ids[:-1].ravel()]), np.concatenate([ids[:, 1:].ravel(), ids[1:].ravel()])
    P, e = X.reshape(-1, 3), np.arange(len(i))
    d = P[j] - P[i]
    w = 1 / (np.linalg.norm(d, axis=1) + 1e-4)
    A = coo_matrix((np.concatenate([-w, w]), (np.concatenate([e, e]), np.concatenate([i, j]))), (len(e), nv * nu)).tocsr()
    out = []
    solve = factorized((A.T @ A + identity(nv * nu) * 1e-3).tocsc())
    for q in (t, g):
        q = q.reshape(-1, 3)
        out.append(solve(A.T @ (w * (d * (q[i] + q[j]) / 2).sum(1))))
    return np.stack(out, -1).reshape(nv, nu, 2)


def bake(pieces, body, path, side=2048):
    """返回粗网格（一整块）并写出贴图。"""
    for p in pieces:
        X, c = p["X"], p["close"]
        N = D.normals(X, c)
        C = X.mean(1, keepdims=True)
        if p.get("flip") is None:
            if ((X - C) * N).sum() < 0:
                N = -N
        elif p["flip"] != "keep":  # keep：裁的时候朝向已经对了（鞋带在胸口底下，照胸口量是反的）
            out = X - np.asarray(body["J"]["chest"])
            if (out * N).sum() < 0:
                N = -N
        p["N"] = N
    occlude(pieces, body)
    rect = pack([(p["X"].shape[1], p["X"].shape[0]) for p in pieces], side)
    im = np.zeros((side, side, 4), np.float32)
    im[...] = [.5, .5, 1, .5]
    m = {k: [] for k in ("v", "n", "tan", "uv", "uv2", "col", "t", "part")}
    base = 0
    for k, (p, (x0, y0, w, h)) in enumerate(zip(pieces, rect)):
        X, N, A = p["X"], p["N"], p["ao"]
        nv = X.shape[0]
        sm = gaussian_filter(X, (4, 4, 0), mode=("nearest", "wrap" if p["close"] else "nearest", "nearest"))
        cav = ((X - sm) * N).sum(-1) / .0035
        if p["close"]:  # 绕一圈的，贴图上接头那一列要有两份
            X, N, cav = [np.concatenate([q, q[:, :1]], 1) for q in (X, N, cav)]
            A = np.concatenate([A, A[:, :1]], 1)
        nu = X.shape[1]
        r, c = pick(nv, p["every"][0]), pick(nu, p["every"][1])
        zones = [(q[0], *(np.round(np.array(q[1:3]) * (nv - 1))), *(np.round(np.array(q[3:5]) * (nu - 1)))) for q in p.get("zones", [])]
        if zones:  # 染成别的颜色的几块：边界正好落在格子线上，一点锯齿都没有
            r = np.unique(np.concatenate([r] + [q[1:3] for q in zones]).astype(int))
            c = np.unique(np.concatenate([c] + [q[3:5] for q in zones]).astype(int))
        lo = X[np.ix_(r, c)]
        du = np.gradient(lo, axis=1)
        if p["close"]:
            du[:, 0] = du[:, -1] = lo[:, 1] - lo[:, -2]
        ln = unit(np.cross(np.gradient(lo, axis=0), du))
        ln = ln * np.sign((ln * N[np.ix_(r, c)]).sum(-1, keepdims=True).mean())
        T = unit(du - ln * (du * ln).sum(-1, keepdims=True))
        # 贴图：每个像素上粗面的法线、切线，和细面的真法线
        y, x = np.meshgrid(np.linspace(0, nv - 1, h), np.linspace(0, nu - 1, w), indexing="ij")
        gy, gx = np.interp(y, r, np.arange(len(r))), np.interp(x, c, np.arange(len(c)))
        fn, ft = unit(lift(ln, gy, gx)), lift(T, gy, gx)
        ft = unit(ft - fn * (ft * fn).sum(-1, keepdims=True))
        fb = np.cross(fn, ft)
        hi = unit(lift(N, y, x))
        ts = np.stack([(hi * ft).sum(-1), (hi * fb).sum(-1), np.maximum((hi * fn).sum(-1), .05)], -1)
        ts = unit(ts)
        ao = map_coordinates(A, [y / p["skip"], x / p["skip"]], order=1, mode="nearest")
        cv = np.clip(.5 + .5 * map_coordinates(cav, [y, x], order=1, mode="nearest"), .05, 1)
        px = np.concatenate([ts[..., :2] * .5 + .5, ao[..., None], cv[..., None]], -1)
        if "relief" in p:
            px = emboss(px, p["relief"], X, fb)
        pad = 5
        im[y0 - pad:y0 + h + pad, x0 - pad:x0 + w + pad] = np.pad(px, ((pad, pad), (pad, pad), (0, 0)), mode="edge")
        # 粗网格
        R, Q = len(r), len(c)
        vm = np.cumsum(np.concatenate([[0], np.linalg.norm(np.diff(X.mean(1), axis=0), axis=1) if not p.get("flat") else np.zeros(nv - 1)]))
        um = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(X[nv // 3], axis=0), axis=1))])
        m["v"].append(lo.reshape(-1, 3))
        m["n"].append(ln.reshape(-1, 3))
        m["tan"].append(T.reshape(-1, 3))
        gu, gv = np.meshgrid(c / (nu - 1), r / (nv - 1))
        m["uv"].append(np.stack([(x0 + .5 + gu * (w - 1)) / side, (y0 + .5 + gv * (h - 1)) / side], -1).reshape(-1, 2))
        if p.get("true"):  # 布纹竖着走，不跟着网格的圈绕领口
            m["uv2"].append(grain(X)[np.ix_(r, c)].reshape(-1, 2))
        else:
            m["uv2"].append(np.stack(np.meshgrid(um[c], vm[r]), -1).reshape(-1, 2))
        # 晃多少是按颜色格分裤子和外套的（hem.gdshaderinc）：裤腿上染了条纹，条纹会照外套那份晃，从裤腿上裂开，所以有条纹的裤腿不晃
        swing = "hang" in p and not (zones and p["name"].startswith("leg"))
        hang = p["hang"](lo.reshape(-1, 3)) if swing else np.zeros(R * Q)
        m["col"].append(np.stack([np.full(R * Q, (SLOTS.index(p["slot"]) + .5) / 16), np.full(R * Q, float("relief" in p)), np.clip(hang, 0, 1), np.repeat(taper(p["name"], R), Q)], 1))
        m["part"].append(np.full(R * Q, k))
        q = D.quads(R, Q, False)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        v = lo.reshape(-1, 3)
        fn_ = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        if (fn_ * ln.reshape(-1, 3)[f[:, 0]]).sum() < 0:
            f = f[:, ::-1]
        if "drop" in p:  # 被外头那件盖严了的不留：省面，也不会从里头戳出来
            f = f[~p["drop"][np.ix_(r, c if not p["close"] else c % p["X"].shape[1])].reshape(-1)[f].all(1)]
        if zones:  # 颜色写在顶点上：每种颜色各留一份顶点，面去认自己那份（没用上的最后一起去掉）
            slot = np.zeros(len(f), int)
            at = (r[f // Q].mean(1), c[f % Q].mean(1))
            for i, (_, a0, a1, b0, b1) in enumerate(zones):
                slot[(at[0] > a0) & (at[0] < a1) & (at[1] > b0) & (at[1] < b1)] = i + 1
            f = f + slot[:, None] * R * Q
            for q in ("v", "n", "tan", "uv", "uv2", "col", "part"):
                m[q].append(np.concatenate([m[q].pop()] * (len(zones) + 1)))
            for i, z in enumerate(zones):
                m["col"][-1][(i + 1) * R * Q:(i + 2) * R * Q, 0] = (SLOTS.index(z[0]) + .5) / 16
        m["t"].append(f + base)
        base += R * Q * (len(zones) + 1)
    Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(path)
    m = {k: (np.vstack(q) if q[0].ndim > 1 else np.concatenate(q)) for k, q in m.items()}
    use = np.unique(m["t"])  # 去掉面以后剩下的孤点一起去掉
    new = np.zeros(len(m["v"]), int)
    new[use] = np.arange(len(use))
    return {k: (new[q] if k == "t" else q[use]) for k, q in m.items()}
