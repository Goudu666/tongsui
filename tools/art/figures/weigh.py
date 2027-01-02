"""袖子上认错骨头的点改回来，衣服底下的皮往里收。点不多不少，贴图不碰。

python3 tools/art/figures/weigh.py 名字...      名字照 client/art3d/humans/<名字>_wear.glb 写；--all 是全部。--look 只数不改
改过的再跑只剩零星几个，再抹一遍也不坏事。衣服重新烘过要再跑一遍。

衣服的骨头是从最近的那块皮上抄的。人站着胳膊贴着身子，袖子里侧有些点离胸口比离胳膊还近，就跟了胸口：
站着看不出来，胳膊往后一背、往前一伸，这几个点留在原地，袖子扯出尖刺，翻出黑边和里头的皮。身子两侧反过来，有的点跟了胳膊。
规矩：袖子过了腋下就不许跟着身子，身子过了腋下不许跟着胳膊。拿掉的那一份照四周没认错的点补，再和周围抹匀。
"""
import argparse
import glob
import os

import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.spatial import cKDTree

from detail import HERE, Glb, charts, smooth

TORSO = ("hips", "spine", "chest", "neck", "head")
ARM = ("sh_", "sb_", "el_", "eb_", "tw_", "hand_")


def save(path, g):
    with open(path, "wb") as f:
        f.write(g.raw)


def spread(t, n):
    """相邻的点取平均：一张 n × n 的表"""
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    e = e[e[:, 0] != e[:, 1]]
    a = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    a.data[:] = 1
    return diags(1 / np.maximum(np.asarray(a.sum(1)).ravel(), 1)) @ a


def cover(P, N, Q, t, far):
    """从皮上往外看，多远碰上布；碰不上是无穷"""
    a, e, f = Q[t[:, 0]], Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]]
    gap = np.full(len(P), np.inf)
    out = np.cross(e, f)
    for i, (o, d) in enumerate(zip(P, N)):
        # 皮已经鼓到布外头一点点的也算盖着的：起头往里退六毫米
        h = np.cross(d, f)
        det = (e * h).sum(1)
        det[np.abs(det) < 1e-12] = np.inf
        s = o - d * .006 - a
        u = (s * h).sum(1) / det
        q = np.cross(s, e)
        v, x = (q @ d) / det, (f * q).sum(1) / det
        x = x[(u >= 0) & (v >= 0) & (u + v <= 1) & (x > 0) & (x < far) & (out @ d > 0)]     # 朝着自己来的是身上别处的布，不是盖着它的
        if len(x):
            gap[i] = x.min() - .006
    return gap


def sink(m, i, Q, t, gone, deep, most, look):
    """m 里的 i 这些点，盖在 Q、t 这层布底下的往里收到离布 deep 那么远，一回最多收 most。露在外头的和靠近布边的不动"""
    P = m["POSITION"][i]
    N = m["NORMAL"][i]
    N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    gap = cover(P, N, Q, t, gone * 3)
    under = np.isfinite(gap)
    if not under.any() or under.all():
        return 0
    edge = cKDTree(P[~under]).query(P)[0]
    pull = np.where(under, np.clip(deep * smooth(gone * .2, gone * 1.1, edge) - gap, 0, most), 0)
    pull[pull < .0015] = 0
    # 缝两边是同一个点，一起收，不裂
    _, weld = np.unique((P * 20000).round().astype(np.int64), axis=0, return_inverse=True)
    weld = weld.ravel()
    move = np.zeros((weld.max() + 1, 3))
    np.add.at(move, weld, -N * pull[:, None])
    move = (move / np.bincount(weld)[:, None])[weld]
    if not look:
        m["POSITION"][i] = P + move
    return int((pull > 0).sum())


def tuck(g, parts, tall, look):
    """衣服底下的那截皮、上衣盖着的那截裤子往里收：远处减了面，里外两层各减各的，贴太近里头那层就戳出来，
    衬衫上一块肉色，或者一块裤子的黑"""
    m = g.mesh("cloth")
    t, k = m["t"], 0
    if any(q["name"] == "bare" for q in g.doc["meshes"]):
        b = g.mesh("bare")
        k = sink(b, np.arange(len(b["POSITION"])), m["POSITION"], t, .02 * tall, .014 * tall, .012 * tall, look)
    legs, over = np.zeros(len(m["POSITION"]), bool), np.zeros(len(m["POSITION"]), bool)
    for q in parts:
        if q["kind"] == "leg":
            legs[q["i"]] = True
        elif q["kind"] in ("body", "skirt"):
            over[q["i"]] = True
    if legs.any() and over.any():
        k += sink(m, np.flatnonzero(legs), m["POSITION"], t[over[t].all(1)], .02 * tall, .026 * tall, .022 * tall, look)
    return k


def weigh(name, look=False):
    path = os.path.join(HERE, name + "_wear.glb")
    g = Glb(path)
    names, J = g.bones()
    m = g.mesh("cloth")
    P, n = m["POSITION"], len(m["POSITION"])
    tall = float(J["head"][1] / 1.55)
    W = np.zeros((n, len(names)))
    np.add.at(W, (np.arange(n)[:, None], m["JOINTS_0"].astype(int)), m["WEIGHTS_0"].astype(np.float64))
    W /= W.sum(1, keepdims=True)
    cols = [names.index(b) for b in TORSO if b in names]
    off = np.zeros(W.shape)
    parts = charts(m, names, J, 2048)
    for q in parts:
        i = q["i"]
        if q["kind"] == "arm":
            s = "l" if P[i][:, 0].mean() * J["el_l"][0] > 0 else "r"
            a, b = J["sh_" + s], J["el_" + s]
            t = (P[i] - a) @ (b - a) / ((b - a) @ (b - a))
            who, most = cols, 1 - smooth(.05, .33, t)
        elif q["kind"] == "body":
            who = [names.index(b + s) for s in "lr" for b in ARM if b + s in names]
            most = 1 - .88 * smooth(.07 * tall, .15 * tall, J["sh_l"][1] - P[i][:, 1])
        else:
            continue
        had = W[np.ix_(i, who)].sum(1)
        over = np.maximum(had - most, 0)
        over[over < .12] = 0
        off[np.ix_(i, who)] = W[np.ix_(i, who)] * (over / np.maximum(had, 1e-9))[:, None]
    bad = off.sum(1) > 0
    skin = tuck(g, parts, tall, look)
    if look or not bad.any():
        if skin and not look:
            save(path, g)
        return int(bad.sum()), skin
    # 贴图接缝两边是同一个点：并成一个再算，不然缝会裂开
    _, first, weld = np.unique((P * 20000).round().astype(np.int64), axis=0, return_index=True, return_inverse=True)
    weld = weld.ravel()
    k = len(first)
    V, lost = np.zeros((k, W.shape[1])), np.zeros(k)
    np.maximum.at(lost, weld, off.sum(1))
    np.add.at(V, weld, W - off)
    V /= np.maximum(np.bincount(weld, minlength=k), 1)[:, None]
    A = spread(weld[m["t"]], k)
    sure = np.where(lost > 0, np.clip(1 - lost * 2, 0, 1), 1.0)       # 错得多的全听四周的，错得少的自己还算数
    mine = V / np.maximum(V.sum(1, keepdims=True), 1e-9)
    U = mine * sure[:, None]
    for _ in range(60):
        near = A @ U
        fill = near / np.maximum(near.sum(1, keepdims=True), 1e-9)
        U = np.where((lost > 0)[:, None], mine * sure[:, None] + fill * (1 - sure)[:, None], mine)
    ring = (lost > 0).astype(float)
    for _ in range(2):
        ring = np.maximum(ring, .6 * (A @ (ring > .2).astype(float) > 0))
    for _ in range(4):
        U = U * (1 - .5 * ring[:, None]) + (A @ U) * .5 * ring[:, None]
    touched = (ring > 0)[weld]
    W[touched] = U[weld][touched]
    top = np.argsort(-W, 1, kind="stable")[:, :4]
    w = np.take_along_axis(W, top, 1)
    m["JOINTS_0"][touched] = np.where(w > 0, top, 0)[touched]
    m["WEIGHTS_0"][touched] = (w / w.sum(1, keepdims=True))[touched]
    save(path, g)
    return int(bad.sum()), skin


def main():
    a = argparse.ArgumentParser()
    a.add_argument("names", nargs="*")
    a.add_argument("--all", action="store_true")
    a.add_argument("--look", action="store_true")
    a = a.parse_args()
    for n in sorted(os.path.basename(p)[:-9] for p in glob.glob(os.path.join(HERE, "*_wear.glb"))) if a.all else a.names:
        k = weigh(n, a.look)
        if any(k):
            print(n, *k, flush=True)


if __name__ == "__main__":
    main()
