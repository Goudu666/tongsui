"""皮肤贴图。每个贴图点先算出它在头上的三维位置，再按解剖位置上色，所以换一张脸不用重画。

出三张：albedo（A 是毛孔和细纹的高度）、法线、mask（R 遮蔽 AO，G 曲率，B 粗糙，A 透光厚薄）。
色区按人像画的说法分三段：额头偏黄，面中（颧、鼻、耳）偏红，下颌偏青灰。
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

RNG = np.random.default_rng


def hexc(s):
    return np.array([int(s[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def raster(uv, t, attrs, size):
    """把每顶点的数插到贴图上。返回 (size,size,C) 和盖没盖到。"""
    C = attrs.shape[1]
    out, hit = np.zeros((size, size, C), np.float32), np.zeros((size, size), bool)
    p = uv * size - 0.5
    for tri in t:
        q = p[tri]
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, size)
        if x1 <= x0 or y1 <= y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        a, b, c = q
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d
        v = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d
        w = 1 - u - v
        m = (u > -0.02) & (v > -0.02) & (w > -0.02)
        if m.any():
            out[Y[m], X[m]] = u[m][:, None] * attrs[tri[0]] + v[m][:, None] * attrs[tri[1]] + w[m][:, None] * attrs[tri[2]]
            hit[Y[m], X[m]] = True
    i = ndimage.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    return out[i[0], i[1]], hit


_VOL = {}


def noise(P, freq, seed=0, n=48):
    """三维值噪声，-1..1。"""
    if seed not in _VOL:
        _VOL[seed] = RNG(seed).uniform(-1, 1, (n, n, n)).astype(np.float32)
    q = np.moveaxis(P * freq, -1, 0)
    return ndimage.map_coordinates(_VOL[seed], q, order=1, mode="grid-wrap", prefilter=False)


def blob(P, c, r):
    """中心 c、三轴半径 r 的软团，0..1。"""
    d = (((P - np.asarray(c)) / np.asarray(r)) ** 2).sum(-1)
    return np.exp(-d * 1.2)


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Front:
    """正面投影的画布：眉毛、睑缘、唇纹这些细线在这里画好，再按贴图点的 x、y 取。"""

    def __init__(s, c, half, px=2600):
        s.c, s.h, s.n = np.asarray(c), half, px

    def xy(s, p):
        p = np.asarray(p)
        return [((q[0] - s.c[0]) / s.h * 0.5 + 0.5) * s.n for q in p], [(0.5 - (q[1] - s.c[1]) / s.h * 0.5) * s.n for q in p]

    def new(s):
        im = Image.new("L", (s.n, s.n), 0)
        return im, ImageDraw.Draw(im)

    def line(s, d, p, w0, w1, val):
        x, y = s.xy(p)
        k = s.n / (2 * s.h)
        for i in range(len(x) - 1):
            w = (w0 + (w1 - w0) * i / max(1, len(x) - 2)) * k
            d.line([(x[i], y[i]), (x[i + 1], y[i + 1])], fill=int(val), width=max(1, int(round(w))))

    def get(s, im, P):
        a = np.asarray(im, np.float32) / 255
        x = ((P[..., 0] - s.c[0]) / s.h * 0.5 + 0.5) * s.n
        y = (0.5 - (P[..., 1] - s.c[1]) / s.h * 0.5) * s.n
        return ndimage.map_coordinates(a, [y, x], order=1, mode="constant")


def brows(fr, lm, spec, girl):
    """眉毛一根一根画。三个定位点是化妆师的量法：眉头在内眦正上，眉峰在瞳孔外缘上方，眉尾在鼻翼到外眦的延长线上。"""
    im, d = fr.new()
    rng = RNG(5)
    for s in 1, -1:
        inn, out, ala, gap = lm["inner"] * [s, 1, 1], lm["outer"] * [s, 1, 1], lm["ala"] * [s, 1, 1], spec["gap"]
        w = out[0] - inn[0]
        e = (out - ala)[:2] / np.linalg.norm((out - ala)[:2])
        head = np.array([inn[0] + 0.02 * w, inn[1] + gap * 0.92])
        peak = np.array([inn[0] + 0.76 * w, inn[1] + gap + spec["arch"]])
        tail = out[:2] + e * spec["tail"]
        ctrl = np.array([head, head * 0.6 + peak * 0.4 + [0, spec["arch"] * 0.18], peak, tail])
        t = np.linspace(0, 1, 60)
        k = np.cumsum(np.r_[0, np.linalg.norm(np.diff(ctrl, axis=0), axis=1)])
        from scipy.interpolate import PchipInterpolator
        mid = PchipInterpolator(k / k[-1], ctrl)(t)
        for _ in range(spec["count"]):
            u = rng.uniform(0, 1) ** 0.92
            th = spec["thick"] * (0.72 + 0.4 * np.sin(np.pi * min(u * 1.25, 1))) * (1 - soft(0.62, 1.0, u) * 0.78) * (0.8 + 0.2 * soft(0, 0.12, u))
            v = np.clip(rng.normal(0, 0.42), -1, 1)
            c = np.array([np.interp(u, t, mid[:, 0]), np.interp(u, t, mid[:, 1])]) + [0, v * th * 0.5]
            tang = np.array([np.interp(min(u + 0.03, 1), t, mid[:, 0]) - np.interp(max(u - 0.03, 0), t, mid[:, 0]), np.interp(min(u + 0.03, 1), t, mid[:, 1]) - np.interp(max(u - 0.03, 0), t, mid[:, 1])])
            tang /= np.linalg.norm(tang)
            up = np.array([-tang[1] * s, tang[0] * s])
            lean = (1.5 - 1.5 * soft(0, 0.28, u)) - v * 0.32 * soft(0.2, 0.6, u) + rng.normal(0, 0.07)
            dr = tang * np.cos(lean * 0.75) + up * np.sin(lean * 0.75)
            L = spec["len"] * rng.uniform(0.7, 1.1) * (1 - 0.35 * soft(0.75, 1, u))
            bend = tang * L * 0.25
            pts = [c + dr * L * q + bend * q * q - dr * L * 0.4 for q in (0, 0.35, 0.7, 1)]
            fr.line(d, pts, spec["w"], spec["w"] * 0.35, rng.uniform(150, 255) * (0.55 + 0.45 * soft(0, 0.16, u)))
    hair = im.filter(ImageFilter.GaussianBlur(0.9))
    under = im.filter(ImageFilter.GaussianBlur(fr.n * 0.0052))
    # 眉头要虚：靠鼻子那三分之一渐渐淡掉
    x = np.abs((np.arange(fr.n) / fr.n - 0.5) * 2 * fr.h + fr.c[0])
    fade = 0.30 + 0.70 * soft(lm["inner"][0] - 0.001, lm["inner"][0] + (lm["outer"][0] - lm["inner"][0]) * 0.42, x)
    fade = fade * (1 - soft(lm["outer"][0] + 0.001, lm["outer"][0] + 0.0075, x))   # 眉尾收在外眦外一点：再往外脸已经转到侧面，正面投过去会拉成一根长线
    return (np.asarray(hair) * fade[None]).astype(np.uint8), (np.asarray(under) * fade[None] ** 1.3).astype(np.uint8)


def lips_lines(fr, lm):
    """唇纹：从口裂往外散的细竖线。"""
    im, d = fr.new()
    rng = RNG(9)
    c, w = lm["mouth"], lm["mouth_w"]
    for _ in range(170):
        x = rng.uniform(-1, 1)
        s = rng.choice([-1, 1])
        p = np.array([c[0] + x * w, c[1]])
        L = rng.uniform(0.004, 0.0105)
        fr.line(d, [p, p + [x * L * 0.35, s * L * 0.5], p + [x * L * 0.6, s * L]], 0.00035, 0.00018, rng.uniform(70, 210))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(1.2)))


def wrinkles(fr, lm, k):
    """岁数的纹路：法令纹、鱼尾纹、抬头纹、眼袋下缘、口角纹。k 是 0 到 1 的深浅。返回（宽的沟, 细的纹）。"""
    wide, dw = fr.new()
    fine, df = fr.new()
    rng = RNG(21)
    curve = lambda q, n=24: np.stack([np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(q)), np.asarray(q)[:, i]) for i in (0, 1)], 1)
    from scipy.interpolate import make_interp_spline
    bend = lambda q: make_interp_spline(np.linspace(0, 1, len(q)), np.asarray(q, float), k=min(3, len(q) - 1))(np.linspace(0, 1, 40))
    a, m, o, i, lo, g = lm["ala"], lm["corner"], lm["outer"], lm["inner"], lm["low"], lm["glabella"]
    for s in 1, -1:
        S = np.array([s, 1])
        fr.line(dw, bend([a[:2] + [.001, .006], a[:2] + [.007, -.002], m[:2] + [.009, .010], m[:2] + [.0095, -.001]]) * S, .0016, .0007, 230)
        if k > .3:
            fr.line(dw, bend([m[:2] + [.002, -.002], m[:2] + [.0045, -.009], m[:2] + [.004, -.017]]) * S, .0012, .0005, 170 * k)
        fr.line(dw, bend([i[:2] + [.001, -.006], lo[:2] + [-.004, -.0105], lo[:2] + [.007, -.0100], o[:2] + [.001, -.008]]) * S, .0013, .0005, 170)
        for t in range(3 if k < .7 else 5):
            u = (t - (1 if k < .7 else 2)) * .0042
            p = o[:2] + [.005, u * .55 + .001]
            L = rng.uniform(.006, .011) * (.6 + .5 * k)
            fr.line(df, bend([p, p + [L * .5, u * .5 + .0005], p + [L, u * 1.3 - .001]]) * S, .0005, .00015, 150)
        fr.line(df, bend([g[:2] + [.0045, .006], g[:2] + [.0040, .013], g[:2] + [.0052, .019]]) * S, .0007, .0003, 190 * min(1, k * 1.3))
    for t in range(2 if k < .7 else 4):
        y = g[1] + .026 + t * .0085
        w0, w1, sh = rng.uniform(.026, .040), rng.uniform(.026, .040), rng.uniform(-.0012, .0012)
        q = bend([[-w0, y - .003], [-w0 * .55, y + .0010 + sh], [-.003, y - .0012], [w1 * .5, y + .0012 - sh], [w1, y - .0028]])
        for e in range(len(q) - 1):                       # 两头淡、中间断断续续
            v = 150 * np.sin(np.pi * (e + 1) / len(q)) ** .6 * rng.uniform(.6, 1)
            fr.line(df, q[e:e + 2], .0007, .0007, v)
    b = lambda im, r: np.asarray(im.filter(ImageFilter.GaussianBlur(r * fr.n)))
    return b(wide, .0048), b(fine, .0016)


def skin(P, N, UV0, ao, thick, curv, lm, c, masks):
    """P、N：每个贴图点的位置和法线；UV0：底模原来的贴图坐标（取唇、睑、耳的分区图）。c：person.CAST 里那份。"""
    girl = c["sex"] == "female" and not c.get("minor") and c.get("lines", 0) < .8
    eye, w = lm["eye"], lm["outer"][0] - lm["inner"][0]
    clean = c.get("clean", 0)                              # 往理想化退几步：毛孔、斑驳、修容收掉，眼线加实（动画电影里的皮肤）
    get = lambda m: ndimage.map_coordinates(np.asarray(m, np.float32) / 255, [(1 - UV0[..., 1]) * m.size[1] - 0.5, UV0[..., 0] * m.size[0] - 0.5], order=1, mode="nearest")
    lip, lid, ear = get(masks["lips"]), get(masks["eyelids"]), get(masks["ears"])
    lip = soft(0.45, 1.0, lip)
    X = np.abs(P[..., 0])
    A = np.stack([X, P[..., 1], P[..., 2]], -1)
    front = soft(0.0, 0.5, N[..., 2])
    base = hexc(c["skin"]) ** 2.2
    col = np.broadcast_to(base, P.shape).copy()
    mul = lambda m, rgb: col.__imul__(1 + m[..., None] * (np.array(rgb) - 1))
    # 三个色区
    mul(soft(lm["brow_y"], lm["brow_y"] + 0.03, P[..., 1]) * front, (1.01, 1.0, 0.965))
    mid = blob(A, lm["cheek"], (0.030, 0.022, 0.05))
    mul(mid * (0.85 if girl else 0.55) * c.get("blush", 1), (1.02, 0.84, 0.82))
    mul(blob(A, lm["tip"], (0.013, 0.012, 0.02)) * 0.7, (1.03, 0.82, 0.78))
    mul(soft(0.1, 0.9, ear) * 0.8, (1.02, 0.84, 0.80))
    jaw = blob(A, lm["chin"] + [0.012, 0.004, 0], (0.045, 0.026, 0.06))
    mul(jaw * (0.35 if girl else 0.75) * (1 - .6 * clean), (0.93, 0.96, 0.97) if girl else (0.86, 0.90, 0.93))
    # 眼周：上睑褐粉，下睑一线卧蚕亮、下面一线影
    mul(blob(A, eye + [0.002, 0.006, 0.01], (w * 0.75, 0.007, 0.03)) * 0.45, (0.95, 0.80, 0.75))
    mul(blob(A, lm["inner"] + [0.0, -0.004, 0], (0.006, 0.007, 0.02)) * 0.4, (0.95, 0.78, 0.74))
    mul(blob(A, lm["low"] + [0, -0.0032, 0], (w * 0.42, 0.0016, 0.03)) * 0.9, (1.11, 1.07, 1.04))
    mul(blob(A, lm["low"] + [0, -0.0075, 0], (w * 0.5, 0.0024, 0.03)) * 0.55, (0.88, 0.75, 0.72))
    # 修容：鼻影从眉头下来到鼻背两侧，颧弓下和下颌缘收一层，鼻梁、唇峰、颏心提亮
    br, tp = lm["glabella"], lm["tip"]
    up = np.clip((P[..., 1] - tp[1]) / (br[1] - tp[1]), 0, 1.15)
    on = soft(-0.02, 0.18, up) * (1 - soft(0.95, 1.15, up)) * front
    side = 0.0085 - 0.0015 * np.sin(np.pi * np.clip(up, 0, 1)) + 0.003 * soft(0.7, 1.1, up)
    mul(np.exp(-((X - side) / 0.0034) ** 2) * on * 0.28, (0.92, 0.82, 0.78))
    mul(np.exp(-(X / 0.0028) ** 2) * on * 0.8, (1.07, 1.06, 1.05))
    hollow = blob(A, [lm["outer"][0] + 0.006, lm["philtrum"][1] + 0.002, lm["eye"][2] - 0.03], (0.020, 0.013, 0.05))
    mul(hollow * (0.40 if girl else 0.55) * (1 - .6 * clean), (0.90, 0.80, 0.77))
    mul(blob(A, lm["chin"] + [0, 0.012, 0], (0.008, 0.007, 0.03)) * 0.5, (1.05, 1.04, 1.03))
    mul(blob(A, [0, lm["mouth"][1] - 0.0125, lm["mouth"][2]], (0.011, 0.0028, 0.03)) * 0.45, (0.88, 0.76, 0.73))
    # 鼻翼沟、人中两侧、口角
    mul(blob(A, lm["ala"], (0.004, 0.006, 0.012)) * 0.35, (0.94, 0.74, 0.70))
    mul(blob(A, lm["corner"] + [0.001, 0, 0], (0.005, 0.004, 0.012)) * 0.35, (0.92, 0.80, 0.76))
    # 血色的斑驳：大块、细块两层
    mott = noise(P, 170, 1) * 0.6 + noise(P, 420, 2) * 0.4
    col *= 1 + mott[..., None] * np.array([0.018, 0.045, 0.05]) * (1 - .7 * clean)
    spots = soft(0.80, 0.95, noise(P, 700, 3)) * (mid + 0.25) * 0.16 * (1 - clean)
    mul(spots, (0.80, 0.62, 0.50))
    # 嘴唇：里深外浅，唇缘发虚
    lc = hexc(c["lips"]) ** 2.2
    seam = np.exp(-np.abs(P[..., 1] - np.interp(X, lm["seam"][0], lm["seam"][1])) / 0.0030)
    fr = Front(lm["mid"], 0.10)
    lines = fr.get(np.asarray(lips_lines(fr, lm)), P) * lip
    tint = lc * (1.06 - 0.42 * seam[..., None]) * (1 - 0.14 * lines[..., None])
    k = (lip * ((0.62 + 0.30 * seam) if girl else 0.5))[..., None]
    col = col * (1 - k) + tint * k
    # 睑缘：湿的粉边，紧挨睫毛根一线深色
    d = np.full(P.shape[:2], 1.0, np.float32)
    du = d.copy()
    from scipy.spatial import cKDTree
    near = np.linalg.norm(A - eye, axis=-1) < 0.035
    for name, arr in ("upper", du), ("lower", d):
        q = lm[name]
        q = np.stack([np.interp(np.linspace(0, 1, 240), np.linspace(0, 1, len(q)), q[:, i]) for i in range(3)], 1)
        arr[near] = cKDTree(q).query(A[near])[0]
    mul(np.exp(-(np.minimum(d, du) / 0.0010) ** 2) * 0.4, (1.0, 0.74, 0.70))
    # 睫毛根连成的一线：往外眦越来越粗，出外眦再挑出去一点
    lw = (0.00125 if girl else 0.0009) * (1 + .55 * clean) * (0.7 + 0.75 * soft(lm["inner"][0], lm["outer"][0], X))
    mul(np.exp(-(du / lw) ** 4) * (0.95 if girl else 0.8), (0.10, 0.06, 0.055))
    mul(np.exp(-(d / 0.0006) ** 2) * (0.30 if girl else 0.22), (0.50, 0.36, 0.32))
    # 上睑沟（双眼皮那道褶）：睑缘上方两三毫米，跟着睑缘走，内窄外宽
    q = lm["upper"]
    t = np.linspace(0, 1, 240)
    q = np.stack([np.interp(t, np.linspace(0, 1, len(q)), q[:, i]) for i in range(3)], 1)
    fold = np.exp(-((du - lm["fold"]) / 0.00055) ** 2) * (P[..., 1] > np.interp(A[..., 0], q[:, 0], q[:, 1])) * soft(q[0, 0] - 0.002, q[0, 0] + 0.006, A[..., 0]) * (1 - soft(q[-1, 0] + 0.001, q[-1, 0] + 0.005, A[..., 0]))
    fold = np.where(near, fold, 0)
    mul(fold * (0.75 if girl else 0.5), (0.66, 0.44, 0.38))
    old = c.get("lines", 0)
    if old:
        wd, fn = wrinkles(fr, lm, old)
        wd, fn = fr.get(wd, P) * front * old, fr.get(fn, P) * front * old
        mul(np.clip(wd * 1.1, 0, 1), (0.80, 0.66, 0.62))
        mul(np.clip(fn * 1.2, 0, 1), (0.82, 0.69, 0.64))
        age = soft(0.60, 0.95, noise(P, 210, 11)) * soft(0.3, 0.9, noise(P, 60, 12) + 0.3) * old
        mul(age * 0.35, (0.78, 0.64, 0.54))              # 老年斑
        cr = np.minimum(np.abs(noise(P, 520, 13)), np.abs(noise(P + 0.02, 760, 14)))
    # 眉
    hair, under = brows(fr, lm, c["brow"], girl)
    bh, bu = fr.get(hair, P) * front, fr.get(under, P) * front
    hc = hexc(c.get("brow_color", "#24140C")) ** 2.2
    a = np.clip(bh * 0.92, 0, 1)[..., None]
    b = np.clip(bu * c["brow"]["under"], 0, 1)[..., None]
    col = col * (1 - b) + (hc * 1.1 + col * 0.18) * b
    col = col * (1 - a) + hc * a
    if not girl and not c.get("minor"):                                       # 刮过的胡茬：唇上和下颌一层青
        beard = np.clip(blob(A, lm["philtrum"] + [0.012, 0, 0], (0.018, 0.006, 0.02)) + jaw * 0.8, 0, 1) * (1 - lip)
        mul((1 - .7 * clean) * beard * (0.10 + 0.10 * soft(0.2, 0.7, noise(P, 1500, 7))), (0.55, 0.62, 0.68))
    # 高度：毛孔（鼻、颊密，额疏）、细纹、唇纹、眉毛
    pore = np.minimum(noise(P, 1500, 4), noise(P + 0.013, 1900, 5))
    pz = 0.35 + 0.65 * np.clip(mid + blob(A, lm["tip"] + [0, 0.008, 0], (0.018, 0.02, 0.03)), 0, 1)
    h = soft(-0.75, -0.15, pore) * pz * 0.00006 + noise(P, 900, 6) * 0.00002
    h = h * (1 - lip) * (1 - 0.8 * np.exp(-(np.minimum(d, du) / 0.004) ** 2)) - lines * 0.00011 + bh * 0.00012 - fold * 0.00035 + blob(A, lm["low"] + [0, -0.0036, 0], (w * 0.42, 0.0020, 0.03)) * 0.0006 * (0 if c.get("lines", 0) > .5 else 1)
    h = h * (1 - .7 * clean)
    if old:
        h = h - wd * 0.00085 - fn * 0.00034 - (1 - soft(0, 0.10, cr)) * 0.00005 * old * (1 - lip)
    # 粗糙：T 区和唇是油的、湿的，颊是哑的
    oil = np.clip(blob(A, lm["tip"] + [0, 0.012, 0], (0.012, 0.034, 0.03)) + 0.7 * blob(A, lm["glabella"] + [0.006, 0.022, 0], (0.036, 0.022, 0.05)) + 0.4 * blob(A, lm["chin"], (0.015, 0.012, 0.03)) + 0.35 * mid, 0, 1)
    ro = 0.66 - 0.15 * oil + 0.04 * mott
    ro = ro * (1 - lip) + (0.36 + 0.08 * lines) * lip
    ro = np.where(np.minimum(d, du) < 0.0012, 0.25, ro)
    ro = ro + a[..., 0] * 0.15
    return np.clip(col, 0, 1) ** (1 / 2.2), h, np.stack([ao, curv, ro, thick], -1), lip


def height_normal(h, P):
    """高度图变切线空间法线，按贴图每格真实长度算坡度。"""
    dx = np.linalg.norm(np.gradient(P, axis=1), axis=-1) + 1e-7
    dy = np.linalg.norm(np.gradient(P, axis=0), axis=-1) + 1e-7
    gx, gy = np.gradient(h, axis=1) / dx, np.gradient(h, axis=0) / dy
    n = np.stack([-np.clip(gx, -1, 1), np.clip(gy, -1, 1), np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5
