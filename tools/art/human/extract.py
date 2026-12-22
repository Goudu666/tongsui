"""从 MPFB 的数据目录里挑出用得着的那几份，压成 base.npz（只在换底模数据时跑一回）。

  python3 -I tools/art/human/extract.py <mpfb2 数据目录> <faceunits 目录>

数据是 MakeHuman / MPFB 的核心人体，CC0 1.0（见同目录 LICENSE.md）。读法是自己写的，没用它们的代码。
"""
import glob
import gzip
import json
import os
import sys

import numpy as np

N = 19158
KEEP = ("head", "cheek", "chin", "eyes", "eyebrows", "forehead", "mouth", "nose", "ears", "neck")


def obj(p):
    v, t, f, ft, g, cur, names = [], [], [], [], [], 0, []
    for line in open(p):
        s = line.split()
        if not s:
            continue
        if s[0] == "v":
            v.append([float(x) for x in s[1:4]])
        elif s[0] == "vt":
            t.append([float(x) for x in s[1:3]])
        elif s[0] == "g":
            if s[1] not in names:
                names.append(s[1])
            cur = names.index(s[1])
        elif s[0] == "f":
            a = [[int(y) - 1 for y in x.split("/")[:2]] for x in s[1:]]
            a += a[-1:] * (4 - len(a))
            f.append([q[0] for q in a])
            ft.append([q[1] for q in a])
            g.append(cur)
    return v, t, f, ft, g, names


def target(p):
    i, d = [], []
    for line in (gzip.open(p, "rt") if p.endswith(".gz") else open(p)):
        s = line.split()
        if len(s) < 4 or s[0].startswith("#") or int(s[0]) >= N:
            continue
        i.append(int(s[0]))
        d.append([float(x) for x in s[1:4]])
    return np.array(i, np.uint16), np.array(d, np.float32).reshape(-1, 3)


def main(src, units):
    out = {}
    v, t, f, ft, g, names = obj(os.path.join(src, "3dobjs/base.obj"))
    out["v"], out["t"] = np.array(v, np.float32), np.array(t, np.float32)
    out["f"], out["ft"], out["g"] = np.array(f, np.uint16), np.array(ft, np.uint16), np.array(g, np.uint8)
    meta = {"groups": names}
    paths = {}
    for d in KEEP:
        for p in glob.glob(os.path.join(src, "targets", d, "*.target.gz")):
            paths[d + "/" + os.path.basename(p)[:-10]] = p
    for p in glob.glob(os.path.join(src, "targets/macrodetails/**/*.target.gz"), recursive=True):
        n = os.path.basename(p)[:-10]
        if n.startswith(("african", "caucasian")) or "maxmuscle" in n or "uncommon" in n or "baby" in n or "height" in n:
            continue
        paths["macro/" + n] = p
    for p in glob.glob(os.path.join(units, "*.target")):
        paths["unit/" + os.path.basename(p)[:-7]] = p
    meta["targets"], at, idx, dv = {}, 0, [], []
    for k in sorted(paths):
        i, d = target(paths[k])
        meta["targets"][k] = [at, at + len(i)]
        at += len(i)
        idx.append(i)
        dv.append(d)
    out["ti"], out["td"] = np.concatenate(idx), np.round(np.concatenate(dv) * 1000).astype(np.int16)
    rig = json.load(open(os.path.join(src, "rigs/standard/rig.default.json")))
    meta["rig"] = {k: {"parent": b["parent"], "at": b["head"].get("cube_name") or b["head"].get("vertex_indices") or b["head"].get("vertex_index")} for k, b in rig.items()}
    w = json.load(open(os.path.join(src, "rigs/standard/weights.default.json")))["weights"]
    bn = list(w)
    meta["bones"] = bn
    trip = [(i, bn.index(k), x) for k in bn for i, x in w[k] if x > 0.002]
    out["wi"], out["wb"], out["ww"] = np.array([a[0] for a in trip], np.uint16), np.array([a[1] for a in trip], np.uint8), np.array([a[2] for a in trip], np.float16)
    out["meta"] = np.frombuffer(json.dumps(meta).encode(), np.uint8)
    np.savez_compressed(os.path.join(os.path.dirname(os.path.abspath(__file__)), "base.npz"), **out)


main(*sys.argv[1:3])
