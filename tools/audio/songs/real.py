"""按真乐器发声的道理算出来的几件：拨弦（尼龙吉他、爵士吉他、低音提琴）、电钢、长笛。

音色库一个音就是一段录音，同一个键每次都一样，慢歌里一听就像电子琴。这里每个音都现算：
弦是一圈延迟线，拨的位置、力度、松手都会改音色；电钢是小音叉在磁铁前面晃，敲重了会「咬」；长笛有气声和起头的那一口。
返回的都是一整轨立体声，还没定音量。notes 和 engine.font 一样：(秒, 秒, midi, 力度[, 从差几个半音滑进来])。"""
from . import live
from .engine import *
from .engine import _contour


@nb.njit(cache=True, fastmath=True)
def _string(f, exc, a, t60, off, toff):
    """一根弦。f 每个采样的音高，exc 拨下去那一下，a 每圈丢多少高频，t60 余音，off 松手的采样。"""
    n = len(f)
    M = 8192
    buf = np.zeros(M)
    y = np.zeros(n)
    x1 = 0.0
    for i in range(n):
        D = SR / f[i] - a
        k = int(D) - 1
        d = D - k                                           # 三次拉格朗日插值，滑音不出台阶
        p0, p1, p2, p3 = buf[(i - k) % M], buf[(i - k - 1) % M], buf[(i - k - 2) % M], buf[(i - k - 3) % M]
        r = (-(d - 1) * (d - 2) * (d - 3) / 6 * p0 + d * (d - 2) * (d - 3) / 2 * p1 - d * (d - 1) * (d - 3) / 2 * p2 + d * (d - 1) * (d - 2) / 6 * p3)
        g = 10 ** (-3.0 / (f[i] * (t60 if i < off else toff)))
        v = (1 - a) * r + a * x1
        x1 = r
        y[i] = g * v + (exc[i] if i < len(exc) else 0.0)
        buf[i % M] = y[i]
    return y


def pluck(notes, n, key, pos=.17, bright=4000, damp=.25, t60=3.0, toff=.09, nail=.3, slide=.05, vib=(5.2, 0, .35), spread=.35, seed=0):
    """拨一整轨弦。pos 拨在弦的几分之几，bright 指头多硬，nail 指甲那一声的比例。"""
    out = np.zeros((n, 2))
    g = rng("pluck", key, seed)
    for a0, du, m, v, *r in notes:
        i = max(0, int(a0 * SR))
        if i >= n:
            continue
        f0 = hz(m)
        T = float(np.clip(t60 * (220 / f0) ** .45, .4, 7))
        k = min(n - i, n_of(min(du, T) + .35))
        t = np.arange(k) / SR
        sl = r[0] if r else 0.0
        c = sl * np.exp(-t / (slide * .45)) + .06 * v * np.exp(-t / .03)      # 拨得重，头一下音会高一点点
        if vib[1]:
            c = c + vib[1] / 100 * np.clip((t - vib[2]) / .4, 0, 1) * np.sin(TAU * vib[0] * t + g.random() * 6)
        L_ = int(SR / f0)
        p = pos * (1 + .18 * g.normal())
        e = lp(g.standard_normal(L_ + 400) * np.r_[np.ones(L_), np.zeros(400)], min(16000, bright * (.45 + .9 * v)), 1)
        tri = np.interp(np.arange(L_ + 400), [0, max(2, p * L_), L_, L_ + 399], [0, 1, 0, 0])
        e = .55 * e / (np.abs(e).max() + 1e-9) + .6 * lp(np.diff(tri, prepend=0) * L_ * .16, bright, 1)
        q = max(1, int(p * L_))
        e[q:] -= .85 * e[:-q].copy()                       # 拨在哪儿，那儿的泛音就没有
        nz = lp(hp(g.standard_normal(260), 1800), 7000) * np.exp(-np.arange(260) / 60) * nail * v
        e[:260] += nz
        y = np.zeros((k, 2))
        off = n_of(du)
        for ch, (det, tt) in enumerate(((-.35, 1.0), (.35, .62))):           # 弦上下晃和左右晃，散得不一样快
            z = _string(f0 * 2 ** ((c + det / 100 * (1 + g.random())) / 12), e, damp * (1.15 - .3 * v), T * tt, off, toff)
            y[:, ch] = z
        y = np.stack([y[:, 0] * (.5 + spread / 2) + y[:, 1] * (.5 - spread / 2), y[:, 0] * (.5 - spread / 2) + y[:, 1] * (.5 + spread / 2)], 1)
        y[-400:] *= np.linspace(1, 0, 400)[:, None]
        out[i:i + k] += y * v ** 1.2
    return out


def body(x, modes, dry=.5):
    """琴箱：几个固定的共鸣叠在弦上。modes: [(Hz, Q, 比例), …]"""
    y = x * dry
    for f, q, g in modes:
        y = y + svf(x, np.full(len(x), float(f)), q, 1) * g
    return y


def squeak(notes, n, key, rate=.25):
    """换把位时指头蹭弦的那一声，很轻。"""
    g, out, last = rng("sq", key), np.zeros((n, 2)), None
    for a, du, m, v, *_ in sorted(notes):
        if last and a - last[0] > .4 and abs(m - last[1]) >= 2 and g.random() < rate:
            k = n_of(.05 + .06 * g.random())
            i = int((a - .07) * SR)
            if 0 < i < n - k:
                x = g.standard_normal(k) * np.hanning(k)
                out[i:i + k] += svf(st(x), np.linspace(1700, 2900, k) * (1 + .3 * g.random()), 5, 1) * .5
        last = (a, m)
    return out


def nylon(notes, n, key="ny"):
    x = pluck(notes, n, key, .22, 3300, .24, 3.4, .1, .3, .05, seed=1)
    y = body(x, [(98, 7, .8), (196, 6, .55), (288, 8, .3), (410, 8, .25), (560, 9, .2), (1150, 5, .15)], .75)
    return hp(y, 70) + squeak(notes, n, key) * np.abs(y).max() * .05


def archtop(notes, n, key="jz"):
    """空心爵士吉他，音色旋钮拧掉一半，接一个小电子管箱子。有录音就用录音（shinyguitar），没有再算。"""
    if live.ready():
        return peak(lp(hp(font(sorted(notes), n, 0, 26), 90), 7000, 2), 2400, .8, 2)
    x = pluck(notes, n, key, .27, 2600, .3, 4.0, .07, .12, .055, (5.0, 10, .35), .1, seed=2)
    x = body(x, [(180, 3, .5), (420, 3, .3), (900, 2.5, .3)], .8)
    x = sat(norm_(x) * 1.0, 1.9, .06)
    return peak(lp(hp(x, 90), 5200, 2), 2400, .8, 3)


def upright(notes, n, key="ub", mwah=.5):
    """低音提琴，指头拨。音头有木头声，后头有一点「呜」。"""
    x = pluck(notes, n, key, .3, 900, .42, 2.3, .06, .25, .045, (4.6, 6, .3), .0, seed=3)
    y = body(x, [(62, 3, .5), (105, 4, .8), (200, 4, .5), (330, 5, .35), (640, 3, .35)], .7)
    g = rng("thump", key)
    for a, du, m, v, *_ in notes:                                              # 指头离弦的那一下
        i, k = int(a * SR), n_of(.03)
        if 0 <= i < n - k:
            y[i:i + k] += (lp(g.standard_normal(k), 1400) * np.exp(-np.arange(k) / 300) * .10 * v)[:, None] * np.abs(x).max()
    y = norm_(y)
    return sat(y + mwah * .35 * svf(y, np.full(n, 520.0), 1.6, 1), 1.3)


def norm_(x):
    return x / (np.abs(x).max() + 1e-9)


def rhodes(notes, n, bpm=84, bark=1.0, trem=.2, key="rh"):
    """电钢：音叉在磁铁前头晃，磁场不是直的，敲重了就咬。出来接一个会左右颤的箱子。"""
    out = np.zeros((n, 2))
    g = rng("rh", key)
    for a0, du, m, v, *_ in notes:
        i = max(0, int(a0 * SR))
        if i >= n:
            continue
        v = float(np.clip(v * (1 + .1 * g.normal()), .1, 1))
        f = hz(m + .03 * g.normal())
        dec = 1.9 * (261 / f) ** .5
        k = min(n - i, n_of(min(du, 6) + .3))
        t = np.arange(k) / SR
        on = np.minimum(1, t / .0015)
        x = (.18 + .95 * v ** 1.4) * (np.sin(TAU * f * t) * (.72 * np.exp(-t / dec) + .28 * np.exp(-t / (dec * .25))))
        tn = v * (.10 * np.sin(TAU * f * 6.27 * t) * np.exp(-t / .07) + .035 * np.sin(TAU * f * 17.5 * t) * np.exp(-t / .025)) * (f * 17.5 < 16000)
        u = (x + .5 * tn) * 1.1 * bark + .32 + .05 * ((m * 7) % 5 - 2) / 2       # 每根音叉离磁铁的远近不一样
        w = np.exp(-u * u * 1.3)
        y = np.diff(w, prepend=w[0]) * SR / (TAU * f) + .25 * tn
        th = lp(g.standard_normal(min(k, 1800)), 420) * np.exp(-np.arange(min(k, 1800)) / 380) * .22 * v       # 木槌
        y[:len(th)] += th
        rel = np.where(t < du, 1, np.exp(-(t - du) / .055))
        y = y * on * rel
        y[-200:] *= np.linspace(1, 0, 200)
        p = (m - 62) / 60
        out[i:i + k] += (y * v ** .6)[:, None] * [np.cos((p + 1) * np.pi / 4), np.sin((p + 1) * np.pi / 4)]
    x = sat(norm_(hp(out, 60)) * 1.1, 1.5, .08)
    x = peak(shelf(lp(x, 5200), 200, -2.5, high=False), 1700, .7, 2)
    t = np.arange(n) / SR
    tr = trem * np.sin(TAU * bpm / 60 * t)[:, None]
    return chorus(x, .0012, .6, .3) * np.concatenate([1 + tr, 1 - tr], 1)


def flute(notes, n, key="fl", vib=(4.9, 13, .3)):
    """长笛：泛音的多少跟着力气走，气声从笛孔漏出来，每个音起头有一口气。"""
    f, amp, e = _contour([x[:4] for x in notes], n, .045, .035, .07, vib, .2, .95)
    g = rng("flute", key)
    kn = np.arange(0, n + 1102, 1102)
    wob = lambda d: np.interp(np.arange(n), kn, uniform_filter1d(g.standard_normal(len(kn)), 3)) * d
    f = f * 2 ** (wob(6) / 1200)
    t = np.arange(n) / SR
    trem = 1 + .13 * np.sin(TAU * vib[0] * t + 1.1) * uniform_filter1d((amp > .3).astype(float), n_of(.35)) + wob(.07)
    ph = TAU * np.cumsum(f) / SR
    lv = np.clip(amp * trem, 0, 1.3)
    y = np.zeros(n)
    for h, (a, pw) in enumerate(((1, 1), (.42, 1.6), (.20, 2.2), (.07, 2.8), (.035, 3.2), (.015, 3.6)), 1):
        y += a * lv ** pw * np.sin(h * ph + h * .7) * (f * h < 15000)
    nz = g.standard_normal((n, 2))
    air = svf(nz, np.clip(f * 2.0, 200, 9000), 1.2, 1) * .10 + hp(lp(nz, 9000), 2500) * .022
    ch = np.zeros(n)
    for a0, du, m, v, *_ in notes:
        i, k = int(a0 * SR), n_of(.07)
        if 0 <= i < n - k:
            ch[i:i + k] += np.exp(-np.arange(k) / 900) * np.minimum(1, np.arange(k) / 200) * v
    x = st(y) + air * (lv ** .8)[:, None] + svf(nz, np.clip(f * 3, 300, 9000), 2, 1) * ch[:, None] * .22
    return peak(lp(x, 9000), 3000, .7, 3.5)


def room(s, wet=.14, rt=.5):
    """几个人坐在同一间屋里：所有分轨过同一个小房间。"""
    for k in ("drums", "base", "qing", "mei", "he"):
        s.stems[k] = verb(s.stems[k], rt, wet, 6500, .007, 180, 21)


def loose(notes, key, t=.006, v=.14):
    """人手：每个音早一点晚一点、重一点轻一点，按得长短也不一样。"""
    g = rng("loose", key)
    return [(max(0, a + g.normal() * t), du * (1 + .08 * g.normal()), m, float(np.clip(vv * (1 + v * g.normal()), .1, 1)), *r) for a, du, m, vv, *r in notes]


def suitcase(s, seq, key="sc", late=.012, bark=1.2):
    """电钢接箱子。算出来的打底，录音的那层补一点真的脏。"""
    N = loose(s.notes(seq, key, late=late), key)
    a, b = (.45, 1.0) if live.ready() else (1.0, .4)                     # 录音的电钢好听，就让它打底，算出来的只添一点抖
    x = a * norm_(rhodes(N, s.n, s.bpm, bark, .16, key)) + b * norm_(font(N, s.n, 0, 4))
    x = peak(lp(sat(norm_(hp(x, 90)), 1.8, .07), 6500), 2600, .7, 3.5)
    return width(peak(x, 320, .8, -3), 1.45)


def fingers(s, seq, key="fb", prog=32, late=.0, soft=.4, sub=0.0):
    """贝斯：录音的一层是身子，算出来的一层让每个音都不一样，再并一条手机上听得见的中频。"""
    N = loose(s.notes(seq, key, late=late), key, .004)
    if live.ready():                                                   # 真贝斯自己就有身子和手指声
        x = comp(norm_(hp(font(N, s.n, 0, prog), 36)), -21, 3, .012, .12)
        return phone(peak(sat(norm_(x), 1.2), 95, .8, 1.5).mean(1))
    x = norm_(font(N, s.n, 0, prog)) + soft * norm_(upright(N, s.n, key))
    if sub:
        x = x + sub * norm_(mono_line([y[:4] for y in N], s.n, voices=1, cut=380, env=600, envd=.12, vib=(5, 0, 1), r=.05, a=.005, q=.7, s=.75))
    x = sat(norm_(x), 1.6)
    x = comp(hp(x, 36), -20, 3, .012, .12)
    grit = lp(hp(np.tanh(6 * norm_(x)), 280), 1300)
    return st(peak(x + grit * db(loud(x) - 11 - loud(grit)), 105, .8, 2.5).mean(1))


def kit(name, spread=.35, cut=(2500, 11000)):
    """真鼓的单发：轻的闷、重的亮，每一下音高差一点点，不会一模一样地重复。"""
    return lambda v, i: lp(shot(name, spread * (((i * 5) % 7) - 3) / 3), cut[0] + (cut[1] - cut[0]) * v ** 1.5)
