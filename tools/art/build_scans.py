"""实拍道具：把 Poly Haven 的 CC0 模型减面、收成几块平涂的颜色，变成和手搭道具一路的东西。

    pip install trimesh fast-simplification scipy pillow
    python3 tools/art/build_scans.py [--only boombox,camera]
    godot --headless --path client -s ../tools/art/pack_props.gd -- --in=<仓库>/tools/art/out/scans.json --out=res://art3d/props/scans.res

原件是几万面加一套贴图；这儿只留外形和颜色：一件几百到一千多面，颜色写进顶点（sRGB 原值），不带贴图，
和别的道具合在一批里画，手机上不多一次绘制。来源、许可一件一件记在 docs/ASSETS.md。下载的东西放 ~/.cache/tongsui-scans。
"""
import json
import os
import subprocess
import sys

import fast_simplification
import numpy as np
import trimesh
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree

CACHE = os.path.expanduser("~/.cache/tongsui-scans/models")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "scans.json")
LINE_W = 0.010   # 描边多宽（米），和 props_kit 一路
CREASE = np.cos(np.radians(42))

# 名字：(Poly Haven 的编号, 留多少面, 留几种颜色, 绕竖轴转几度, 放大几倍, 只要名字里带这些的零件（空 = 全要）, 染成什么颜色（空 = 原色提亮一点）)
SCANS = {
    "car_cover": ("covered_car", 1500, 2, 90, 0.92, [], "#7d97ac"),
    "payphone": ("korean_public_payphone_01", 2200, 6, 0, 1.0, [], ""),
    "chair_plastic": ("plastic_monobloc_chair_01", 900, 1, 0, 1.0, [], "#e9e6de"),
    "chair_plastic_red": ("plastic_monobloc_chair_01", 900, 1, 0, 1.0, [], "#c8463c"),
    "boombox": ("boombox", 1100, 5, 0, 1.0, [], "#c9685c"),
    "hand_truck": ("hand_truck", 1100, 3, 0, 1.0, [], ""),
    "bench_park": ("painted_wooden_bench", 630, 2, 0, 1.0, [], ""),
    "cash_register": ("CashRegister_01", 1500, 5, 0, 0.8, [], ""),
    "barber_chair": ("BarberShopChair_01", 1300, 4, 0, 0.95, [], ""),
    "wet_sign": ("WetFloorSign_01", 228, 1, 0, 1.0, [], "#f0b429"),
    "cat_stone": ("concrete_cat_statue", 700, 1, 0, 1.4, [], "#c4beb2"),
    "watering_can": ("watering_can_metal_01", 900, 1, 90, 1.0, [], "#4f9a86"),
    "thermos_old": ("modified_thermos", 900, 4, 0, 1.0, [], ""),
    "bin_metal": ("metal_trash_can", 900, 1, 0, 0.85, ["metal_trash_can_handle", "metal_trash_can:"], "#8fa3ac"),
    "tyre": ("old_tyre", 500, 1, 0, 1.0, [], "#3a3f4a"),
    "football_old": ("dirty_football", 500, 1, 0, 1.0, [], "#c08a5c"),
    "tv_color": ("television_02", 900, 4, 0, 1.25, [], ""),
    "suitcase_old": ("vintage_suitcase", 900, 3, 0, 1.0, ["_02_"], "#7c4a34"),
    "suitcase_tan": ("vintage_suitcase", 900, 3, 0, 1.0, ["_01_"], "#c39a62"),
    "vase_old": ("antique_ceramic_vase_01", 500, 1, 0, 1.0, [], "#5f93b4"),
    "armchair_old": ("chinese_armchair", 900, 1, 0, 1.0, [], "#8a3a2e"),
    "drum_stool": ("chinese_stool", 500, 1, 0, 1.0, [], "#9a4a36"),
    "lifebuoy": ("lifebuoy", 1500, 2, 0, 1.0, [], ""),
    "elephant_stone": ("carved_wooden_elephant", 1100, 1, 0, 15.0, [], "#b9b4a8"),
    "barrel_stove": ("barrel_stove", 1300, 2, 0, 1.0, [], "#5a5450"),
    "tea_table_old": ("chinese_tea_table", 700, 1, 0, 1.0, [], "#7e3b2c"),
    "duck_toy": ("rubber_duck_toy", 500, 2, 0, 1.0, [], "#f0b93a"),
    "microscope": ("vintage_microscope", 1400, 3, 0, 1.0, [], ""),
    "bust": ("marble_bust_01", 1300, 1, 0, 1.0, [], "#d9d2c2"),
    "board_stand": ("standing_chalkboard_01", 900, 3, 0, 1.0, [], ""),
    "lantern_wood": ("wooden_lantern_01", 900, 3, 0, 1.0, [], ""),
    "basket_flat": ("wicker_basket_02", 1000, 1, 0, 1.0, [], "#c79c5e"),
    "bucket_wood": ("wooden_bucket_01", 800, 2, 0, 1.0, [], ""),
    "extinguisher": ("korean_fire_extinguisher_01", 700, 3, 0, 1.2, [], "#c9372f"),
    "cctv": ("security_camera_01", 400, 2, 0, 1.3, [], "#d9dcda"),
    "fire_alarm": ("fire_alarm", 300, 2, 0, 1.2, [], "#c9372f"),
}


def hexed(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def mixed(a, b, k):
    return a * (1 - k) + b * k


def calm(f, nrm, size, raw, who, tones):
    """颜色收成一块一块：同一个平面上、原色又差不多的面归一堆；零星的单面跟着四邻走"""
    adj = trimesh.graph.face_adjacency(f)
    root = np.arange(len(f))

    def find(i):
        while root[i] != i:
            root[i] = root[root[i]]
            i = root[i]
        return i
    for i, j in adj:
        if nrm[i] @ nrm[j] > 0.995 and np.abs(raw[i] - raw[j]).max() < 0.24:
            root[find(i)] = find(j)
    heap = np.array([find(i) for i in range(len(f))])
    vote = np.zeros((len(f), tones))
    np.add.at(vote, (heap, who), size)
    who = vote[heap].argmax(1)
    for _ in range(2):
        vote = np.zeros((len(f), tones))
        vote[np.arange(len(f)), who] = 1.2
        for i, j in adj:
            if nrm[i] @ nrm[j] > 0.80:
                vote[i, who[j]] += 1
                vote[j, who[i]] += 1
        who = vote.argmax(1)
    return who


def curl(url, out):
    os.makedirs(os.path.dirname(out), exist_ok=True)
    if not os.path.exists(out):
        subprocess.run(["curl", "-sf", "-m", "120", "-A", "asset-browser/1.0", url, "-o", out], check=True)
    return out


def fetch(i):
    d = json.load(open(curl("https://api.polyhaven.com/files/" + i, os.path.join(CACHE, i, "files.json"))))
    g = d["gltf"]["1k"]["gltf"]
    for p, x in g["include"].items():
        assert ".." not in p and not p.startswith("/"), p
        curl(x["url"], os.path.join(CACHE, i, p))
    return curl(g["url"], os.path.join(CACHE, i, i + ".gltf"))


def cloud(m, n):
    """表面上均匀撒 n 个点，各带贴图上的颜色"""
    pts, fi = trimesh.sample.sample_surface(m, n, seed=7)
    mat = m.visual.material
    base = np.array(mat.baseColorFactor if mat.baseColorFactor is not None else [255] * 4, float)[:3] / 255
    tex = mat.baseColorTexture
    if tex is None:
        return pts, np.tile(base, (len(pts), 1))
    im = np.asarray(tex.convert("RGB"), float) / 255
    bar = trimesh.triangles.points_to_barycentric(m.triangles[fi], pts)
    uv = (m.visual.uv[m.faces[fi]] * bar[..., None]).sum(1) % 1.0
    h, w = im.shape[:2]
    return pts, im[((1 - uv[:, 1]) * (h - 1)).astype(int), (uv[:, 0] * (w - 1)).astype(int)] * base


def build(name):
    src, faces, tones, yaw, size, only, dye = SCANS[name]
    s = trimesh.load(fetch(src), process=False)
    parts, pts, cols = [], [], []
    nodes = [n for n in s.graph.nodes_geometry if not only or any(k in n + ":" for k in only)]
    area = sum(s.geometry[s.graph[n][1]].area for n in nodes)
    for n in nodes:
        T, g = s.graph[n]
        m = s.geometry[g].copy()
        m.apply_transform(T)
        p, c = cloud(m, max(200, int(50000 * m.area / area)))
        pts.append(p)
        cols.append(c)
        parts.append(trimesh.Trimesh(m.vertices, m.faces, process=False))
    pts, cols = np.concatenate(pts), np.concatenate(cols)
    whole = trimesh.util.concatenate(parts)
    whole.merge_vertices(merge_tex=True, merge_norm=True)
    lo, hi = whole.bounds
    v, f = np.asarray(whole.vertices, np.float32), np.asarray(whole.faces)
    if len(f) > faces:
        v, f = fast_simplification.simplify(v, f, target_count=faces, agg=3)
    tri = v[f]
    nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    ln = np.linalg.norm(nrm, axis=1)
    f, tri, nrm = f[ln > 1e-10], tri[ln > 1e-10], nrm[ln > 1e-10]
    area_n = nrm.copy()
    nrm = nrm / np.linalg.norm(nrm, axis=1, keepdims=True)
    # 颜色：一面取七个点，到原件上找最近的，平均；再收成几块平涂的颜色
    w = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4], [3, 3, 1], [1, 3, 3], [3, 1, 3]], float)
    w /= w.sum(1, keepdims=True)
    _, near = cKDTree(pts).query(np.einsum("kj,fjd->fkd", w, tri).reshape(-1, 3), k=4)
    col = np.median(cols[near].reshape(len(f), -1, 3), axis=1)
    pal, who = kmeans2(col, tones, seed=3, minit="++") if tones > 1 else (col.mean(0, keepdims=True), np.zeros(len(f), int))
    who = calm(f, nrm, ln[ln > 1e-10], col, who, tones)
    grey = pal @ [0.30, 0.56, 0.14]
    if dye:   # 照原来的深浅染：用得最多的那一档就是这个颜色，深的更深，浅的发白
        k = grey / grey[np.bincount(who, weights=ln[ln > 1e-10], minlength=tones).argmax()]
        pal = np.where(k[:, None] > 1.25, mixed(hexed(dye), hexed("#f0e9dc"), 0.7), hexed(dye) * np.clip(k[:, None], 0.32, 1.1))
    else:
        pal = np.clip(grey[:, None] + (pal - grey[:, None]) * 1.3, 0, 1) * 1.12
    pal = np.clip(pal * 0.90 + 0.06, 0.09, 0.95)   # 不留死黑死白，和手搭的那批一路
    col = pal[who]
    # 法线：相邻两面夹角小的揉圆，大的留棱
    share = [[] for _ in v]
    for i, t in enumerate(f):
        for k in t:
            share[k].append(i)
    cn = np.zeros((len(f), 3, 3))
    fat = np.zeros((len(v), 3))
    for k, fs in enumerate(share):
        if fs:
            fat[k] = area_n[fs].sum(0)
    fat /= np.maximum(np.linalg.norm(fat, axis=1, keepdims=True), 1e-12)
    for i, t in enumerate(f):
        for j, k in enumerate(t):
            fs = [q for q in share[k] if nrm[q] @ nrm[i] > CREASE]
            cn[i, j] = area_n[fs].sum(0)
    cn /= np.maximum(np.linalg.norm(cn, axis=2, keepdims=True), 1e-12)
    # 摆正：落地的正中是原点
    mid = np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
    a = np.radians(yaw)
    R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    P = (tri - mid) @ R.T * size
    N = cn @ R.T
    thick = min((hi - lo).min() * size * 0.08, LINE_W)
    L = P + (fat @ R.T)[f] * thick
    # 引擎里正面是顺时针
    P, N, L = P[:, [0, 2, 1]], N[:, [0, 2, 1]], L[:, [0, 2, 1]]
    dim = (hi - lo) @ np.abs(R.T) * size
    print("%-14s %6d → %5d 面  %.2f × %.2f × %.2f 米" % (name, len(whole.faces), len(f), *dim))
    return {"v": P.round(4).ravel().tolist(), "n": N.round(3).ravel().tolist(),
            "c": np.repeat(col, 3, axis=0).round(3).ravel().tolist(), "l": L.round(4).ravel().tolist()}


def main():
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(SCANS)
    out = {n: build(n) for n in only}
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    json.dump(out, open(OUT, "w"))


if __name__ == "__main__":
    main()
