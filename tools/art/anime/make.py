"""捏日漫脸的人：python3 tools/art/anime/make.py [名字 ...] --out 目录 [--wear 目录] [--game]

--wear 是做好的头发衣服（tools/art/figures/dress.py 出的）：删掉衣服盖住的皮肤，刘海的影子也按它画。
--form 把整个身子另存一份 npz 当衣架（dress.py 的 --body），童年、少年的模型里没有身子，做衣服得靠它。
--game 再把头发衣服和贴图一起收进输出目录（不给 --out 就是 client/art3d/humans），贴图转 webp。

头是 head.py 捏的（VRoid 的 CC0 样例头），脖子以下、手、骨架还是 tools/art/human 那副身子；接缝在脖子根，藏在领口里。
出 <名字>.glb、<名字>.json、几张贴图。骨头名字、形变键名字和半写实那套一样，衣服头发的文件也通用。
"""
import json
import os
import sys
import time

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "../human"), os.path.join(HERE, "../figures")]
import cast  # noqa: E402
import draw  # noqa: E402
import glb  # noqa: E402
import head  # noqa: E402
import importlib.util  # noqa: E402

import body  # noqa: E402
import person  # noqa: E402

_s = importlib.util.spec_from_file_location("human_make", os.path.join(HERE, "../human/make.py"))
human = importlib.util.module_from_spec(_s)
_s.loader.exec_module(human)
OUT = os.path.join(HERE, "../../../client/art3d/humans")
soft = head.soft


def nearest(p, v, t):
    """每个点到一张网格的最近点、那儿的法线、三角号、重心坐标。"""
    import bpy  # noqa: F401
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc
    tree = BVHTree.FromPolygons(v.tolist(), t.tolist())
    q, f, b = np.zeros_like(p), np.zeros(len(p), int), np.zeros((len(p), 3))
    for i, a in enumerate(p):
        c, _, k, _ = tree.find_nearest(Vector(a))
        q[i], f[i] = c, k
        b[i] = poly_3d_calc([Vector(v[j]) for j in t[k]], c)
    return q, f, b


def throat(v, at):
    """底模的脖子一上来就往外铺成下颌底，短脖子的人那一片正好顶着日漫头的脖子。把它立成一根管子：每个方向最多粗到喉咙那么粗，多出来的往里收、往上顶，接着当脖子。"""
    v = v.copy()
    y = v[:, 1] - at[1]
    x, z = v[:, 0], v[:, 2] - at[2]
    a, r = np.abs(np.degrees(np.arctan2(x, z))), np.hypot(x, z)
    base = lambda a: np.interp(a, [40, 80, 120], [-.035, -.004, .010])       # 量粗细的高度：前头量喉咙，两边、后头要让过斜方肌
    near = (np.abs(y - base(a)) < .012) & (r < .10)
    at_ = np.arange(0, 181, 15)
    lim = np.array([np.median(r[near & (np.abs(a - q) < 14)]) if (near & (np.abs(a - q) < 14)).any() else np.nan for q in at_])
    lim = np.interp(a, at_[~np.isnan(lim)], lim[~np.isnan(lim)])
    over = np.maximum(r - lim, 0) * soft(-.010, .010, y - base(a)) * (y < .12) * (r < .14)
    k = 1 - over / np.maximum(r, 1e-6)
    v[:, 0], v[:, 2] = x * k, z * k + at[2]
    v[:, 1] += over * .8
    return v


def shaded(v, chin, front):
    """下巴落在脖子上的影：一条跟着下颌走的弧，中间最低，往两边、往后抬。写成到这条弧的远近，影子的边不跟着三角走。"""
    line = chin - .024 + .55 * np.maximum(np.abs(v[:, 0]) - .006, 0) + .10 * (front - v[:, 2])
    return np.clip(.5 + (v[:, 1] - line) / .024, 0, 1)


def strands(path, at, s, girl):
    """头发网格（hair_*.npz 的格式）放到头上：贴图坐标换成（横过一束 -1..1，顺着 0 根 1 梢）。"""
    d = np.load(path)
    v, n, uv, st = d["v"].astype(float), d["n"].astype(float), d["uv"].astype(float), d["strand"]
    v = (v - d["head"]) * s
    out, tone = np.zeros_like(uv), np.zeros(len(v))
    rng = np.random.default_rng(4)
    for i in range(st.max() + 1):
        q = st == i
        for k in 0, 1:
            a = uv[q, k]
            out[q, k] = (a - a.min()) / max(np.ptp(a), 1e-6)
        if np.corrcoef(out[q, 1], v[q, 1])[0, 1] > 0:   # 梢在下
            out[q, 1] = 1 - out[q, 1]
        tone[q] = rng.uniform()
    out[:, 0] = out[:, 0] * 2 - 1
    halo = (v[:, 1] - .150 * s / .98) / .11 + .35 * (1 - out[:, 1]) * 0
    return v + at, n, out, np.stack([tone, halo], 1), d["t"]


def worn(path, at):
    """定稿的头发（<名字>_wear.glb 里的 hair，按头那根骨头摆的）：只拿来算刘海落在脸上的影。"""
    b = open(path, "rb").read()
    k = int.from_bytes(b[12:16], "little")
    g, b = json.loads(b[20:20 + k]), b[28 + k:]
    p = next(m for m in g["meshes"] if m["name"] == "hair")["primitives"][0]

    def acc(i):
        a = g["accessors"][i]
        o = g["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        kind = {5126: "f4", 5125: "u4", 5123: "u2"}[a["componentType"]]
        return np.frombuffer(b, kind, a["count"] * (3 if a["type"] == "VEC3" else 1), o)
    return acc(p["attributes"]["POSITION"]).reshape(-1, 3).astype(float) + at, acc(p["indices"]).reshape(-1, 3).astype(int)


def make(name, out, wear=None, size=2048, hair=None, form=None):
    t0 = time.time()
    c = cast.CAST[name]
    # ---- 身子 ----
    hc = dict(person.CAST[c["body"]], height=c["tall"])
    hc["figure"] = dict(hc["figure"], **c["figure"])
    raw, big, k = human.shape(hc)
    w = body.weights()
    v, J, _ = body.drop_arms(big(raw) * k, w, c.get("slope", 0))
    v = throat(v, J["neck"])
    reg = body.regions()
    whole = body.Surf(body.F[reg["skin"]], body.FT[reg["skin"]], 0)
    if hc.get("minor"):                               # 未成年人不出身子：只留露在衣服外头的脖子、手、小臂、小腿
        d = np.array(body.ORDER)[np.argmax(w[body.F[reg["skin"]]].sum(1), 1)]
        reg["skin"] = reg["skin"][[n.split("_")[0] in human.SHOWN for n in d]]
    S = body.Surf(body.F[reg["skin"]], body.FT[reg["skin"]], 0)
    bp, bn, bt = S.at(v), S.normals(v), S.t.copy()
    bw = S.weights(w)
    # ---- 头 ----
    parts, at, names = head.load(c["base"])
    face = head.Face(parts, c["face"])
    at["eye_x"], at["mouth_y"] = face.eye[0], face.mouth[1]
    lips = head.shut(parts["face"])
    keys = head.keys(parts, names, at, c["base"])
    for u in keys:                                    # 不张嘴的表情，上下唇一起走，不然一撇嘴就露牙
        if u[:9] in ("mouthSmil", "mouthFrow", "mouthLeft", "mouthRigh", "mouthSmir", "mouthHe"):
            for q in lips:
                keys[u]["face"][q] = keys[u]["face"][q].mean(0)
    for u, k_ in c.get("rest", {}).items():           # 平常的嘴角：带一点笑，两边不一样高
        for n, q in parts.items():
            q.v = q.v + keys[u][n] * k_
        if u.startswith("eyeHappy"):                  # 平常就眯着笑的人：眨眼、笑眼从眯着的地方接着走，不会合过头
            for n in parts:
                keys["eyeBlink" + u[8:]][n] = keys["eyeBlink" + u[8:]][n] - keys[u][n] * k_
                for w_ in "eyeSquint", "eyeHappy":
                    keys[w_ + u[8:]][n] = keys[w_ + u[8:]][n] * (1 - k_)
    order = list(keys)
    open_ = head.Face(parts, dict(c["face"], eye_h=max(c["face"].get("eye_h", 1), .92), eye_low=max(c["face"].get("eye_low", 1), .85), droop=0, tilt=max(c["face"].get("tilt", 0), 0)))
    arc = [i for i, u in enumerate(order) if u.startswith("eyeHappy")] if c["face"].get("eye_h", 1) < .8 else []
    for n, q in parts.items():
        q.m = np.stack([keys[u][n] for u in order])
        w_ = getattr(q, "weld", None)
        q = (q.warp(lambda a: face(a, True)) if n == "iris" else q.warp(face, open_, arc)).finer()
        parts[n] = q
    f = parts["face"]
    tall = f.v[:, 1].max() - f.v[f.tag == 0][:, 1].min()
    s = c["tall"] / c["heads"] / tall
    # 对上去：头顶到身高，脖子的中心对准身子的脖子
    ring = f.v[(f.tag == 3) & (f.v[:, 1] < f.v[f.tag == 3][:, 1].min() + .035)]
    cut = J["neck"][1] + .022                         # 身子的皮留到这么高
    band = bp[(np.abs(bp[:, 1] - cut) < .010) & (np.abs(bp[:, 0]) < .06)]
    move = np.array([0, c["tall"] - f.v[:, 1].max() * s, (band[:, 2].min() + band[:, 2].max()) / 2 - (ring[:, 2].min() + ring[:, 2].max()) / 2 * s + c.get("neck_z", 0)])
    for q in parts.values():
        q.v, q.m = q.v * s + move, q.m * s
    J = dict(J)
    J["head"] = at["head"] * s + move
    for e in "_l", "_r":
        J["eye" + e] = face(at["eye" + e][None] * 1.0)[0] * s + move
    chin = f.v[f.tag == 0][:, 1].min()
    # 脖子往下贴到身子上：离底边越近越贴，最后一圈就躺在身子的皮里
    on = np.where(f.tag == 3)[0]
    front = f.v[on][:, 2].max()
    ww = np.unique((f.v * 20000).round().astype(int), axis=0, return_inverse=True)[1].reshape(-1)   # 贴图接缝两边是同一个点，不算底边
    ed = np.sort(np.concatenate([ww[f.t[:, [0, 1]]], ww[f.t[:, [1, 2]]], ww[f.t[:, [2, 0]]]]), 1)
    ed, cnt = np.unique(ed, axis=0, return_counts=True)
    hem = np.where(np.isin(ww, ed[cnt == 1]))[0]
    hem = hem[(f.tag[hem] == 3)]
    hem = hem[np.linalg.norm(f.v[hem][:, None] - f.v[f.tag != 3][None], axis=2).min(1) > .002]   # 和下巴、后脑相接的那圈不算
    from scipy.spatial import cKDTree
    d = cKDTree(f.v[hem]).query(f.v[on])[0]
    q, tri, bary = nearest(f.v[on], bp, bt)
    g = (1 - soft(.003, .030, d)) * soft(0, .016, cKDTree(f.v[f.tag != 3]).query(f.v[on])[0])   # 挨着下巴、后脑的那圈不动，不然裂开
    nn = (bn[bt[tri]] * bary[:, :, None]).sum(1)
    f.v[on] += (q + nn * (.0004 - .0012 * (d < 1e-6))[:, None] - f.v[on]) * g[:, None]
    f.n[on] = f.n[on] * (1 - g[:, None]) + nn * g[:, None]
    # 脖子的明暗按圆柱算：真脖子的筋一条条切出来的影子是碎的。身子露在领口里的那一截也一样，两块皮接得上
    axis = (band[:, 2].min() + band[:, 2].max()) / 2

    def tube(p, n):
        r_ = np.stack([p[:, 0], np.full(len(p), .004), p[:, 2] - axis], 1)
        r_ /= np.linalg.norm(r_, axis=1, keepdims=True)
        k_ = (soft(J["neck"][1] - .035, J["neck"][1] + .005, p[:, 1]) * soft(.085, .060, np.abs(p[:, 0])))[:, None]
        n = n * (1 - k_) + r_ * k_
        return n / np.linalg.norm(n, axis=1, keepdims=True)
    f.n[on], bn = tube(f.v[on], f.n[on]), tube(bp, bn)
    f.n /= np.linalg.norm(f.n, axis=1, keepdims=True)
    # 身子的脖子被头这边盖住的一截去掉：绕着脖子一圈，比底边高出十二毫米的都算
    mid = f.v[hem].mean(0)
    ang = lambda p: np.arctan2(p[:, 0] - mid[0], p[:, 2] - mid[2])
    o = np.argsort(ang(f.v[hem]))
    ha, hy = ang(f.v[hem])[o], f.v[hem][o, 1]
    c3 = bp[bt]
    line = np.interp(ang(c3.reshape(-1, 3)), np.r_[ha - 2 * np.pi, ha, ha + 2 * np.pi], np.r_[hy, hy, hy]).reshape(-1, 3)
    gone = (c3[:, :, 1] > line + .016).all(1) & (np.abs(c3[:, :, 0]).max(1) < .10)
    up = np.interp(ang(bp), np.r_[ha - 2 * np.pi, ha, ha + 2 * np.pi], np.r_[hy, hy, hy])   # 留着的那一圈往里缩，藏到头的脖子里头，不然三角大的地方会支出尖来
    sink = .008 * soft(.000, .012, bp[:, 1] - up) * (np.abs(bp[:, 0]) < .10)
    r_ = np.stack([bp[:, 0], np.zeros(len(bp)), bp[:, 2] - axis], 1)
    bp = bp - r_ / np.maximum(np.linalg.norm(r_, axis=1, keepdims=True), 1e-6) * sink[:, None]
    bt[gone] = 0                                      # 压成一点，不删：衣服那边的 hide.json 按三角的号认皮肤，次序不能动
    keep = np.ones(len(bt), bool)
    if wear and os.path.exists(os.path.join(wear, name + "_hide.json")):
        h = np.array(json.load(open(os.path.join(wear, name + "_hide.json"))), int)
        m = np.ones(len(bt), bool)
        m[h] = False
        keep = m
        for _ in range(c.get("nape", 1)):             # 领口里头多留几圈脖子：立领开口低的，仰头、歪头时才不露空
            edge = np.zeros(len(bp), bool)
            edge[bt[keep]] = True
            keep = keep | (edge[bt].any(1) & (np.linalg.norm(bp[bt].mean(1) - J["neck"], axis=1) < .12))
    bt = bt[keep & ~gone] if wear else bt
    use, bt = np.unique(bt, return_inverse=True)
    bt = bt.reshape(-1, 3)
    # ---- 蒙皮 ----
    ih, ik = body.ORDER.index("head"), body.ORDER.index("neck")
    W = np.zeros((len(f.v), len(body.ORDER)))
    r = np.ones(len(f.v))                             # 下巴底下跟着头走，往下五厘米慢慢交给脖子：低头时不折、不穿
    r[on] = 1 - soft(.002, .052, cKDTree(f.v[f.tag != 3]).query(f.v[on])[0])
    W[:, ih], W[:, ik] = r, 1 - r
    wb = (bw[S.t[tri]] * bary[:, :, None]).sum(1)
    W[on] = W[on] * (1 - g[:, None]) + wb * g[:, None]
    meshes = []

    def add(n, q, W, uv2=None, col=None):
        j, x = human.top4(W)
        m = dict(v=q.v, n=q.n, t=q.t, uv=q.uv, uv2=np.zeros((len(q.v), 2)) if uv2 is None else uv2, j=j, w=x)
        if col is not None:
            m["col"] = col
        mor = {u: (q.m[i], np.zeros_like(q.v)) for i, u in enumerate(order) if np.abs(q.m[i]).max() > 5e-5}
        if mor:
            m["morph"] = mor
        meshes.append((n, m))

    def rigid(n, *b):
        W = np.zeros((n, len(body.ORDER)))
        W[:, [body.ORDER.index(x) for x in b]] = 1
        return W
    H = strands(hair, J["head"], s, 0) if hair else None
    over = (H[0], H[4]) if H else None
    if wear and os.path.exists(os.path.join(wear, name + "_wear.glb")):
        over = worn(os.path.join(wear, name + "_wear.glb"), J["head"])
    pack = draw.paint(name, c, parts, dict(hair=over, s=s, move=move, chin=chin, eye=face.eye * s + move, lips=np.array([q[0] for q in lips]), order=order), out, size)
    f.uv[f.tag > 1] = 0
    f.uv[on, 0] = shaded(f.v[on], chin, front)
    fold = np.zeros(len(f.v))                         # 下巴和脖子的夹角不描线
    fold[on] = np.maximum(soft(.030, .012, cKDTree(f.v[f.tag != 3]).query(f.v[on])[0]), soft(.030, .015, d))   # 和身子相接的那圈也不描
    fold[f.tag != 3] = soft(.012, .004, cKDTree(f.v[on]).query(f.v[f.tag != 3])[0])
    pack["head_uv2"][:, 1] = fold
    add("head", f, W, pack["head_uv2"], pack.get("head_col"))
    e = parts["iris"]
    We = rigid(len(e.v), "eye_l")
    We[e.v[:, 0] < 0] = 0
    We[e.v[:, 0] < 0, body.ORDER.index("eye_r")] = 1
    add("iris", e, We, pack["iris_uv2"])
    for n in "white", "line", "lash", "brow", "mouth":
        add(n, parts[n], rigid(len(parts[n].v), "head"), pack.get(n + "_uv2"))
    j, x = human.top4(bw[use])
    meshes.append(("skin", dict(v=bp[use], n=bn[use], t=bt, uv=np.stack([shaded(bp[use], chin, front) * (np.abs(bp[use][:, 0]) < .09), np.zeros(len(use))], 1), uv2=np.stack([np.zeros(len(use)), soft(.030, .015, cKDTree(f.v[hem]).query(bp[use])[0])], 1), j=j, w=x)))
    if H:
        j, x = human.top4(rigid(len(H[0]), "head"))
        meshes.append(("locks", dict(v=H[0], n=H[1], uv=H[2], uv2=H[3], t=H[4], j=j, w=x)))
    if form:                                          # 衣架：给 dress.py 量体用的整个身子，不出图、不进仓库
        fv, fw = whole.at(v), whole.weights(w)
        np.savez_compressed(os.path.join(form, name + ".npz"), v=np.vstack([fv, f.v]), n=np.vstack([whole.normals(v), f.n]), t=np.vstack([whole.t, f.t + len(fv)]), w=np.vstack([fw, W]), order=np.array(body.ORDER), J=np.array([J[n] for n in body.ORDER]))
    bones = []
    for n in body.ORDER:
        X = np.eye(4)
        X[:3, 3] = J[n]
        bones.append((n, body.ORDER.index(body.PARENT[n]) if body.PARENT[n] else -1, J[n], X))
    glb.write(os.path.join(out, name + ".glb"), bones, meshes, {})
    # ---- 账 ----
    dd = lambda a, b_: float(np.linalg.norm(J[a] - J[b_]))
    girl = hc["sex"] == "female"
    top = c["tall"]
    spec = dict(height=float(top), hr=float(top - J["head"][1]) * 0.5, head_c=[0.0, float((top - J["head"][1]) * 0.45), 0.01], hip_y=float(J["hips"][1]), torso=float(J["sh_l"][1] - J["hips"][1]), shoulder_y=float(J["sh_l"][1]),
                sh_half=float(J["sh_l"][0]) + 0.045, hip_half=float(J["th_l"][0]) / 0.52, waist=0.12 if girl else 0.14, thigh=dd("th_l", "kn_l"), shin=dd("kn_l", "an_l"), ankle=float(J["an_l"][1]), foot=0.23 if girl else 0.26,
                upper=dd("sh_l", "el_l"), fore=dd("el_l", "hand_l"), hand=dd("hand_l", "middle2_l") * 1.45, arm_r=0.04, leg_r=0.065, depth=0.66, neck=dd("neck", "head"))
    # 眼皮的账（muscles3d.gd）：眨眼键推到 1 正好合上；虹膜是一片，转角是真人的一半
    lid = dict(gap=.011, shut=1.0, down=.0, squint=.35, cheek=.17, up=.0, wide=.12, grin=.0115)
    meta = dict(human=True, anime=True, spec=spec, joints={n: [round(float(x), 6) for x in (J[n] - J[body.PARENT[n]] if body.PARENT[n] else J[n])] for n in body.ORDER},
                eye_r=.030, lid=lid, look=pack["look"], pal={})
    json.dump(meta, open(os.path.join(out, name + ".json"), "w"), ensure_ascii=False, separators=(",", ":"))
    print("%s 头身 %.2f 颏高 %.3f 比例 %.3f %s %.1f 秒" % (name, c["heads"], chin, s, {n: len(m["t"]) for n, m in meshes}, time.time() - t0), flush=True)


def publish(name, out, wear, side=2048):
    side = 1024 if name.startswith("folk") else side                       # 街坊离得远
    """头发衣服和身子放到一处，贴图转 webp。眼线、遮罩是数据，不能有损。"""
    import shutil
    for q in "skin", "mask", "iris", "ink":
        p = os.path.join(out, "%s_%s.png" % (name, q))
        Image.open(p).save(p[:-3] + "webp", exact=True, method=4, **(dict(lossless=True) if q in ("mask", "ink") else dict(quality=95)))
        os.remove(p)
    if not name.startswith("folk"):                                        # 主角一辈子一双眼睛，五个岁数用同一张，别存五份
        os.replace(os.path.join(out, name + "_iris.webp"), os.path.join(out, name.split("_")[0] + "_iris.webp"))
    im = Image.open(os.path.join(wear, name + "_cloth.png"))
    if im.width > side:
        im = Image.merge(im.mode, [b.resize((side, side), Image.LANCZOS) for b in im.split()])   # 四个通道各管一样，不能按透明度混着缩
    im.save(os.path.join(out, name + "_cloth.webp"), quality=93, method=4, exact=True)
    shutil.copy(os.path.join(wear, name + "_wear.glb"), out)
    shutil.copy(os.path.join(wear, "hair_cards.png"), out)
    p = os.path.join(out, "wear.json")                                     # 只换这个人的颜色，别人的可能还没定稿
    have = json.load(open(p)) if os.path.exists(p) else {}
    have[name] = json.load(open(os.path.join(wear, "wear.json")))[name]
    json.dump(have, open(p, "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    args = sys.argv[1:]
    game = "--game" in args
    args = [a for a in args if a != "--game"]
    opt = {"--out": OUT, "--wear": "", "--size": "2048", "--hair": "", "--form": ""}
    for q in list(opt):
        if q in args:
            i = args.index(q)
            opt[q] = args[i + 1]
            del args[i:i + 2]
    os.makedirs(opt["--out"], exist_ok=True)
    for nm in args or list(cast.CAST):
        make(nm, opt["--out"], opt["--wear"], int(opt["--size"]), os.path.join(opt["--hair"], "hair_%s.npz" % cast.CAST[nm]["locks"]) if opt["--hair"] else None, opt["--form"])
        if game:
            publish(nm, opt["--out"], opt["--wear"])
