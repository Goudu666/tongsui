#!/usr/bin/env python3
"""真人站着、坐着干活时身子的那点动静，从动作捕捉里抽出来，给人物垫底。

    python3 tools/art/life/bake.py 放 cmu-mocap 的目录

三份东西：
1. life.json，身子的底子。抽的不是姿势，是「离开平常那个姿势多少」：胯往哪边挪、胯和胸和头各歪了几度。姿势还是我们自己摆的，这一层加在上头（life3d.gd）。
2. steps.json，整段的舞步。胯、胸、头、两只手、两只脚全抽，折成腿长、臂长的几分之几，按各人的身量重新摆（steps3d.gd）。
3. strokes.json，划水：蛙泳、自由泳、仰泳。人是趴着、躺着的，先把整个人扶直了再抽（头朝上、肚子朝前），用的时候再放平（swim3d.gd）。
出处和许可见同目录的 README.md。
"""
import base64
import json
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, filtfilt

RATE = 15          # 存成一秒几格：身子的动静慢，三赫兹半以上的不要
TOP = 3.5
HEIGHT = 1.70      # 真人统一折成这么高，用的时候按各人的身高乘回去
# 名字: [哪一段, 从第几秒到第几秒]
TAKES = {
    "wait": ["40_10", 1.0, 48.0],         # 等公共汽车
    "wait2": ["137_28", 1.0, 30.0],       # 等人，寻常人
    "lady": ["137_23", 1.0, 37.0],        # 等人，端着点的女人
    "gangly": ["137_19", 1.0, 43.0],      # 等人，手脚没处放的半大小子
    "old": ["137_32", 1.0, 41.0],         # 等人，老人
    "busy": ["80_69", 1.0, 35.0],         # 站着刷漆：手上有活
    "keys": ["80_70", 0.5, 14.5],         # 弹琴
    "tell": ["19_08", 0.5, 17.0],         # 站着跟人说话，比划
}
PARTS = ["x", "z", "hips_x", "hips_y", "hips_z", "chest_x", "chest_y", "chest_z", "head_x", "head_y", "head_z"]
SOFT = {"x": 0.050, "z": 0.030, "hips": 0.14, "chest": 0.20, "head": 0.30}     # 收在这么多以里：脚是踩死的，胯挪不了真人倒脚时那么远


# 整段的舞步：[哪一段, 在哪几秒里头找接得上的头尾, 一圈最少几秒]
STEPS = {
    "twist": ["141_12", 0.9, 4.6, 1.6],
    "charleston": ["93_08", 0.1, 4.6, 2.0],
    "kick": ["93_03", 0.1, 3.6, 1.6],
    "groove": ["111_05", 2.6, 7.5, 1.8],
    "chicken": ["143_34", 0.2, 6.4, 3.0],
}
STEP_RATE = 30
STEP_TOP = 8.0          # 跳舞的手脚快，留到八赫兹
STEP_PARTS = ["x", "y", "z"] + ["%s_%s" % (a, b) for a in ("hips", "chest", "head") for b in "xyz"] + [
    "%s_%s_%s" % (a, s, b) for s in "lr" for a, n in (("hand", "xyz"), ("fingers", "xyz"), ("palm", "xyz"), ("elbow", "xyz"), ("foot", "xyz"), ("toe", "py")) for b in n]

# 划水：[哪一段, 在哪几秒里头找接得上的头尾, 一圈最少几秒, 肚子朝下 -1、朝上 1, 两边是不是一样]
STROKES = {
    "frog": ["126_05", 0.5, 12.5, 3.2, -1, True],
    "crawl": ["125_06", 5.0, 40.0, 3.2, -1],
    "back": ["126_02", 0.5, 14.0, 4.8, 1],
}


def turn(axis, a):
    c, s, o, i = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    m = {"X": [[i, o, o], [o, c, -s], [o, s, c]], "Y": [[c, o, s], [o, i, o], [-s, o, c]], "Z": [[c, -s, o], [s, c, o], [o, o, i]]}[axis]
    return np.moveaxis(np.array(m), -1, 0)


def read(path):
    """BVH：每个关节的位置和朝向（世界坐标）。第一格是 T 字站，朝向都从它算起。"""
    lines = path.read_text().split("\n")
    names, parent, offset, channels, stack = [], [], [], [], []
    at, end = 0, False
    while not lines[at].startswith("MOTION"):
        w = lines[at].split()
        at += 1
        if not w:
            continue
        if w[0] in ("ROOT", "JOINT"):
            parent.append(stack[-1] if stack else -1)
            names.append(w[1])
            stack.append(len(names) - 1)
            offset.append(None)
            channels.append([])
        elif w[0] == "End":
            end = True
            stack.append(-9)
        elif w[0] == "}":
            stack.pop()
            end = False
        elif w[0] == "OFFSET" and not end:
            offset[stack[-1]] = np.array([float(v) for v in w[1:]])
        elif w[0] == "CHANNELS":
            channels[stack[-1]] = w[2:]
    rate = 1.0 / float(lines[at + 2].split()[2])
    data = np.array([[float(v) for v in r.split()] for r in lines[at + 3:] if r.strip()])
    pos, rot, col = {}, {}, 0
    for i, name in enumerate(names):
        t = np.tile(offset[i], (len(data), 1))
        r = np.tile(np.eye(3), (len(data), 1, 1))
        for c in channels[i]:
            v = data[:, col]
            col += 1
            if c.endswith("position"):
                t[:, "XYZ".index(c[0])] = v
            else:
                r = r @ turn(c[0], np.radians(v))
        if parent[i] < 0:
            pos[name], rot[name] = t, r
        else:
            up = names[parent[i]]
            pos[name] = pos[up] + np.einsum("nij,nj->ni", rot[up], t)
            rot[name] = rot[up] @ r
    return pos, {n: r @ r[0].T for n, r in rot.items()}, rate


def euler(r):
    """Godot 的 Basis.from_euler 次序（YXZ）。"""
    return np.stack([np.arcsin(np.clip(-r[:, 1, 2], -1, 1)), np.unwrap(np.arctan2(r[:, 0, 2], r[:, 2, 2])), np.unwrap(np.arctan2(r[:, 1, 0], r[:, 1, 1]))], 1)


def take(root, clip, start, stop):
    pos, rot, rate = read(next(root.glob("data/*/%s.bvh" % clip)))
    size = lambda a, b: np.median(np.linalg.norm(pos[a][1:] - pos[b][1:], axis=1))
    leg = size("LeftUpLeg", "LeftLeg") + size("LeftLeg", "LeftFoot") + size("Hips", "Neck1")
    scale = HEIGHT * 0.747 / leg                        # 腿加躯干占身高的七成半
    cut = slice(1, None)
    b, a = butter(3, TOP / (rate / 2))
    smooth = lambda v: filtfilt(b, a, v, axis=0)
    hips = rot["Hips"][cut]
    face = euler(hips)[:, 1]
    slow = lambda v, secs: uniform_filter1d(v, int(secs * rate) | 1, axis=0, mode="nearest")
    ahead = slow(face, 4.0)
    away = pos["Hips"][cut] * scale
    away = away - slow(away, 6.0)
    side = away[:, 0] * np.cos(ahead) - away[:, 2] * np.sin(ahead)
    fore = away[:, 0] * np.sin(ahead) + away[:, 2] * np.cos(ahead)
    own = euler(turn("Y", -ahead) @ hips)
    chest = euler(np.swapaxes(hips, 1, 2) @ rot["Spine1"][cut])
    head = euler(np.swapaxes(rot["Spine1"][cut], 1, 2) @ rot["Head"][cut])
    rows = np.column_stack([side, fore, own, chest, head])
    rows[:, 2:] -= slow(rows[:, 2:], 9.0)
    rows = smooth(rows)[int(start * rate):int(stop * rate)][::int(round(rate / RATE))]
    for i, n in enumerate(PARTS):
        most = SOFT[n.split("_")[0]]
        rows[:, i] *= min(1.0, most / (2.2 * rows[:, i].std()))      # 先整个缩小，再压掉冒尖的：光压尖会压成一顿一顿的方块
        rows[:, i] = most * np.tanh(rows[:, i] / most)
    # 头尾接上：末了一秒半慢慢换成开头前面的那一段
    n = int(1.5 * RATE)
    w = (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n)))[:, None]
    body = rows[n:].copy()
    body[-n:] = body[-n:] * (1 - w) + rows[:n] * w
    return body - body.mean(0)


def step(root, clip, start, stop, least, where=False):
    pos, rot, rate = read(next(root.glob("data/*/%s.bvh" % clip)))
    rest = {n: v[0] for n, v in pos.items()}           # 第一格是 T 字站，拿它当尺子
    cut = slice(1, None)
    b, a = butter(3, STEP_TOP / (rate / 2))
    smooth = lambda v: filtfilt(b, a, v, axis=0)
    size = lambda p, q: np.linalg.norm(rest[p] - rest[q])
    leg = size("LeftUpLeg", "LeftLeg") + size("LeftLeg", "LeftFoot")
    arm = size("LeftArm", "LeftForeArm") + size("LeftForeArm", "LeftHand")
    face = np.median(euler(rot["Hips"][cut])[int(start * rate):int(stop * rate), 1])
    back = turn("Y", np.array([-face]))[0]
    P = {n: smooth(pos[n][cut]) @ back.T for n in pos}
    R = {n: back @ rot[n][cut] for n in ("Hips", "Spine1", "Head", "LeftHand", "RightHand")}
    # 地面跟着走：标记点会漂，一直用一个高度，后半段就是飘着跳的。半秒里头总有一只脚着着地
    low = np.min([P[s + j][:, 1] - rest[s + j][1] for s in ("Left", "Right") for j in ("Foot", "ToeBase")], axis=0)
    half = int(0.30 * rate)
    low = np.array([low[max(0, i - half):i + half + 1].min() for i in range(len(low))])
    floor = uniform_filter1d(low, half * 2 + 1, mode="nearest") + (rest["LeftFoot"][1] + rest["RightFoot"][1]) * 0.5
    mid = (P["LeftFoot"] + P["RightFoot"]) * 0.5
    slow = uniform_filter1d(mid, int(2.5 * rate) | 1, axis=0, mode="nearest")
    slow[:, 1] = floor
    hips = (P["LeftUpLeg"] + P["RightUpLeg"]) * 0.5
    col = [(hips - slow) / leg]
    col += [euler(R["Hips"]), euler(np.swapaxes(R["Hips"], 1, 2) @ R["Spine1"]), euler(np.swapaxes(R["Spine1"], 1, 2) @ R["Head"])]
    for side in ("Left", "Right"):
        # 手从肩膀算起，跟着胸口走；手指、手心、胳膊肘朝哪儿跟着人的正面走
        reach = np.einsum("nji,nj->ni", R["Spine1"], P[side + "Hand"] - P[side + "Arm"]) / arm
        ahead = 1.0 if side == "Left" else -1.0
        fingers = np.einsum("nij,j->ni", R[side + "Hand"], np.array([ahead, 0, 0]))
        palm = np.einsum("nij,j->ni", R[side + "Hand"], np.array([0, -1.0, 0]))
        elbow = P[side + "ForeArm"] - (P[side + "Arm"] + P[side + "Hand"]) * 0.5
        elbow = elbow / np.maximum(np.linalg.norm(elbow, axis=1, keepdims=True), 0.04 * arm)
        foot = (P[side + "Foot"] - slow) / leg
        d = P[side + "ToeBase"] - P[side + "Foot"]
        flat = rest[side + "ToeBase"] - rest[side + "Foot"]
        pitch = np.arctan2(-d[:, 1], np.hypot(d[:, 0], d[:, 2])) - np.arctan2(-flat[1], np.hypot(flat[0], flat[2]))
        col += [reach, fingers, palm, elbow, foot, pitch[:, None], np.unwrap(np.arctan2(d[:, 0], d[:, 2]))[:, None]]
    rows = np.column_stack(col)
    rows[:, 12:] = smooth(rows[:, 12:])
    rows = rows[int(start * rate):int(stop * rate)][::int(round(rate / STEP_RATE))]
    body, i, j = ring(rows, least, clip, start)
    return (start + i / STEP_RATE, j - i) if where else body          # 量的时候要知道这一圈从第几秒起、几格


def ring(rows, least, clip, start):
    """找头尾最接得上的一圈：姿势像，动的方向也像。"""
    now = np.column_stack([rows, np.gradient(rows, 1 / STEP_RATE, axis=0) * 0.12])
    n, wide = int(least * STEP_RATE), int(0.25 * STEP_RATE)
    best = min((np.square(now[i:i + wide] - now[j:j + wide]).mean(), i, j) for i in range(len(rows) - n - wide) for j in range(i + n, len(rows) - wide))
    _, i, j = best
    w = (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, wide)))[:, None]
    body = rows[i:j].copy()
    body[:wide] = rows[j:j + wide] * (1 - w) + rows[i:i + wide] * w
    print("%-11s %-7s 接口差 %.4f  %.2f 到 %.2f 秒" % ("", clip, best[0], start + i / STEP_RATE, start + j / STEP_RATE))
    return body, i, j


def stroke(root, clip, start, stop, least, belly, both=False):
    """一圈划水。竖着的人的坐标：x 左手边，y 往头，z 往前（趴着时就是往水底）。手从肩膀算，脚从髋关节算。"""
    pos, rot, rate = read(next(root.glob("**/%s.bvh" % clip)))
    rest = {n: v[0] for n, v in pos.items()}
    cut = slice(1, None)
    b, a = butter(3, STEP_TOP / (rate / 2))
    smooth = lambda v: filtfilt(b, a, v, axis=0)
    size = lambda p, q: np.linalg.norm(rest[p] - rest[q])
    leg = size("LeftUpLeg", "LeftLeg") + size("LeftLeg", "LeftFoot")
    arm = size("LeftArm", "LeftForeArm") + size("LeftForeArm", "LeftHand")
    y = np.median((pos["Neck1"] - pos["Hips"])[cut][int(start * rate):int(stop * rate)], axis=0) * [1, 0, 1]
    y /= np.linalg.norm(y)
    z = np.array([0.0, belly, 0.0])
    M = np.stack([np.cross(y, z), y, z])
    P = {n: smooth(v[cut] @ M.T) for n, v in pos.items()}
    R = {n: M @ rot[n][cut] for n in ("Hips", "Spine1", "Head", "LeftHand", "RightHand")}
    hips = (P["LeftUpLeg"] + P["RightUpLeg"]) * 0.5
    away = (hips - uniform_filter1d(hips, int(3.0 * rate) | 1, axis=0, mode="nearest")) / leg
    col = [away, euler(R["Hips"]), euler(np.swapaxes(R["Hips"], 1, 2) @ R["Spine1"]), euler(np.swapaxes(R["Spine1"], 1, 2) @ R["Head"])]
    unit = lambda v, least=1e-6: v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), least)
    for side in ("Left", "Right"):
        ahead = 1.0 if side == "Left" else -1.0
        own = lambda v: np.einsum("nji,nj->ni", R["Spine1"], v)          # 手的事全跟着胸口走：身子一滚，胳膊带着滚
        col += [own(P[side + "Hand"] - P[side + "Arm"]) / arm, own(np.einsum("nij,j->ni", R[side + "Hand"], np.array([ahead, 0, 0]))),
                own(np.einsum("nij,j->ni", R[side + "Hand"], np.array([0, -1.0, 0]))),
                own(unit(P[side + "ForeArm"] - (P[side + "Arm"] + P[side + "Hand"]) * 0.5, 0.04 * arm)),
                np.einsum("nji,nj->ni", R["Hips"], P[side + "Foot"] - P[side + "UpLeg"]) / leg]
        d = np.einsum("nji,nj->ni", R["Hips"], P[side + "ToeBase"] - P[side + "Foot"])
        flat = rest[side + "ToeBase"] - rest[side + "Foot"]
        col += [(np.arctan2(-d[:, 1], d[:, 2]) - np.arctan2(-flat[1], np.hypot(flat[0], flat[2])))[:, None], np.arctan2(d[:, 0], np.maximum(np.abs(d[:, 2]), 0.6 * np.linalg.norm(d, axis=1)))[:, None]]
    rows = np.column_stack(col)
    rows[:, 3:] = smooth(rows[:, 3:])
    body = ring(rows[int(start * rate):int(stop * rate)][::int(round(rate / STEP_RATE))], least, clip, start)[0]
    body[:, 4] -= body[:, 4].mean()              # 人没有正好顺着那条线趴
    if belly > 0:                                 # 仰泳是躺在架子上录的，屁股往下坐、腿耷拉着：水里人是漂平的，把这个平常的弯收回来，只留动静
        sag = np.arctan2(body[:, [26, 43]].mean(), -body[:, [25, 42]].mean()) * 0.80
        for k in (24, 41):
            y, z = body[:, k + 1].copy(), body[:, k + 2].copy()
            body[:, k + 1], body[:, k + 2] = y * np.cos(sag) - z * np.sin(sag), y * np.sin(sag) + z * np.cos(sag)
        body[:, 3] -= body[:, 3].mean() * 0.85
        body[:, 6] -= body[:, 6].mean() * 0.75
    if both:                                      # 蛙泳两边一样：左边和右边照镜子取平均，标记点歪的那点就没了
        far = body[:, 29:46] * np.array([-1, 1, 1] * 5 + [1, -1])
        near = (body[:, 12:29] + far) * 0.5
        body[:, 12:29], body[:, 29:46] = near, near * np.array([-1, 1, 1] * 5 + [1, -1])
        body[:, [0, 4, 5, 7, 8, 10, 11]] = 0.0
    return body


def pack(clip, rows):
    top = np.abs(rows).max(0) + 1e-9
    return {"clip": clip, "n": len(rows), "top": [round(float(v), 5) for v in top], "data": base64.b64encode(np.round(rows / top * 127).astype(np.int8).tobytes()).decode()}


def save(name, out):
    to = Path(__file__).resolve().parents[3] / "client/art3d/humans" / name
    to.write_text(json.dumps(out, separators=(",", ":")) + "\n")
    print(to, to.stat().st_size, "字节")


def main():
    root = Path(sys.argv[1])
    out = {"rate": RATE, "height": HEIGHT, "parts": PARTS, "takes": {}}
    for name, (clip, start, stop) in TAKES.items():
        rows = take(root, clip, start, stop)
        out["takes"][name] = pack(clip, rows)
        print("%-7s %-7s %3d 格  " % (name, clip, len(rows)) + " ".join("%s %.3f" % (p, v) for p, v in zip(PARTS, rows.std(0))))
    save("life.json", out)
    out = {"rate": STEP_RATE, "parts": STEP_PARTS, "takes": {}}
    for name, (clip, start, stop, least) in STEPS.items():
        out["takes"][name] = pack(clip, step(root, clip, start, stop, least))
    save("steps.json", out)
    out = {"rate": STEP_RATE, "parts": STEP_PARTS, "takes": {}}
    for name, one in STROKES.items():
        out["takes"][name] = pack(one[0], stroke(root, *one))
    save("strokes.json", out)


if __name__ == "__main__":
    main()
