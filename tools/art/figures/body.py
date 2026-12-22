"""身子：按身高、头身比、胖瘦推出关节和体块。衣服都从这里的体块放大出来。

摆姿势：胳膊往外张 ARM 弧度、腿往外 LEG 弧度（腋下、裆里好捏），导出时骨头按这个角度绑，关节角为 0 就是垂手站直。
左边（l）是 +X，人朝 +Z。
"""
import numpy as np

from sdf import Loft, V, blob, cone, smax, smin, step

ARM = 0.62
LEG = 0.075


class Body:
    def __init__(s, height, hr, girl=False, kid=False, build=1.0, belly=0.0, hunch=0.0, legs=0.515, shoulder=1.0, hip=1.0):
        s.H, s.hr, s.girl, s.kid, s.build, s.hunch = height, hr, girl, kid, build, hunch
        H = height
        hr = s.hr = hr * (1.0 if kid else 1.06)     # 成年人七头身出头：镜头远，头小了看不清脸
        s.head_c = V(0, H - hr, hunch * 1.25 * H + 0.004)
        s.head_p = V(0, s.head_c[1] - hr * 0.80, s.head_c[2] - hr * 0.12)
        s.neck_len = (0.028 if kid else 0.034 if girl else 0.031) * H
        s.sh_y = s.head_c[1] - hr * 1.0 - s.neck_len
        s.neck_p = V(0, s.sh_y + 0.012 * H, hunch * 0.75 * H - 0.012 * H)
        s.hip_y = legs * H
        s.T = s.sh_y - s.hip_y
        s.spine_p = V(0, s.hip_y + 0.26 * s.T, 0)
        w = build
        s.sh_x = H * (0.083 if kid else 0.0775 if girl else 0.0885) * shoulder * (0.5 + 0.5 * w)
        s.chest = H * (0.078 if kid else 0.068 if girl else 0.0800) * w * (0.5 + 0.5 * shoulder)
        s.waist = H * (0.073 if kid else 0.054 if girl else 0.0665) * w
        s.hips = H * (0.076 if kid else 0.080 if girl else 0.0715) * w * hip
        s.depth = 0.80 if kid else 0.66
        s.belly = belly * H
        s.th_x = s.hips * 0.50
        s.ankle = 0.04 * H
        L = s.hip_y - s.ankle
        s.thigh, s.shin = L * 0.515, L * 0.485
        s.upper = H * (0.150 if kid else 0.166)
        s.fore = H * (0.128 if kid else 0.143)
        s.hand = H * (0.049 if kid else 0.049 if girl else 0.054)
        s.arm_r = H * (0.0225 if kid else 0.0170 if girl else 0.0205) * (0.6 + 0.4 * w)
        s.leg_r = H * (0.038 if kid else 0.0355 if girl else 0.0360) * (0.5 + 0.5 * w)
        s.foot = H * (0.140 if kid else 0.138 if girl else 0.150)
        s._joints()

    def _joints(s):
        ca, sa = np.cos(ARM), np.sin(ARM)
        cl, sl = np.cos(LEG), np.sin(LEG)
        s.chest_p = V(0, s.hip_y + 0.60 * s.T, s.hunch * 0.20 * s.H)
        s.J = {"root": V(0, 0, 0), "hips": V(0, s.hip_y, 0), "spine": s.spine_p, "chest": s.chest_p, "neck": s.neck_p, "head": s.head_p}
        s.sh_z = s.hunch * 0.45 * s.H - 0.004 * s.H
        h = s.hand
        for n, sg in (("l", 1), ("r", -1)):
            a = V(sg * sa, -ca, 0)
            sh = V(sg * s.sh_x, s.sh_y - 0.022 * s.H, s.sh_z)
            s.J["sh_" + n] = sh
            s.J["el_" + n] = sh + a * s.upper
            s.J["hand_" + n] = sh + a * (s.upper + s.fore)
            s.J["cl_" + n] = V(sg * 0.020 * s.H, s.sh_y - 0.014 * s.H, s.sh_z + 0.010 * s.H)
            s.J["sb_" + n] = sh
            s.J["eb_" + n] = s.J["el_" + n]
            w = s.J["hand_" + n]
            s.J["tw_" + n] = sh + a * (s.upper + s.fore * 0.55)
            into = V(-sg * ca, -sa, 0)          # 手心朝的那边
            for k, along, z, deep in (("fk", 0.92, -0.08, 0.0), ("fm", 1.42, -0.08, 0.03), ("fi", 0.90, 0.31, 0.0), ("fj", 1.38, 0.33, 0.03), ("ta", 0.18, 0.20, 0.06), ("tb", 0.60, 0.48, 0.12)):
                s.J[k + "_" + n] = w + a * along * h + V(0, 0, z * h) + into * deep * h
            g = V(sg * sl, -cl, 0)
            th = V(sg * s.th_x, s.hip_y, 0)
            s.J["th_" + n] = th
            s.J["kn_" + n] = th + g * s.thigh
            s.J["an_" + n] = th + g * (s.thigh + s.shin)
            s.J["hb_" + n] = th
            s.J["kb_" + n] = s.J["kn_" + n]
            s.J["ft_" + n] = s.J["an_" + n] + V(0, -s.ankle * 0.74, s.foot * 0.45)
        # cl 锁骨，tw 前臂拧，fi fj 食指，fk fm 另外三指，ta tb 拇指，ft 前脚掌；
        # sb eb hb kb 是半角骨：跟着肩、肘、胯、膝转一半，弯到底关节也不塌
        s.PARENT = {"root": None, "hips": "root", "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
        for n in "lr":
            s.PARENT.update({k + "_" + n: v if v in ("chest", "hips") else v + "_" + n for k, v in {
                "cl": "chest", "sh": "cl", "sb": "cl", "el": "sh", "eb": "sh", "tw": "el", "hand": "el", "fk": "hand", "fm": "fk", "fi": "hand", "fj": "fi",
                "ta": "hand", "tb": "ta", "th": "hips", "hb": "hips", "kn": "th", "kb": "th", "an": "kn", "ft": "an"}.items()})

    def bones(s):
        """[(名字, 父亲序号, 位置, 绑定时的整体变换)]。胳膊、腿上的骨头带着张开的角度。"""
        order = list(s.PARENT)
        out = []
        for name in order:
            ang = 0.0
            sg = 1 if name.endswith("_l") else -1
            if name[:2] in ("sh", "el", "eb", "tw", "ha", "fk", "fm", "fi", "fj", "ta", "tb"):
                ang = sg * ARM
            elif name[:2] == "sb":
                ang = sg * ARM * 0.5            # 半角骨绑的时候就只转了一半
            elif name[:2] in ("th", "kn", "kb"):
                ang = sg * LEG
            elif name[:2] == "hb":
                ang = sg * LEG * 0.5
            c, si = np.cos(ang), np.sin(ang)
            m = np.eye(4)
            m[:2, :2] = [[c, -si], [si, c]]
            m[:3, 3] = s.J[name]
            p = s.PARENT[name]
            out.append((name, order.index(p) if p else -1, s.J[name], m))
        return out

    def locals(s):
        """每个关节在父亲坐标里的位置，按垂手站直算。"""
        xf = {q[0]: q[3] for q in s.bones()}
        return {k: (xf[p][:3, :3].T @ (s.J[k] - s.J[p]) if p else s.J[k]) for k, p in s.PARENT.items()}

    # ---- 体块 ----
    def y(s, v):
        """躯干上的高度：0 是胯，1 是肩。"""
        return s.hip_y + v * s.T

    def torso_keys(s):
        d, h = s.depth, s.hunch * s.H
        b = 0.010 * s.H if s.girl and not s.kid else 0.0
        c, w, p = s.chest, s.waist, s.hips
        return [
            [s.y(-0.24), p * 0.50, p * 0.45 * d / 0.66, p * 0.55 * d / 0.66, 0, -0.004, 2.2],
            [s.y(-0.10), p * 0.96, p * 0.66, p * 0.86, 0, -0.004, 2.3],
            [s.y(0.02), p * 1.0, p * 0.68 + s.belly * 0.4, p * 0.84, 0, -0.004, 2.3],
            [s.y(0.20), p * 0.5 + w * 0.5, w * 0.80 * d / 0.66 + s.belly, w * 0.84 * d / 0.66, 0, 0, 2.3],
            [s.y(0.36), w, w * 0.78 * d / 0.66 + s.belly * 0.9, w * 0.72 * d / 0.66, 0, h * 0.05, 2.2],
            [s.y(0.56), c * 0.93, c * 0.68 * d / 0.66 + b * 0.5 + s.belly * 0.3, c * 0.66 * d / 0.66, 0, h * 0.18, 2.3],
            [s.y(0.72), c * 1.0, c * 0.72 * d / 0.66 + b, c * 0.70 * d / 0.66, 0, h * 0.35, 2.4],
            [s.y(0.88), c * 1.02, c * 0.58 * d / 0.66, c * 0.66 * d / 0.66, 0, h * 0.55, 2.3],
            [s.y(0.97), c * 0.84, c * 0.42, c * 0.55, 0, h * 0.68, 2.1],
            [s.y(1.03), c * 0.52, c * 0.33, c * 0.42, 0, h * 0.75, 2.0],
            [s.y(1.09), s.hr * 0.42, s.hr * 0.38, s.hr * 0.42, 0, h * 0.8 - 0.004, 2.0],
        ]

    def torso(s, ease=lambda v: 0.0, keys=None):
        rows = []
        for r in (keys or s.torso_keys()):
            e = ease((r[0] - s.hip_y) / s.T)
            rows.append([r[0], r[1] + e, r[2] + e, r[3] + e, *r[4:]])
        return Loft(rows, rnd=0.004)

    def arm_axis(s, n):
        return s.J["sh_" + n], (s.J["el_" + n] - s.J["sh_" + n]) / s.upper

    def leg_axis(s, n):
        return s.J["th_" + n], (s.J["kn_" + n] - s.J["th_" + n]) / s.thigh

    def arm(s, n, prof, end=None):
        """prof 每行：[沿胳膊的比例（1 是肘、2 是腕）, 半径倍数, (前后倍数)]"""
        o, a = s.arm_axis(n)
        rows = []
        for r in prof:
            y = r[0] * s.upper if r[0] <= 1 else s.upper + (r[0] - 1) * s.fore
            q = r[1] * s.arm_r
            e = r[2] if len(r) > 2 else 1.0
            rows.append([y, q, q * e, q * e, 0, 0, 2.0])
        return Loft(rows, o, a, (0, 0, 1), rnd=0.003)

    def leg(s, n, prof):
        o, a = s.leg_axis(n)
        rows = []
        for r in prof:
            y = r[0] * s.thigh if r[0] <= 1 else s.thigh + (r[0] - 1) * s.shin
            q = r[1] * s.leg_r
            f, b = (r[2], r[3]) if len(r) > 2 else (1.0, 1.0)
            rows.append([y, q, q * f, q * b, 0, r[4] * s.leg_r if len(r) > 4 else 0, r[5] if len(r) > 5 else 2.0])
        return Loft(rows, o, a, (0, 0, 1), rnd=0.003)

    def bare_arm(s, n, start=-0.1):
        head = [[-0.1, 1.0], [0.12, 1.22, 1.05]] if start < 0.1 else [[start, 1.12, 1.08]]
        return s.arm(n, head + [[0.45, 1.08, 1.1], [0.9, 0.86], [1.0, 0.84], [1.25, 0.92, 0.95], [1.6, 0.76, 0.9], [1.95, 0.56, 0.75], [2.06, 0.54, 0.75]])

    def bare_leg(s, n):
        return s.leg(n, [[-0.12, 1.05, 1.2, 1.2], [0.1, 1.22, 1.22, 1.30], [0.5, 1.14, 1.12, 1.06], [0.92, 0.88, 1.0, 0.95], [1.02, 0.84, 1.05, 0.9],
                         [1.28, 0.84, 0.80, 1.22], [1.6, 0.66, 0.85, 1.05], [1.9, 0.44, 0.95, 1.05], [2.02, 0.43, 1.0, 1.05]])

    def neck(s):
        r = s.hr * (0.33 if s.kid else 0.315 if s.girl else 0.40)
        a = s.neck_p + V(0, -0.02 * s.H, -0.004)
        b = s.head_p + V(0, s.hr * 0.30, 0.0)
        return cone(a, b, r * 1.12, r)

    # ---- 手 ----
    def hand_sdf(s, n):
        o = s.J["hand_" + n]
        _, a = s.arm_axis(n)
        sg = 1 if n == "l" else -1
        out = np.cross(a, V(0, 0, 1)) * sg          # 手背那边（朝外）
        out = out if out[0] * sg > 0 else -out
        z = V(0, 0, 1)
        h = s.hand
        g = 0.92 if s.girl else 1.0
        palm = Loft([[-0.12 * h, 0.165 * h * g, 0.225 * h * g, 0.205 * h * g, 0, 0, 2.2], [0.14 * h, 0.175 * h * g, 0.30 * h * g, 0.26 * h * g, 0, 0, 2.5],
                     [0.62 * h, 0.155 * h * g, 0.40 * h * g, 0.34 * h * g, 0, 0, 2.9], [0.92 * h, 0.120 * h * g, 0.39 * h * g, 0.33 * h * g, 0, 0, 2.7]], o, a, z, rnd=0.05 * h)
        at = lambda along, zz, deep: o + a * along * h + z * zz * h * g - out * deep * h
        fr = 0.100 * h * g
        # 四指：食指自己一根、和另外三根隔一道缝；中指最长，小指短一截、根也低一截（手指分组）
        finger = []
        for zz, root, ln, r in ((0.315, 0.86, 0.90, 0.98), (0.095, 0.89, 1.00, 1.0), (-0.095, 0.86, 0.93, 0.95), (-0.265, 0.78, 0.72, 0.84)):
            k, m, t = at(root, zz, 0.0), at(root + ln * 0.52, zz * 1.05, 0.05), at(root + ln * 0.95, zz * 1.02, 0.15)
            finger.append(_two(k, m, t, fr * r, fr * r * 0.93, fr * r * 0.66, 0.02 * h))
        # 拇指连着大鱼际，从手腕边上斜着出去
        thumb = _two(at(0.16, 0.19, 0.07), at(0.60, 0.48, 0.13), at(0.97, 0.56, 0.19), fr * 1.55, fr * 1.08, fr * 0.74, 0.03 * h)
        heel = blob(at(0.30, -0.16, 0.10), (0.16 * h, 0.26 * h, 0.17 * h))

        def f(P):
            rest = finger[1](P)
            for q in finger[2:]:
                rest = smin(rest, q(P), 0.030 * h)
            d = smin(palm(P), heel(P), 0.12 * h)
            d = smin(d, np.minimum(rest, finger[0](P)), 0.055 * h)
            return smin(d, thumb(P), 0.13 * h)
        return f

    # ---- 权重 ----
    def weights(s, P, kind):
        """kind: torso / arm_l / leg_l / body（带袖子的上衣、整个人自己分） / head / neck / skirt"""
        N = len(P)
        W = {}

        def add(name, w):
            W[name] = W.get(name, 0) + w
        one = np.ones(N, np.float32)

        def torso(m):
            sp = step(-0.12 * s.T, 0.14 * s.T, P[:, 1] - s.spine_p[1])
            ch = step(-0.16 * s.T, 0.16 * s.T, P[:, 1] - s.chest_p[1])
            nk = step(-0.012 * s.H, 0.022 * s.H, P[:, 1] - s.neck_p[1])
            nk = nk * (np.linalg.norm(P[:, [0, 2]] - s.neck_p[[0, 2]], axis=1) < s.hr * 0.75)
            cl = step(0.30 * s.sh_x, 1.0 * s.sh_x, np.abs(P[:, 0])) * step(s.y(0.76), s.y(0.98), P[:, 1])
            up = m * sp * (1 - nk) * ch
            add("spine", m * sp * (1 - nk) * (1 - ch))
            add("chest", up * (1 - cl))
            for n in "lr":
                add("cl_" + n, up * cl * ((P[:, 0] > 0) == (n == "l")))
            add("neck", m * sp * nk)
            return m * (1 - sp)

        def arm(n, m):
            o, a = s.arm_axis(n)
            t = (P - o) @ a
            el = step(-0.21 * s.upper, 0.21 * s.upper, t - s.upper)
            f = (t - s.upper) / s.fore
            ha = step(0.94, 1.05, f)
            tw = step(0.38, 0.84, f)
            near = step(-0.12 * s.upper, 0.34 * s.upper, t)
            lo = np.clip(2 * el - 1, 0, 1)
            add("sb_" + n, m * np.clip(1 - 2 * el, 0, 1) * (1 - near))
            add("sh_" + n, m * np.clip(1 - 2 * el, 0, 1) * near)
            add("eb_" + n, m * (1 - np.abs(2 * el - 1)))
            add("el_" + n, m * lo * (1 - tw))
            add("tw_" + n, m * lo * tw * (1 - ha))
            add("hand_" + n, m * lo * ha)

        def leg(n, m):
            o, a = s.leg_axis(n)
            t = (P - o) @ a
            kn = step(-0.19 * s.thigh, 0.19 * s.thigh, t - s.thigh)
            an = step(-0.02 * s.shin, 0.03 * s.shin, t - s.thigh - s.shin)
            up = step(-0.17 * s.thigh, 0.22 * s.thigh, t)
            add("hips", m * np.clip(1 - 2 * up, 0, 1))
            add("hb_" + n, m * (1 - np.abs(2 * up - 1)))
            lo = m * np.clip(2 * up - 1, 0, 1)
            add("th_" + n, lo * np.clip(1 - 2 * kn, 0, 1))
            add("kb_" + n, lo * (1 - np.abs(2 * kn - 1)))
            add("kn_" + n, lo * np.clip(2 * kn - 1, 0, 1) * (1 - an))
            add("an_" + n, lo * np.clip(2 * kn - 1, 0, 1) * an)

        if kind == "head":
            add("head", one)
        elif kind == "spine_neck":
            add("chest", one * 0.82)
            add("neck", one * 0.18)
        elif kind == "neck":
            h = step(s.neck_p[1] + 0.2 * s.neck_len, s.head_p[1] + s.hr * 0.1, P[:, 1])
            b = step(s.neck_p[1] - 0.03 * s.H, s.neck_p[1] + 0.01 * s.H, P[:, 1])
            add("head", h)
            add("neck", (1 - h) * b)
            add("chest", (1 - h) * (1 - b))
        elif kind.startswith("hand_"):
            n = kind[-1]
            o, a = s.arm_axis(n)
            t = (P - o) @ a - s.upper - s.fore
            h = s.hand
            z = P[:, 2] - o[2]
            # 拇指：手掌侧前方那一条，越往下越往外
            thumb = step(-0.03 * h, 0.06 * h, z - 0.20 * h - 0.42 * np.clip(t - 0.16 * h, 0, 0.5 * h)) * step(0.10 * h, 0.34 * h, t) * (1 - step(1.02 * h, 1.10 * h, t))
            thumb = np.where((t > 0.80 * h) & (z < 0.45 * h), 0.0, thumb)
            tip = step(0.48 * h, 0.72 * h, t)
            k = step(0.80 * h, 1.02 * h, t) * (1 - thumb)
            m = step(1.28 * h, 1.50 * h, t)
            index = step(0.17 * h, 0.235 * h, z)
            add("hand_" + n, (1 - k) * (1 - thumb))
            add("ta_" + n, thumb * (1 - tip))
            add("tb_" + n, thumb * tip)
            add("fk_" + n, k * (1 - m) * (1 - index))
            add("fm_" + n, k * m * (1 - index))
            add("fi_" + n, k * (1 - m) * index)
            add("fj_" + n, k * m * index)
        elif kind.startswith("fore_"):
            add("tw_" + kind[-1], one)
        elif kind.startswith("foot_"):
            n = kind[-1]
            toe = step(-0.11 * s.foot, 0.10 * s.foot, P[:, 2] - s.J["ft_" + n][2])
            add("an_" + n, 1 - toe)
            add("ft_" + n, toe)
        elif kind.startswith("arm_"):
            arm(kind[-1], one)
        elif kind.startswith("leg_"):
            leg(kind[-1], one)
        elif kind == "torso":
            add("hips", torso(one))
        elif kind == "top":
            tor = (getattr(s, 'coat', None) or s.torso())(P) - 0.012
            rest = one
            for n in "lr":
                o, a = s.arm_axis(n)
                t = (P - o) @ a
                q = P - o - np.clip(t, 0, s.upper + s.fore)[:, None] * a
                da = np.linalg.norm(q, axis=1) - s.arm_r * 1.35
                w = step(-0.022, 0.030, tor - da) * step(-0.02, 0.03, t + 0.02)
                w = np.where((t > s.upper * 0.75) & (P[:, 1] > s.hip_y + 0.03) & (da < 0.03), 1.0, w)
                w = w * step(s.hip_y - 0.02, s.hip_y + 0.05, P[:, 1])
                # 袖口在胯骨下头，又往外张一圈：别让它跟着身子走（一抬手就拉出尖刺）
                w = np.where((t > s.upper * 1.35) & (da < 0.03 + 0.05 * step(s.upper * 1.35, s.upper * 1.7, t)) & (np.abs(P[:, 0]) > np.abs(o[0] + a[0] * t) - 0.040 * s.H), 1.0, w)
                w = np.where((P[:, 0] > 0) == (n == "l"), w, 0)
                arm(n, w * one)
                rest = rest * (1 - w)
            left = torso(rest)
            s._hem(P, left, add)
        elif kind == "bottom":
            side = step(-0.014, 0.014, P[:, 0])
            leg("l", side)
            leg("r", 1 - side)
        elif kind == "skirt":
            left = torso(one)
            s._hem(P, left, add, True)
        tot = sum(W.values())
        names = list(W)
        return names, np.stack([W[k] / np.maximum(tot, 1e-6) for k in names], 1)

    def _hem(s, P, left, add, skirt=False):
        """盖过胯的下摆、裙子。胯到大腿这一段和底下的腿用同一套权重（胯、半角、大腿），
        坐下、蹲下的时候布才不会被大腿顶穿；左右两条腿之间慢慢过渡，过了膝盖再跟一点小腿。"""
        wide = (0.036 if skirt else 0.022) * s.H
        sd = step(-wide, wide, P[:, 0])
        kn = step(-0.03 * s.H, 0.10 * s.H, s.J["kn_l"][1] - P[:, 1]) * 0.86
        for n, w in (("l", sd), ("r", 1 - sd)):
            o, a = s.leg_axis(n)
            up = step(-0.17 * s.thigh, 0.22 * s.thigh, (P - o) @ a)
            m = left * w
            add("hips", m * np.clip(1 - 2 * up, 0, 1))
            add("hb_" + n, m * (1 - np.abs(2 * up - 1)))
            lo = m * np.clip(2 * up - 1, 0, 1)
            add("th_" + n, lo * (1 - kn))
            add("kn_" + n, lo * kn)


def _two(a, b, c, ra, rb, rc, k):
    f, g = cone(a, b, ra, rb), cone(b, c, rb, rc)
    return lambda P: smin(f(P), g(P), k)
