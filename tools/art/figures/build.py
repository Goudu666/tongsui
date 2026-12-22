"""捏人物：python3 tools/art/figures/build.py [名字 ...] [--out 目录]
名字：qing_childhood … mei_old（两个主角各五段），folk_*（街坊）。不写就全做。输出 client/art3d/figures/*.glb。
"""
import json
import os
import sys
import time

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cast  # noqa: E402
import face  # noqa: E402
import glb  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../client/art3d/figures")

# 街坊各按哪个岁数的脸长
STAGE = {"folk_man": "young", "folk_worker": "middle", "folk_uncle": "old", "folk_woman": "young", "folk_aunt": "old",
         "folk_granny": "old", "folk_grandpa": "old", "folk_boy": "childhood", "folk_girl": "childhood"}


def fringe(h, path, drop=0.085, slide=0.03):
    """刘海落在脸上的影：把前头的发束往下、往旁边挪一点拍扁，存一张小灰图。"""
    im = Image.new("L", (512, 512), 0)
    d = ImageDraw.Draw(im)
    v, t = h["v"], h["t"]
    for a in t[v[t][:, :, 2].min(1) > 0.35]:
        d.polygon([((v[i, 0] + slide + 1) * 256, (1 - v[i, 1] + drop) * 256) for i in a], fill=255)
    im.filter(ImageFilter.GaussianBlur(3)).resize((256, 256), Image.LANCZOS).save(path)


def make(name, out):
    t0 = time.time()
    g, head, hair, tails, meta = cast.CAST[name]()
    b = g.b
    bones = b.bones()
    order = [q[0] for q in bones]
    body = g.merged(order)
    meshes = [("body", body)]
    hr = b.hr
    rig = order.index("head")

    def rigid(m, uv, uv2):
        N = len(m["v"])
        j = np.zeros((N, 4), int)
        j[:, 0] = rig
        w = np.zeros((N, 4), np.float32)
        w[:, 0] = 1
        return dict(v=m["v"] * hr, n=m["n"], t=m["t"], uv=uv, uv2=uv2, j=j, w=w)
    v, t, n, ear = head
    stage = STAGE.get(name) or name.split("_")[1]
    lift = np.array([0, face.GROW[stage][2], 0], np.float32)
    meshes.append(("face", rigid(dict(v=face.grow(v, stage), n=n, t=t), v[:, :2], np.stack([v[:, 2], ear], 1))))
    h = hair.done()
    fringe(h, os.path.join(out, name + "_fringe.png"))
    h["v"] = h["v"] + lift
    meshes.append(("hair", rigid(h, h["uv"], h["uv2"])))
    for k, (th, piv) in tails.items():
        m = th.done()
        m["v"] = m["v"] - np.asarray(piv, np.float32)
        meshes.append((k, rigid(m, m["uv"], m["uv2"])))
        meta.setdefault("tails", {})[k] = [float(x) for x in (np.asarray(piv) + lift) * hr]
    s = dict(height=b.H, hr=hr, head_c=(b.head_c - b.head_p).tolist(), hip_y=b.hip_y, torso=b.T, shoulder_y=b.sh_y, sh_half=b.sh_x / 0.9, hip_half=b.th_x / 0.52, waist=b.waist,
             thigh=b.thigh, shin=b.shin, ankle=b.ankle, foot=b.foot, upper=b.upper, fore=b.fore, hand=b.hand, arm_r=b.arm_r, leg_r=b.leg_r, depth=b.depth, neck=b.neck_len)
    s = {k: ([float(x) for x in q] if isinstance(q, list) else float(q)) for k, q in s.items()}
    meta["spec"] = s
    meta["joints"] = {k: [float(x) for x in (b.J[k] - (b.J[p] if p else 0))] for k, p in b.PARENT.items()}
    # 关节相对父亲的位置按垂手站直算：胳膊、腿的骨头本来就顺着 -Y
    for q in "lr":
        meta["joints"].update({"el_" + q: [0, -b.upper, 0], "hand_" + q: [0, -b.fore, 0], "fk_" + q: [0, -b.hand * .92, 0], "fm_" + q: [0, -b.hand * .5, 0],
                               "kn_" + q: [0, -b.thigh, 0], "an_" + q: [0, -b.shin, 0]})
    meta["joints"] = {k: [float(x) for x in q] for k, q in meta["joints"].items()}
    glb.write(os.path.join(out, name + ".glb"), bones, meshes, {})
    tris = {k: len(m["t"]) for k, m in meshes}
    print("%s  %s 面  %.1f 秒" % (name, tris, time.time() - t0), flush=True)
    return meta


if __name__ == "__main__":
    args = sys.argv[1:]
    out = OUT
    if "--out" in args:
        i = args.index("--out")
        out = args[i + 1]
        del args[i:i + 2]
    os.makedirs(out, exist_ok=True)
    names = args or list(cast.CAST)
    for nm in names:
        meta = make(nm, out)
        with open(os.path.join(out, nm + ".json"), "w") as f:
            json.dump(meta, f, ensure_ascii=False, separators=(",", ":"))
