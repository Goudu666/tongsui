"""只重梳头发，换进做好的 <名字>_wear.glb，衣服一个点不动：

    python3 tools/art/figures/rehair.py mei_old qing_old [--game client/art3d/humans] [--out 目录]
    python3 tools/art/figures/rehair.py mei_young --press          # 只把悬空的发卡、头绳按回头发上（每一身都过一遍，按过的不会再动）

头发每个人只存一份（平常那身的 _wear.glb 里），四季、家境的衣服都用它，所以改发型不用重新落布，也不会把裤腿、领子的后处理冲掉。
不给 --out 就直接写回游戏目录。换完发型再跑一次 --press：发卡是照旧发型摆的。长头发要落在衣服外头：碰撞用的是这份 glb 里现成的衣服。
"""
import argparse
import glob as files
import json
import os
import struct

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

import dress
import glb
import groom
import looks
import taper

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../client/art3d/humans")
KEYS = dict(POSITION="v", NORMAL="n", TEXCOORD_0="uv", TEXCOORD_1="uv2", COLOR_0="col", TANGENT="tan", JOINTS_0="j", WEIGHTS_0="w")


def parts(path):
    """glb 里每块网格的全部属性，名字照 glb.write 要的来。"""
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j, b = json.loads(d[20:20 + n]), d[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(b, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], -1)
    return [(m["name"], dict({KEYS[k]: acc(i) for k, i in m["primitives"][0]["attributes"].items()}, t=acc(m["primitives"][0]["indices"]).reshape(-1, 3))) for m in j["meshes"]]


def comb(who, game):
    M, B = dress.load(os.path.join(game, who + ".glb"))
    J = {x[0]: x[3][:3, 3] for x in B}
    old = parts(os.path.join(game, who + "_wear.glb"))
    worn = dict(old)["cloth"]
    look = looks.LOOKS[who]
    h, s = M["head"], M["skin"]
    c, R = dress.skull(h["v"], J, who)
    low = h["v"][:, 1] < c[1] - .98 * R
    bv, bn = np.vstack([s["v"], h["v"][low], worn["v"][::4]]), np.vstack([s["n"], h["n"][low], worn["n"][::4]])
    near = (bv[:, 1] > c[1] - 8.2 * R) & (np.abs(bv[:, 0]) < 2.8 * R)
    sc = groom.Scalp((h["v"] - c) / R, h["t"], ((bv[near] - c) / R, bn[near]))
    sc.fit, sc.joint = look.get("fit", 1.0) / R, (J["head"] - c) / R
    m = look["hair"](sc)
    hair = dict(v=m["v"] * R + c - J["head"], n=m["n"], t=m["t"], uv=m["uv"], uv2=m["uv2"], col=m["col"], tan=m["tan"])
    return B, [(k, hair if k == "hair" else v) for k, v in old], len(m["t"])


def press(m, J, hair, head):
    """发卡、头绳：头上那几样不到八厘米的小件。挨着的算一样东西一起挪，朝最近的头发挪到只离一毫米半。"""
    v = m["v"].astype(float).copy()
    _, w = np.unique(np.round(v * 2e4).astype(np.int64), axis=0, return_inverse=True)
    w = w.ravel()
    t = w[m["t"]]
    e = np.vstack([t[:, :2], t[:, 1:]])
    k = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (w.max() + 1,) * 2), directed=False)[1][w]
    small = [i for i in np.unique(k[v[:, 1] > head[1] - .02]) if np.ptp(v[k == i], 0).max() < .08 and v[k == i, 1].min() > head[1] - .05]
    while small:
        mine = [small.pop()]
        at = v[k == mine[0]].mean(0)
        mine += [i for i in small if np.linalg.norm(v[k == i].mean(0) - at) < .04]
        small = [i for i in small if i not in mine]
        q = np.isin(k, mine)
        d, i = hair.query(v[q])
        if d.min() > .003:
            u = (hair.data[i] - v[q]).mean(0)
            v[q] += u / np.linalg.norm(u) * (d.min() - .0015)
    return v.astype(np.float32)


def fasten(who, game, out):
    M, B = dress.load(os.path.join(game, who + ".glb"))
    J = {x[0]: x[3][:3, 3] for x in B}
    own = os.path.join(out, who + "_wear.glb")
    h = dict(parts(own if os.path.exists(own) else os.path.join(game, who + "_wear.glb")))["hair"]
    T = (h["v"] + J["head"])[h["t"].astype(int)]
    S = np.einsum("nki,nij->nkj", np.random.default_rng(0).dirichlet([1, 1, 1], (len(T), 6)), T).reshape(-1, 3)   # 头发面上撒点
    for f in sorted(files.glob(os.path.join(out, who + "_*wear.glb"))):
        if "under" in looks.LOOKS.get(os.path.basename(f)[:-9], {}):
            continue                                                  # 戴帽子的：小件是帽子上的蝴蝶结，不是发卡
        taper.patch(f, press, cKDTree(S), dress.skull(M["head"]["v"], J, who)[0])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("who", nargs="+")
    ap.add_argument("--game", default=GAME)
    ap.add_argument("--out")
    ap.add_argument("--press", action="store_true")
    o = ap.parse_args()
    for w in o.who:
        if o.press:
            fasten(w, o.game, o.out or o.game)
            continue
        bones, meshes, n = comb(w, o.game)
        glb.write(os.path.join(o.out or o.game, w + "_wear.glb"), bones, meshes, {})
        print("%s 头发 %d 面" % (w, n))
