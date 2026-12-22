"""量眼皮和嘴角：各个表情键推到头，占掉眼裂（上下眼皮的缝）几成；笑到头嘴角走几毫米。写进模型的 json（lid）。

    python3 tools/art/figures/lids.py 目录/mei_young 目录/qing_young

换了脸、改了眼睛或嘴的大小就跑一遍。muscles3d.gd 按这几个数分配眼皮，眨眼才正好合上、笑着往下看不会变成闭眼。
只读 glb 里 head 那块网格的顶点和形态键，不依赖 Blender。
"""

import json
import struct
import sys

import numpy as np

KEYS = ("eyeBlink", "eyeSquint", "eyeWide", "eyeLookDown", "eyeLookUp", "cheekSquint")
KIND = {5121: "u1", 5123: "u2", 5125: "u4", 5126: "f4"}
SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read_glb(path):
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20 : 20 + n])
    blob = raw[20 + n + 8 :]

    def chunk(view, offset, count, kind, size):
        at = doc["bufferViews"][view].get("byteOffset", 0) + offset
        return np.frombuffer(blob, kind, count * size, at).reshape(count, size)

    def accessor(i):
        a = doc["accessors"][i]
        kind, size = KIND[a["componentType"]], SIZE[a["type"]]
        out = np.zeros((a["count"], size), np.float32)
        if "bufferView" in a:
            out = chunk(a["bufferView"], a.get("byteOffset", 0), a["count"], kind, size).astype(np.float32)
        if "sparse" in a:  # 形态键多半是稀疏存的：只记动了的顶点
            s = a["sparse"]
            ix, val = s["indices"], s["values"]
            rows = chunk(ix["bufferView"], ix.get("byteOffset", 0), s["count"], KIND[ix["componentType"]], 1)[:, 0]
            out = out.copy()
            out[rows] = chunk(val["bufferView"], val.get("byteOffset", 0), s["count"], kind, size)
        return out

    return doc, accessor


def measure(path):
    doc, accessor = read_glb(path + ".glb")
    meta = json.load(open(path + ".json", encoding="utf-8"))
    head = next(m for m in doc["meshes"] if m["name"].startswith("head"))
    prim, names = head["primitives"][0], head["extras"]["targetNames"]
    at = accessor(prim["attributes"]["POSITION"])
    move = {k: accessor(prim["targets"][names.index(k + "Left")]["POSITION"])[:, 1] for k in KEYS}
    chain = ("root", "hips", "spine", "chest", "neck", "head", "eye_l")
    eye = sum(np.array(meta["joints"][k]) for k in chain)
    rows = []
    for dx in (-0.005, 0.0, 0.005):  # 瞳孔正中和两边各五毫米
        near = (abs(at[:, 0] - eye[0] - dx) < 0.002) & (abs(at[:, 1] - eye[1]) < 0.014) & (at[:, 2] > eye[2] + 0.008)
        blink = move["eyeBlink"]
        # 上睑缘：眨眼时动得最多的那批里最低的一点；下睑缘：眨眼时不动的里头最高的一点
        up = np.where(near & (blink < 0.6 * blink[near].min()))[0]
        low = np.where(near & (blink > -0.0005) & (at[:, 1] < eye[1]))[0]
        u, d = up[at[up, 1].argmin()], low[at[low, 1].argmax()]
        gap = at[u, 1] - at[d, 1]
        rows.append([gap] + [(move[k][u] - move[k][d]) / gap for k in KEYS])
    gap, blink, squint, wide, down, rise, cheek = np.mean(rows, 0)
    shut = [-1.0 / r[1] for r in rows]
    # 嘴角笑到头走多远，折成瞳距 63 毫米的头：成人抿着嘴笑到最大也只有 9.3 毫米（出处在 docs/MOTION.md）
    grin = np.linalg.norm(accessor(prim["targets"][names.index("mouthSmileLeft")]["POSITION"]), axis=1).max()
    lid = {
        "gap": gap,  # 眼裂多高（米），只给人看
        "shut": (max(shut) + shut[1]) * 0.5,  # 眨眼键推到多少正好合上
        "down": -down,
        "squint": -squint,
        "cheek": -cheek,
        "up": -rise,
        "wide": wide,
        "grin": grin * 0.063 / (2.0 * eye[0]),
    }
    return meta, {k: round(float(v), 4) for k, v in lid.items()}


def main():
    for path in sys.argv[1:]:
        meta, lid = measure(path)
        meta["lid"] = lid
        with open(path + ".json", "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False)
        print(path, lid)


if __name__ == "__main__":
    main()
