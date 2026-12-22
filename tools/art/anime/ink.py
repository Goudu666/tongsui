"""眼线、双眼皮、睫毛、眉：一人一张笔触图（红 眼线 绿 睫毛 蓝 眉），只画本人左边那半，右边镜像着用。

底模的眼线是一条绕着眼裂的带子，带子上的坐标好记（一格约十分之一毫米）：
  X  0 在内眦里头，80 内眦，200 正中，400 外眦，再往外是眼尾挑出去的地方；眉那条 X 60 眉头，400 眉梢（一格七分之一毫米）。
  h  离睫毛根多远：正的在上眼皮上，负的在下眼皮下。
"""
import numpy as np
from PIL import Image

W, H, K = 512, 256, 3


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Pad:
    def __init__(s):
        s.n = K * 2                                   # 画的时候再细一倍，最后缩回去
        y, x = np.mgrid[0:H * s.n, 0:W * s.n]
        s.x, s.y = (x + .5) / s.n, (y + .5) / s.n
        s.a = np.zeros(s.x.shape)

    def add(s, d):
        """d 是到边的距离，里头是正的。"""
        s.a = np.maximum(s.a, np.clip(d * s.n * .5 + .5, 0, 1))

    def cut(s, d):
        s.a = np.minimum(s.a, 1 - np.clip(d * s.n * .5 + .5, 0, 1))

    def stroke(s, pts, w):
        """一笔：过这几个点的光滑曲线，粗细按 w 走。"""
        pts, w = np.asarray(pts, float), np.asarray(w, float)
        from scipy.interpolate import PchipInterpolator as C
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
        u = np.linspace(0, t[-1], 60)
        q = np.stack([C(t, pts[:, 0])(u), C(t, pts[:, 1])(u)], 1)
        r = C(np.linspace(0, t[-1], len(w)), w)(u) / 2
        lo, hi = q.min(0) - r.max() - 2, q.max(0) + r.max() + 2
        i0, i1, j0, j1 = [int(np.clip(v * s.n, 0, m * s.n)) for v, m in ((lo[1], H), (hi[1], H), (lo[0], W), (hi[0], W))]
        X, Y = s.x[i0:i1, j0:j1], s.y[i0:i1, j0:j1]
        best = np.full(X.shape, -9.0)
        for k in range(len(q) - 1):
            d = q[k + 1] - q[k]
            f = np.clip(((X - q[k, 0]) * d[0] + (Y - q[k, 1]) * d[1]) / max(d @ d, 1e-9), 0, 1)
            best = np.maximum(best, r[k] * (1 - f) + r[k + 1] * f - np.hypot(X - q[k, 0] - d[0] * f, Y - q[k, 1] - d[1] * f))
        s.a[i0:i1, j0:j1] = np.maximum(s.a[i0:i1, j0:j1], np.clip(best * s.n * .5 + .5, 0, 1))

    def spike(s, root, tip, w, bend=0.0):
        """一撮睫毛：根粗梢尖，中间往一边弯。"""
        a, b = np.array(root, float), np.array(tip, float)
        d = b - a
        m = (a + b) / 2 + np.array([-d[1], d[0]]) * bend
        s.stroke([a, m, b], [w, w * .62, .2])

    def done(s):
        return np.asarray(Image.fromarray((s.a * 255).astype(np.uint8)).resize((W * K, H * K), Image.BOX))


UP, LOW = 114.0, 122.0                               # 上睫毛根、下睫毛根在带子上的行


def line(c):
    p = Pad()
    xs = np.array(c["at"], float)
    th = np.interp(p.x, xs, c["thick"])
    ramp = soft(xs[0] - 1, xs[0] + 30, p.x)
    top = UP - th * ramp
    d = np.minimum(p.y - top, UP + 5 - p.y)           # 实心的一道，盖过眼皮的厚度
    d = np.minimum(d, np.minimum(p.x - xs[0], xs[-1] - p.x))
    p.add(d)
    for w in c.get("wing", []):                       # 眼尾
        p.stroke([(x, UP - h) for x, h in w[0]], w[1])
    for x, tx, th_, w in c.get("tips", []):
        p.spike((x, UP - 6), (tx, UP - th_), w, .10)
    for q, w in c["fold"]:
        p.stroke([(x, UP - h) for x, h in q], w)
    for q, w in c["low"]:
        p.stroke([(x, LOW + h) for x, h in q], w)
    for x, tx, h, w in c.get("low_tips", []):
        p.spike((x, LOW + 1), (tx, LOW + h), w, -.08)
    return p.done()


def lash(c):
    p = Pad()
    for x, tx, h, w in c["lash"]:
        p.spike((x, 119), (tx, 119 - h), w, .12)
    return p.done()


def brow(c):
    p = Pad()
    b = c["brow"]
    p.stroke(b["path"], b["w"])
    for q, w in b.get("hair", []):                    # 眉头散开的几根
        p.stroke(q, w)
    for q, w in b.get("gap", []):                     # 断眉
        g = Pad()
        g.stroke(q, w)
        p.a = np.minimum(p.a, 1 - g.a)
    return p.done()


def draw(c, path):
    Image.fromarray(np.dstack([line(c), lash(c), brow(c)])).save(path)
