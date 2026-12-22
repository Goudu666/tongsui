"""从 VRoid 的 CC0 样例里抽出头：脸、五官、形变键、脖子、后脑勺、头发。身子和衣服不要。

    python3 -I tools/art/anime/extract.py 样例目录 输出目录

样例：github.com/madjin/vrm-samples 的 vroid/beta/，许可见同目录 LICENSE.md。出来的 npz 已经换成我们的坐标（米，脸朝 +Z，人的左手在 +X）。
"""
import json
import os
import struct
import sys

import numpy as np

KIND = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
HEADS = {"girl": "HairSample_Female", "boy": "HairSample_Male"}
HAIRS = {"girl": "HairSample_Female", "boy": "HairSample_Male", "boy2": "Sakurada_Fumiriya", "girl2": "Sendagaya_Shino"}
TURN = np.array([-1.0, 1, -1])                        # VRM 0 的脸朝 -Z


class Glb:
    def __init__(s, path):
        raw = open(path, "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        s.doc, s.blob = json.loads(raw[20:20 + n]), raw[28 + n:]

    def read(s, i):
        a = s.doc["accessors"][i]
        n, d = SIZE[a["type"]], np.dtype(KIND[a["componentType"]])

        def chunk(view, offset, count, d, n):
            return np.frombuffer(s.blob, d, count * n, s.doc["bufferViews"][view].get("byteOffset", 0) + offset).reshape(count, n)
        out = chunk(a["bufferView"], a.get("byteOffset", 0), a["count"], d, n).copy() if "bufferView" in a else np.zeros((a["count"], n), d)
        if "sparse" in a:
            q = a["sparse"]
            ix = chunk(q["indices"]["bufferView"], q["indices"].get("byteOffset", 0), q["count"], np.dtype(KIND[q["indices"]["componentType"]]), 1)[:, 0]
            out[ix] = chunk(q["values"]["bufferView"], q["values"].get("byteOffset", 0), q["count"], d, n)
        return out

    def rest(s):
        """每个节点的世界位置（样例的骨头都没有旋转）。"""
        at = {}

        def walk(i, p):
            q = p + np.array(s.doc["nodes"][i].get("translation", [0, 0, 0]))
            at[s.doc["nodes"][i]["name"]] = q
            for c in s.doc["nodes"][i].get("children", []):
                walk(c, q)
        for r in s.doc["scenes"][0]["nodes"]:
            walk(r, np.zeros(3))
        return at


def part(g, prim, keep=None):
    a = prim["attributes"]
    t = g.read(prim["indices"])[:, 0].astype(int).reshape(-1, 3)
    p = g.read(a["POSITION"]).astype(float)
    if keep is not None:
        t = t[keep(p, a)[t].all(1)]
    on, t = np.unique(t, return_inverse=True)
    return on, t.reshape(-1, 3), p[on] * TURN, g.read(a["NORMAL"]).astype(float)[on] * TURN, g.read(a["TEXCOORD_0"]).astype(float)[on]


def head(path):
    g = Glb(path)
    face, body = g.doc["meshes"][0], g.doc["meshes"][1]
    names = [n.split("Fcl_")[-1].split(".")[-1] for n in face["primitives"][0]["extras"]["targetNames"]]
    out = {}
    for q in face["primitives"]:
        n = g.doc["materials"][q["material"]]["name"].split("_00_", 1)[1].rsplit("_", 1)[0]
        n = {"FaceMouth_00": "mouth", "EyeWhite_00": "white", "FaceEyeline_00": "line", "FaceEyelash_00": "lash", "FaceBrow_00": "brow", "EyeIris_00": "iris", "Face_00": "face"}.get(n)
        if n is None:
            continue
        if n == "face" and "face_t" in out:
            n = "ear"
        on, t, p, nn, uv = part(g, q)
        out.update({n + "_v": p, n + "_n": nn, n + "_uv": uv, n + "_t": t})
        out[n + "_m"] = np.stack([g.read(m["POSITION"]).astype(float)[on] * TURN for m in q["targets"]])
    at = g.rest()
    joints = g.doc["skins"][1 if len(g.doc["skins"]) > 1 else 0]["joints"]
    names_j = [g.doc["nodes"][i]["name"] for i in joints]
    up = [i for i, n in enumerate(names_j) if n in ("J_Bip_C_Neck", "J_Bip_C_Head")]
    base = at["J_Bip_C_Neck"][1]

    def neck(p, a):                                   # 脖子以上：锁骨以下的一概不取
        j, w = g.read(a["JOINTS_0"]), g.read(a["WEIGHTS_0"])
        return ((np.isin(j, up) * w).sum(1) > 0.5) & (p[:, 1] > base - 0.012) & (np.abs(p[:, 0]) < 0.11)
    n = 0
    for q in body["primitives"]:
        if "Body" not in g.doc["materials"][q["material"]]["name"]:
            continue
        on, t, p, nn, uv = part(g, q, neck)
        if len(t):
            out.update({"neck%d_v" % n: p, "neck%d_n" % n: nn, "neck%d_uv" % n: uv, "neck%d_t" % n: t})
            n += 1
    out["targets"] = np.array(names)
    for k, w in ("head", "J_Bip_C_Head"), ("neck", "J_Bip_C_Neck"), ("eye_l", "J_Adj_L_FaceEye"), ("eye_r", "J_Adj_R_FaceEye"):
        out["at_" + k] = at[w] * TURN
    return out


def hair(path):
    g = Glb(path)
    P, N, U, T, S, o = [], [], [], [], [], 0
    for m in g.doc["meshes"]:
        for q in m["primitives"]:
            if "HAIR" not in g.doc["materials"][q["material"]]["name"].upper():
                continue
            _, t, p, nn, uv = part(g, q)
            P.append(p), N.append(nn), U.append(uv), T.append(t + o), S.append(np.full(len(p), len(S)))
            o += len(p)
    return {"v": np.concatenate(P), "n": np.concatenate(N), "uv": np.concatenate(U), "t": np.concatenate(T), "strand": np.concatenate(S), "head": g.rest()["J_Bip_C_Head"] * TURN}


if __name__ == "__main__":
    src, out = sys.argv[1:3]
    for k, f in HEADS.items():
        d = head(os.path.join(src, f + ".vrm"))
        np.savez_compressed(os.path.join(out, "head_%s.npz" % k), **{a: (w.astype(np.float32) if w.dtype == float else w) for a, w in d.items()})
        print(k, {a: w.shape for a, w in d.items() if a.endswith("_v")}, {a: w.round(3).tolist() for a, w in d.items() if a.startswith("at_")})
        print(list(d["targets"]))
    for k, f in HAIRS.items():
        d = hair(os.path.join(src, f + ".vrm"))
        np.savez_compressed(os.path.join(out, "hair_%s.npz" % k), **{a: (w.astype(np.float32) if w.dtype == float else w) for a, w in d.items()})
        print("hair", k, len(d["v"]), len(d["t"]), d["strand"].max() + 1)
