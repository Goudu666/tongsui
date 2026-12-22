"""写 glb。一个人一个文件：一副骨架、几块蒙皮网格（身子、脸、头发）。

顶点里带的数（着色器按这个上色，见 client/shaders/3d/figure.gdshader）：
  UV   = (颜色格, 窝：0 敞着，1 压到墨)
  UV2  = (描边粗细倍数, 花样坐标)
"""
import json
import struct

import numpy as np


def write(path, bones, meshes, extras):
    """bones: [(名字, 父亲序号, 位置, 4x4 整体变换)]；meshes: [(名字, dict(v, n, t, uv, uv2, col, j, w))]"""
    buf = bytearray()
    views, accs = [], []

    def put(arr, target=None, minmax=False):
        kind = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4", 16: "MAT4"}[1 if arr.ndim == 1 else arr.shape[1]]
        ct = {"float32": 5126, "uint16": 5123, "uint32": 5125, "uint8": 5121}[str(arr.dtype)]
        while len(buf) % 4:
            buf.append(0)
        v = {"buffer": 0, "byteOffset": len(buf), "byteLength": arr.nbytes}
        if target:
            v["target"] = target
        views.append(v)
        buf.extend(arr.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": ct, "count": len(arr), "type": kind}
        if minmax:
            a["min"], a["max"] = [float(x) for x in arr.min(0)], [float(x) for x in arr.max(0)]
        accs.append(a)
        return len(accs) - 1

    def thin(arr, on, box=False):
        """稀疏存法：只写真动了的点，其余当零。形变键一多，密着写一个人要十九兆。"""
        idx = np.flatnonzero(on)
        if len(idx) == 0:
            idx = np.array([0])
        part = arr[idx].astype(np.float32)
        ref = [put(idx.astype(np.uint16 if len(arr) < 65536 else np.uint32)), put(part)]
        i, q = [accs[k] for k in ref]
        del accs[-2:]
        a = {"componentType": 5126, "count": len(arr), "type": "VEC3",
             "sparse": {"count": len(idx), "indices": {"bufferView": i["bufferView"], "componentType": i["componentType"]}, "values": {"bufferView": q["bufferView"]}}}
        if box:
            a["min"], a["max"] = [float(min(x, 0)) for x in part.min(0)], [float(max(x, 0)) for x in part.max(0)]
        accs.append(a)
        return len(accs) - 1

    nodes = []
    for name, parent, _, xf in bones:
        loc = xf if parent < 0 else np.linalg.inv(bones[parent][3]) @ xf
        nodes.append({"name": name, "matrix": [float(x) for x in loc.T.reshape(-1)]})
    for i, b in enumerate(bones):
        if b[1] >= 0:
            nodes[b[1]].setdefault("children", []).append(i)
    inv = np.stack([np.linalg.inv(b[3]).T.reshape(-1) for b in bones]).astype(np.float32)
    skin = {"joints": list(range(len(bones))), "inverseBindMatrices": put(inv), "skeleton": 0}
    gl_meshes, roots = [], [0]
    for name, m in meshes:
        at = {"POSITION": put(m["v"].astype(np.float32), 34962, True), "NORMAL": put(m["n"].astype(np.float32), 34962),
              "TEXCOORD_0": put(m["uv"].astype(np.float32), 34962), "TEXCOORD_1": put(m["uv2"].astype(np.float32), 34962)}
        if "j" in m:
            at["JOINTS_0"], at["WEIGHTS_0"] = put(m["j"].astype(np.uint16), 34962), put(m["w"].astype(np.float32), 34962)
        if "col" in m:
            at["COLOR_0"] = put(m["col"].astype(np.float32), 34962)
        if "tan" in m:  # 发丝的走向；眼珠的右向
            t = m["tan"] if m["tan"].shape[1] == 4 else np.concatenate([m["tan"], np.ones((len(m["v"]), 1))], 1)
            at["TANGENT"] = put(t.astype(np.float32), 34962)
        prim = {"attributes": at, "indices": put(m["t"].reshape(-1).astype(np.uint32), 34963), "material": len(gl_meshes)}
        gm = {"name": name, "primitives": [prim]}
        if m.get("morph"):  # 形变键：每个键一份位置差、法线差
            prim["targets"] = []
            for p, n in m["morph"].values():
                on = (np.abs(p).max(1) > 4e-5) | (np.abs(n).max(1) > 0.012)
                prim["targets"].append({"POSITION": thin(p, on, True), "NORMAL": thin(n, on)})
            gm["extras"] = {"targetNames": list(m["morph"])}
            gm["weights"] = [0.0] * len(m["morph"])
        gl_meshes.append(gm)
        nodes.append({"name": name, "mesh": len(gl_meshes) - 1, **({"skin": 0} if "j" in m else {})})  # 没有权重的是硬挂件（头发挂在头上）
        roots.append(len(nodes) - 1)
    doc = {"asset": {"version": "2.0", "generator": "tongsui figures"}, "scene": 0, "scenes": [{"nodes": roots, "extras": extras}],
           "nodes": nodes, "meshes": gl_meshes, "skins": [skin], "materials": [{"name": n} for n, _ in meshes],
           "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}
    js = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    while len(buf) % 4:
        buf.append(0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(buf), 0x004E4942) + bytes(buf))
