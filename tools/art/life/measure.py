#!/usr/bin/env python3
"""真人和我们的人物用一把尺子量：站着、忙着、走路、跳舞。

    godot --headless --path client -s res://../tools/shots/joints.gd -- --out=/tmp/joints qing:young:idle:60 mei:young:keys:60:0.5
    python3 tools/art/life/measure.py 放 cmu-mocap 的目录 /tmp/joints

都折成一米七高、一秒三十格再量，每个数是什么意思写在 docs/MOTION.md「拿真人当尺子」。
"""
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, filtfilt, find_peaks

import bake

JOINTS = ["hips", "chest", "neck", "head", "sh_l", "el_l", "hand_l", "sh_r", "el_r", "hand_r", "th_l", "kn_l", "an_l", "ft_l", "th_r", "kn_r", "an_r", "ft_r"]
BONES = ["Hips", "Spine1", "Neck1", "Head"] + [s + b for s, bs in (("Left", ("Arm", "ForeArm", "Hand")), ("Right", ("Arm", "ForeArm", "Hand")), ("Left", ("UpLeg", "Leg", "Foot", "ToeBase")), ("Right", ("UpLeg", "Leg", "Foot", "ToeBase"))) for b in bs]
AT = {n: i for i, n in enumerate(JOINTS)}
FPS = 30
REAL_IDLE = {"等车": "40_10", "等人": "137_28", "等人，女": "137_23", "等人，半大小子": "137_19", "等人，老人": "137_32"}
REAL_WORK = {"弹琴": "80_70", "刷漆": "80_69", "比划着说话": "19_08"}
REAL_WALK = ["07_01", "07_02", "08_01", "35_01"]
DANCE = {"teen": ("twist", 1.0), "young": ("groove", 0.95), "childhood": ("chicken", 1.0)}       # 各个岁数头一段跳的是哪一圈（steps3d.gd 的 SET）
LIMBS = [("sh_l", "el_l"), ("el_l", "hand_l"), ("sh_r", "el_r"), ("el_r", "hand_r"), ("th_l", "kn_l"), ("kn_l", "an_l"), ("th_r", "kn_r"), ("kn_r", "an_r"), ("hips", "chest")]


def same(x, rate):
    """一样高、一样快、去掉八赫兹以上的抖。"""
    b, a = butter(4, 8 / (rate / 2))
    x = filtfilt(b, a, x, axis=0)[:: int(round(rate / FPS))]
    size = lambda p, q: np.median(np.linalg.norm(x[:, AT[p]] - x[:, AT[q]], axis=1))
    return x * (1.27 / (size("th_l", "kn_l") + size("kn_l", "an_l") + size("hips", "neck")))


def real(root, clip):
    pos, _, rate = bake.read(next(root.glob("data/*/%s.bvh" % clip)))
    return same(np.stack([pos[b][1:] for b in BONES], 1), rate)


def ours(path):
    return same(np.fromfile(path, "f4").astype(float).reshape(-1, len(JOINTS) * 3 + 3)[:, :-3].reshape(-1, len(JOINTS), 3), 60)


def speed(x, joint):
    return np.linalg.norm(np.gradient(x[:, AT[joint]], 1 / FPS, axis=0), axis=1) * 100


def still(x):
    """[几成时间像定住了, 胸口多快, 手多快]：头、胸、胯、两只手平均不到每秒三厘米算定住。"""
    each = [speed(x, j) for j in ("head", "chest", "hips", "hand_l", "hand_r")]
    return 100 * np.mean(np.mean(each, 0) < 3), np.median(each[1]), np.median((each[3] + each[4]) / 2)


def stride(x, travels):
    """[左右晃多少毫米, 肩膀转几度, 腰拧几度, 胯歪几度]：一步一步切开，每步量幅度再平均。"""
    hips = x[:, 0]
    if travels:
        go = hips[-1] - hips[0]
        ang = np.arctan2(go[0], go[2])
    else:
        ang = 0.0
    fore, left = np.array([np.sin(ang), 0, np.cos(ang)]), np.array([np.cos(ang), 0, -np.sin(ang)])
    step = (x[:, AT["an_l"]] - hips) @ fore
    peaks, _ = find_peaks(step, distance=20, prominence=0.15)
    cuts = [(a, b) for a, b in zip(peaks, peaks[1:]) if 24 <= b - a <= 60]
    if not cuts:
        return None
    swing = lambda v: np.mean([np.ptp(v[a:b]) for a, b in cuts])
    yaw = lambda v: np.degrees(np.arctan2(-(v @ fore), v @ left))
    legs, arms = x[:, AT["th_l"]] - x[:, AT["th_r"]], x[:, AT["sh_l"]] - x[:, AT["sh_r"]]
    side = hips @ left
    if travels:
        side = side - uniform_filter1d(side, 61, mode="nearest")
    return 1000 * swing(side), swing(yaw(arms)), swing(yaw(arms) - yaw(legs)), swing(np.degrees(np.arctan2(legs[:, 1], legs @ left)))


def follow(root, path, stage):
    """跳舞学得像不像：九节肢体的朝向，我们的和真人的差几度（把整个人转到同一个朝向再比）。"""
    name, pace = DANCE[stage]
    clip, start, stop, least = bake.STEPS[name]
    a, n = bake.step(root, clip, start, stop, least, where=True)
    pos, _, rate = bake.read(next(root.glob("data/*/%s.bvh" % clip)))
    truth = np.stack([pos[b][1:] for b in BONES], 1)
    mine = np.fromfile(path, "f4").astype(float).reshape(-1, len(JOINTS) * 3 + 3)[:, :-3].reshape(-1, len(JOINTS), 3)
    t = np.arange(0.8, n / bake.STEP_RATE / pace * 2, 1 / FPS)         # 头八百毫秒是从站着换过来的
    pick = truth[((a + (t * pace) % (n / bake.STEP_RATE)) * rate).astype(int)]
    way = lambda x: np.stack([x[:, AT[q]] - x[:, AT[p]] for p, q in LIMBS], 1)
    unit = lambda v: v / np.linalg.norm(v, axis=-1, keepdims=True)
    best = np.inf
    for lag in range(0, 8):                 # 弹簧慢几格，挑对得最齐的
        u, v = unit(way(pick)), unit(way(mine[(t * 60).astype(int) + lag]))
        for turn in np.radians(np.arange(-180, 180, 3)):
            best = min(best, np.degrees(np.arccos(np.clip(((v @ bake.turn("Y", np.array([turn]))[0].T) * u).sum(-1), -1, 1))).mean())
    return best


def main():
    root, mine = Path(sys.argv[1]), Path(sys.argv[2])
    files = sorted(mine.glob("*.f32"))
    print("%-24s %8s %10s %10s" % ("站着、忙着", "定住 %", "胸口 厘米/秒", "手 厘米/秒"))
    for name, clip in {**REAL_IDLE, **REAL_WORK}.items():
        print("真人 %-20s %8.0f %10.1f %10.1f" % ((name,) + still(real(root, clip))))
    for f in files:
        if not f.stem.endswith(("_walk", "_dance")):
            print("%-24s %8.0f %10.1f %10.1f" % ((f.stem,) + still(ours(f))))
    print("\n%-24s %8s %8s %8s %8s" % ("走路", "左右晃 毫米", "肩转 度", "腰拧 度", "胯歪 度"))
    for name, x, travels in [("真人 " + c, real(root, c), True) for c in REAL_WALK] + [(f.stem, ours(f), False) for f in files if f.stem.endswith("_walk")]:
        got = stride(x, travels)
        if got:
            print("%-24s %8.0f %8.1f %8.1f %8.1f" % ((name,) + got))
    for f in files:
        who, stage, act = f.stem.split("_")
        if act == "dance" and stage in DANCE:
            print("跳舞 %-20s 肢体朝向和真人差 %.1f 度" % (f.stem, follow(root, f, stage)))


if __name__ == "__main__":
    main()
