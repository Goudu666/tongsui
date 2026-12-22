"""一个人的网格攒在这里：距离场的块、贴在衣服上的片（领子、口袋、压线）、发束，最后并成身子、脸、头发三张。"""
import mapbox_earcut as earcut
import numpy as np
from scipy.spatial import Delaunay

import sdf
from sdf import V, unit


def within(poly, q):
    """点在不在多边形里。"""
    a, b = poly, np.roll(poly, -1, 0)
    x, y = q[:, :1], q[:, 1:]
    up = (a[:, 1] > y) != (b[:, 1] > y)
    dy = np.where(np.abs(b[:, 1] - a[:, 1]) < 1e-12, 1e-12, b[:, 1] - a[:, 1])
    return (np.sum(up & (x < (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / dy + a[:, 0]), 1) % 2) == 1


SLOTS = ["skin", "top", "inner", "bottom", "shoes", "sole", "accent", "ink", "paper", "metal", "trim", "leather", "stripe", "socks", "extra", "extra2"]


class Fig:
    def __init__(s, body, lod=1.0):
        """lod：面数打几折，街坊用。"""
        s.b, s.lod = body, lod
        s.parts = []
        s.occ = []

    def add(s, f, lo, hi, slot, kind, tris=1500, res=0.005, line=1.0, pat=None, solid=True, soft=0.014, cav=None):
        v, t, n = sdf.mesh(f, lo, hi, res, int(tris * s.lod), soft=soft)
        s.parts.append(dict(v=v, t=t, n=n, slot=slot, kind=kind, line=line, pat=np.zeros(len(v)) if pat is None else pat(v), cav=None if cav is None else cav(v)))
        if solid:
            s.occ.append((f, np.asarray(lo) - 0.03, np.asarray(hi) + 0.03, kind))
        return s.parts[-1]

    def raw(s, v, t, n, slot, kind, line=1.0, pat=None, cav=None):
        s.parts.append(dict(v=np.asarray(v, np.float32), t=np.asarray(t, np.int32), n=unit(n), slot=slot, kind=kind, line=line,
                            pat=np.zeros(len(v)) if pat is None else pat, cav=cav))

    # ---- 贴片 ----
    def cast(s, surf, uv, frame, far=0.5):
        """平面上的点沿着 frame 的方向打到衣服面上。"""
        O, U, W, D = [np.asarray(q, np.float32) for q in frame]
        p = O + uv[:, :1] * U + uv[:, 1:] * W - D * far
        t = np.zeros(len(p), np.float32)
        for _ in range(60):
            d = surf(p + D * t[:, None])
            t += np.clip(d, -0.03, 0.05) * 0.75
        hit = np.abs(surf(p + D * t[:, None])) < 0.004
        return (p + D * t[:, None]).astype(np.float32), hit

    def panel(s, surf, poly, slot, kind, off=0.003, thick=0.004, frame=None, step=0.014, line=1.0, puff=0.0, edge=None):
        """poly：平面多边形（米）。默认从正面往身上投。edge 给颜色格就再压一道边线。"""
        frame = frame or (V(0, 0, 0), V(1, 0, 0), V(0, 1, 0), V(0, 0, -1))
        poly = np.asarray(poly, np.float32)
        rim = []
        for a, b in zip(poly, np.roll(poly, -1, 0)):
            k = max(1, int(np.linalg.norm(b - a) / step))
            rim += [a + (b - a) * i / k for i in range(k)]
        rim = np.array(rim, np.float32)
        lo, hi = rim.min(0), rim.max(0)
        g = np.stack(np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step)), -1).reshape(-1, 2)
        g = g[within(rim, g)] if len(g) else g
        if len(g):
            dist = np.min(np.linalg.norm(g[:, None] - rim[None], axis=2), 1)
            g = g[dist > step * 0.55]
        uv = np.vstack([rim, g]).astype(np.float32)
        if len(uv) < 3:
            return
        tri = Delaunay(uv).simplices
        c = uv[tri].mean(1)
        tri = tri[within(rim, c)]
        if not len(tri):
            tri = earcut.triangulate_float32(rim, np.array([len(rim)], np.uint32)).reshape(-1, 3)
        p, hit = s.cast(surf, uv, frame)
        tri = tri[hit[tri].all(1)]          # 没打到衣服上的点（投出边去了）整块不要
        n, _ = sdf.grad(surf, p, 0.004)
        D = np.asarray(frame[3], np.float32)
        lift = np.full(len(p), off + thick, np.float32)
        if puff:
            m = len(rim)
            dd = np.min(np.linalg.norm(uv[:, None] - rim[None], axis=2), 1)
            lift += puff * np.clip(dd / 0.02, 0, 1)
        top = p + n * lift[:, None]
        m = len(rim)
        bot = p[:m] - n[:m] * 0.002
        fn = np.cross(top[tri[:, 1]] - top[tri[:, 0]], top[tri[:, 2]] - top[tri[:, 0]])
        flip = np.sum(fn * D, 1) > 0
        tri[flip] = tri[flip][:, ::-1]
        ctr = rim.mean(0)
        i = np.arange(m)
        j = (i + 1) % m
        out = np.stack([rim[:, 1] - np.roll(rim, 1, 0)[:, 1] + np.roll(rim, -1, 0)[:, 1] - rim[:, 1], -(np.roll(rim, -1, 0)[:, 0] - np.roll(rim, 1, 0)[:, 0])], 1)
        area = np.sum(rim[:, 0] * np.roll(rim[:, 1], -1) - np.roll(rim[:, 0], -1) * rim[:, 1])
        out = out * np.sign(area)
        on = out[:, :1] * np.asarray(frame[1]) + out[:, 1:] * np.asarray(frame[2])
        side_v = np.vstack([top[:m], bot])
        side_n = np.vstack([unit(on), unit(on)])
        q = np.vstack([np.stack([i, j, j + m], 1), np.stack([i, j + m, i + m], 1)])
        fn = np.cross(side_v[q[:, 1]] - side_v[q[:, 0]], side_v[q[:, 2]] - side_v[q[:, 0]])
        fl = np.sum(fn * side_n[q[:, 0]], 1) < 0
        q[fl] = q[fl][:, ::-1]
        q = q[np.tile(hit[:m], 2)[q].all(1)]
        s.raw(np.vstack([top, side_v]), np.vstack([tri, q + len(top)]), np.vstack([n, side_n]), slot, kind, line)
        if edge:
            s.seam(surf, np.vstack([rim, rim[:1]]), 0.0022, edge, kind, off + thick + 0.0012, frame)

    def seam(s, surf, pts, width, slot, kind, off=0.0015, frame=None, taper=False, step=0.012):
        """贴在衣服面上的一道线（压线、拉链、折痕）。pts 是平面折线。"""
        frame = frame or (V(0, 0, 0), V(1, 0, 0), V(0, 1, 0), V(0, 0, -1))
        pts = np.asarray(pts, np.float32)
        out = []
        for a, b in zip(pts[:-1], pts[1:]):
            k = max(1, int(np.linalg.norm(b - a) / step))
            out += [a + (b - a) * i / k for i in range(k)]
        out.append(pts[-1])
        c = np.array(out, np.float32)
        t = unit(np.gradient(c, axis=0))
        nrm = np.stack([-t[:, 1], t[:, 0]], 1)
        w = np.full(len(c), width, np.float32)
        if taper:
            w *= np.sin(np.linspace(0.12, np.pi - 0.05, len(c))) ** 0.7
        uv = np.vstack([c + nrm * w[:, None] / 2, c - nrm * w[:, None] / 2])
        p, hit = s.cast(surf, uv, frame)
        n, _ = sdf.grad(surf, p, 0.004)
        p = p + n * off
        m = len(c)
        i = np.arange(m - 1)
        q = np.vstack([np.stack([i, i + 1, i + m], 1), np.stack([i + 1, i + m + 1, i + m], 1)])
        fn = np.cross(p[q[:, 1]] - p[q[:, 0]], p[q[:, 2]] - p[q[:, 0]])
        fl = np.sum(fn * n[q[:, 0]], 1) < 0
        q[fl] = q[fl][:, ::-1]
        s.raw(p, q[hit[q].all(1)], n, slot, kind, 0.0)

    def sheet(s, pts, slot, kind, thick=0.005, line=1.0, up=None, pat=None):
        """一张有厚度的皮：pts 是 (行, 列, 3) 的格点。领子、围巾、衣摆用。"""
        pts = np.asarray(pts, np.float32)
        R, C = pts.shape[:2]
        n = unit(np.cross(np.gradient(pts, axis=1), np.gradient(pts, axis=0)))
        a = (pts + n * thick / 2).reshape(-1, 3)
        b = (pts - n * thick / 2).reshape(-1, 3)
        idx = np.arange(R * C).reshape(R, C)
        q = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        fn = np.cross(a[f[:, 1]] - a[f[:, 0]], a[f[:, 2]] - a[f[:, 0]])
        if np.sum(fn * n.reshape(-1, 3)[f[:, 0]]) < 0:
            f = f[:, ::-1]
        N = R * C
        loop = np.concatenate([idx[0, :], idx[1:, -1], idx[-1, -2::-1], idx[-2:0:-1, 0]])
        k = len(loop)
        i = np.arange(k)
        j = (i + 1) % k
        sv = np.vstack([a[loop], b[loop]])
        tang = np.roll(a[loop], -1, 0) - np.roll(a[loop], 1, 0)
        sn = unit(np.cross(tang, n.reshape(-1, 3)[loop]))
        cen = a.mean(0)
        if np.sum(sn * (a[loop] - cen)) < 0:
            sn = -sn
        e = np.vstack([np.stack([i, j, j + k], 1), np.stack([i, j + k, i + k], 1)])
        fn = np.cross(sv[e[:, 1]] - sv[e[:, 0]], sv[e[:, 2]] - sv[e[:, 0]])
        sn2 = np.vstack([sn, sn])
        fl = np.sum(fn * sn2[e[:, 0]], 1) < 0
        e[fl] = e[fl][:, ::-1]
        s.raw(np.vstack([a, b, sv]), np.vstack([f, f[:, ::-1] + N, e + 2 * N]), np.vstack([n.reshape(-1, 3), -n.reshape(-1, 3), sn2]), slot, kind, line,
              None if pat is None else np.concatenate([pat.reshape(-1), pat.reshape(-1), pat.reshape(-1)[loop], pat.reshape(-1)[loop]]))

    def cavity(s, v, n, kind=""):
        """窝有多深：沿法线往外走几步，看离别的东西多近。"""
        acc = np.zeros(len(v), np.float32)
        for h, w in ((0.007, 0.35), (0.018, 0.4), (0.042, 0.25)):
            q = v + n * h
            d = np.full(len(v), h, np.float32)
            for f, lo, hi, k in s.occ:
                if k.startswith(("hand_", "fore_")) and k != kind:
                    continue            # 捏的时候手张在大衣旁边，摆好姿势就不在那儿了，不算夹住
                m = np.all((q > lo) & (q < hi), axis=1)
                if m.any():
                    d[m] = np.minimum(d[m], f(q[m]))
            acc += w * np.clip(1 - d / h, 0, 1)
        return np.clip(acc, 0, 1) * (0.7 if kind == "bottom" else 1.0)      # 裆里只早一点进暗面，不压墨

    def cloth(s, v, t, names, w):
        """布上的横纵坐标（米），给织纹用：身子绕着竖轴量，胳膊、腿绕着自己的骨头量。
        袖窿两边量法不一样，跨在缝上的三角要各用各的点，不然花纹会拉成丝。返回 (横, 纵, 新的三角, 每个点抄的是谁)。"""
        maps = [lambda q: (np.arctan2(q[:, 0], q[:, 2] + 0.02) * 0.14, q[:, 1], 0.14)]
        where = np.zeros(len(v), int)
        for n in "lr":
            for keys, axis, r in ((("sh_", "el_", "hand_"), s.b.arm_axis, 0.05), (("th_", "kn_", "an_"), s.b.leg_axis, 0.075)):
                got = [i for i, k in enumerate(names) if k in [q + n for q in keys]]
                if not got:
                    continue
                o, a = axis(n)
                where[w[:, got].sum(1) > 0.5] = len(maps)
                maps.append(lambda q, o=o, a=a, r=r: (np.arctan2((q - o) @ np.cross(a, V(0, 0, 1)), (q - o)[:, 2]) * r, 1.0 + (q - o) @ a, r))
        side = where[t].max(1)                      # 一个三角只归一块
        across, along = np.zeros(t.shape, np.float32), np.zeros(t.shape, np.float32)
        for k, m in enumerate(maps):
            f = side == k
            if f.any():
                x, y, r = m(v[t[f]].reshape(-1, 3))
                x, y = x.reshape(-1, 3), y.reshape(-1, 3)
                x = np.where(x - x[:, :1] > np.pi * r, x - 2 * np.pi * r, np.where(x - x[:, :1] < -np.pi * r, x + 2 * np.pi * r, x))      # 绕到背后接头的地方
                across[f], along[f] = x, y
        key = np.stack([t.reshape(-1), np.round(across.reshape(-1) * 5000).astype(int), np.round(along.reshape(-1) * 5000).astype(int)], 1)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        return across.reshape(-1)[first], along.reshape(-1)[first], inv.reshape(-1, 3), t.reshape(-1)[first]

    @staticmethod
    def painted(p):
        """是不是画上去的（褶、缝线），不是一件东西。"""
        return p.get("cav") is not None and np.min(p["cav"]) > 0.99

    def settle(s, p, order):
        """画上去的褶和缝线落到真正的布面上：衣服的网格减过面，和算出来的光滑面差几毫米，不挪就会一段一段埋进去。
        权重也抄底下那块布的，摆姿势的时候一起动，不会一个动一个不动。返回 (新位置, 按 order 排的权重)。"""
        if not hasattr(s, "ground"):
            from scipy.spatial import cKDTree
            s.ground = {}
            for k in {q["kind"] for q in s.parts}:
                V_, T_, W_, base = [], [], [], 0
                for q in s.parts:
                    if q["kind"] != k or s.painted(q):
                        continue
                    names, w = s.b.weights(q["v"], k)
                    full = np.zeros((len(q["v"]), len(order)), np.float32)
                    full[:, [order.index(n) for n in names]] = w
                    V_.append(q["v"])
                    T_.append(q["t"] + base)
                    W_.append(full)
                    base += len(q["v"])
                if V_:
                    v, t, w = np.vstack(V_), np.vstack(T_), np.vstack(W_)
                    n = unit(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]))
                    s.ground[k] = v, t, w, n, cKDTree(v[t].mean(1))
        if p["kind"] not in s.ground:
            return p["v"], None
        v, t, w, n, tree = s.ground[p["kind"]]
        P = p["v"]
        idx = tree.query(P, min(16, len(t)))[1]
        a, b, c = (v[t[idx, i]] for i in range(3))
        # 投到三角上，重心坐标夹在里头
        e0, e1, d = b - a, c - a, P[:, None] - a
        d00, d01, d11 = (e0 * e0).sum(-1), (e0 * e1).sum(-1), (e1 * e1).sum(-1)
        d20, d21 = (d * e0).sum(-1), (d * e1).sum(-1)
        den = np.maximum(d00 * d11 - d01 * d01, 1e-14)
        bc = np.stack([np.zeros_like(den), (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den], -1)
        bc[..., 0] = 1 - bc[..., 1] - bc[..., 2]
        bc = np.clip(bc, 0, None)
        bc /= bc.sum(-1, keepdims=True)
        q = bc[..., :1] * a + bc[..., 1:2] * b + bc[..., 2:] * c
        far = np.linalg.norm(P[:, None] - q, axis=-1) + 0.05 * ((n[idx] * p["n"][:, None]).sum(-1) < 0.2)
        best = far.argmin(1)
        r = np.arange(len(P))
        near = far[r, best] < 0.02
        tri, bc, q = idx[r, best], bc[r, best], q[r, best]
        sd = ((P - q) * n[tri]).sum(-1)
        up = np.where(near, np.maximum(0.0022 - sd, 0), 0)
        ww = (w[t[tri]] * bc[..., None]).sum(1)
        if not near.all():
            names, own = s.b.weights(P, p["kind"])
            full = np.zeros_like(ww)
            full[:, [order.index(k) for k in names]] = own
            ww = np.where(near[:, None], ww, full)
        return (P + n[tri] * up[:, None]).astype(np.float32), ww

    def merged(s, order):
        """并成一张：每块自己的颜色格、窝、描边、花样、骨头权重。"""
        V_, N_, T_, UV, UV2, J_, W_ = [], [], [], [], [], [], []
        base = 0
        for p in s.parts:
            v, n = p["v"], p["n"]
            cav = s.cavity(v, n, p["kind"]) if p.get("cav") is None else p["cav"]
            names, w = s.b.weights(v, p["kind"])
            if s.painted(p):
                v, ww = s.settle(p, order)
                if ww is not None:
                    names, w = list(order), ww
            across, along, tri, src = s.cloth(v, p["t"], names, w)
            v, n, cav, w = v[src], n[src], cav[src], w[src]
            slot = (SLOTS.index(p["slot"]) + 0.08 + 0.84 * np.clip(along / 2.0, 0, 1)) / 16      # 整数是颜色格，零头是布上的纵坐标
            pat = p["pat"][src] if np.any(p["pat"]) else across
            top = np.argsort(-w, 1)[:, :4]
            ww = np.take_along_axis(w, top, 1)
            jj = np.array([order.index(k) for k in names])[top]
            if ww.shape[1] < 4:
                pad = 4 - ww.shape[1]
                ww = np.hstack([ww, np.zeros((len(v), pad))])
                jj = np.hstack([jj, np.zeros((len(v), pad), int)])
            ww = ww / np.maximum(ww.sum(1, keepdims=True), 1e-6)
            V_.append(v)
            N_.append(n)
            T_.append(tri + base)
            UV.append(np.stack([slot, cav], 1))
            UV2.append(np.stack([np.full(len(v), p["line"]), pat], 1))
            J_.append(jj)
            W_.append(ww)
            base += len(v)
        return dict(v=np.vstack(V_), n=np.vstack(N_), t=np.vstack(T_), uv=np.vstack(UV), uv2=np.vstack(UV2), j=np.vstack(J_), w=np.vstack(W_))
