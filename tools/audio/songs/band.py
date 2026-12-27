"""一支真乐队的录音棚：过音箱的电吉他、扫弦的木吉他、真鼓、管风琴。

合成器那几件（engine.py）写出来的歌，听音模型一律说是「电子、合成器」。这里的声音按乐队录音的顺序走：
弦先弹出一条干的（real.py 的弦），进单块、箱头、箱体（箱头用 guitarix，照电子管电路算；箱体是自己写的频响）；左右各录一遍，不是同一条复制过去；
鼓是一套真鼓的单发，力度分层，全套再过同一间屋子。

另外要系统里有：lv2apply 、guitarix 的 LV2 插件、hydrogen 的鼓组
    apt install lilv-utils guitarix-lv2 hydrogen-drumkits
插件只是工具，算出来的声音不带它们的许可；鼓组是 Colombo（GPL，写明了用进曲子里不传染）。
"""
import subprocess
import tempfile
from pathlib import Path

from . import live
from .engine import *
from .real import body, loose, norm_, pluck
from .theme import L

KIT = Path("/usr/share/hydrogen/data/drumkits/ColomboAcousticDrumkit")
GX = "http://guitarix.sourceforge.net/plugins/"


def lv2(x, uri, **ctl):
    """整条过一个 LV2 插件。单声道的插件给单声道，立体声的给立体声。插件自己的延迟都在 1 毫秒上下，不管它。"""
    with tempfile.TemporaryDirectory() as d:
        a, b = Path(d) / "a.wav", Path(d) / "b.wav"
        sf.write(a, x.astype(np.float32), SR, subtype="FLOAT")
        cmd = ["lv2apply", "-i", str(a), "-o", str(b)]
        for k, v in ctl.items():
            cmd += ["-c", k, str(float(v))]
        r = subprocess.run(cmd + [uri], capture_output=True, text=True)
        if r.returncode or not b.exists():
            raise RuntimeError("插件 %s 没跑成：%s" % (uri, r.stderr[-300:]))
        y, _ = sf.read(b, dtype="float64")
    y = np.nan_to_num(y)
    return y[:len(x)] if len(y) >= len(x) else np.pad(y, [(0, len(x) - len(y))] + [(0, 0)] * (y.ndim - 1))


# ------------------------------------------------------------ 吉他 ----

OPEN = (40, 45, 50, 55, 59, 64)
FRETS = {  # 六根弦按在第几品，x 不弹。都是真的按得下去的把位
    "D": "xx0232", "Dsus2": "xx0230", "D6/9": "xx0200", "Dmaj7": "xx0222", "D5": "x577xx", "D/F#": "2x0232", "Dhi": "x57775",
    "G": "320033", "Gmaj7": "320002", "Gadd9": "3x0203", "G5": "355xxx", "Ghi": "355433", "G6": "320000",
    "Em": "022000", "Em7": "022030", "Em9": "022032", "Emhi": "x79987",
    "A": "x02220", "Asus2": "x02200", "A7sus4": "x02030", "A5": "577xxx", "Asus4": "x02230", "A/C#": "x42220", "Ahi": "577655", "A7": "x02020", "A13sus": "x02032",
    "Bm": "x24432", "Bm7": "x20202", "Bm11": "x20200", "B5": "x244xx", "Bmhi": "799777",
    "F#m": "244222", "F#m7": "242222", "F#5": "244xxx", "Cadd9": "x32030", "C": "x32010", "Bb": "x13331", "F#7": "242322", "E7": "020100", "E": "022100",
    "Gmaj9": "3x0202", "Dmaj9": "xx0220", "A13": "x02022",
    "Gm6": "3x2333", "B7": "x21202", "Bm9": "x20222",
}


def fret(name):
    """和弦名 → [(第几根弦, midi)]，低音弦在前。"""
    out, i, t = [], 0, FRETS[name]
    for i, c in enumerate(t):
        if c != "x":
            out.append((i, OPEN[i] + int(c)))
    return out


def strum(chords, pat, vel=.8, step=.5, strings=(0, 5), gap=.011, seed=0, choke=False):
    """扫弦谱 → 音。chords: [(拍, 拍数, 和弦名)]；pat 每 step 拍一个字：
    D 往下扫、U 往上带（只带高的几根）、d u 轻的、B 只拨低音弦、x 捂住弦闷扫、. 不动（弦接着响）、- 收住。
    一根弦响到它下一回被碰为止，和真吉他一样。返回 (拍, 拍数, midi, 力度, 弦, 闷不闷)。"""
    g = rng("strum", seed)
    ev = []
    for b, du, name in chords:
        fr = [(i, m) for i, m in fret(name) if strings[0] <= i <= strings[1]]
        for k in range(int(round(du / step))):
            at = b + k * step
            c = pat[int(round(at / step)) % len(pat)]
            if c == ".":
                continue
            if c == "-":
                ev += [(at, i, None, 0, False) for i, _ in fr]
                continue
            up = c in "Uu"
            v = vel * (1.0 if c in "DU" else .85 if c == "B" else .62) * (.86 if up else 1) * (1.08 if at % 4 == 0 else 1)
            hit = fr[:1] if c == "B" else fr[-4:] if up else fr if c in "Dx" else fr[:4]
            for j, (i, m) in enumerate(hit[::-1] if up else hit):
                ev.append((at + j * gap * (1.3 if c in "du" else 1) * (.8 + .4 * g.random()), i, m, v * (1 - .03 * j) * (1 + .07 * g.normal()), c == "x"))
        if choke:
            ev += [(b + du - .02, i, None, 0, False) for i in range(6)]
    out = []
    for i in range(6):
        e = sorted(x for x in ev if x[1] == i)
        for a, z in zip(e, e[1:] + [(max(b + du for b, du, _ in chords), i, None, 0, False)]):
            if a[2] is not None:
                out.append((a[0], .06 if a[4] else max(.05, z[0] - a[0] - .005), a[2], float(np.clip(a[3], .05, 1)), i, a[4]))
    return sorted(out)


def di(s, seq, key, tone=.5, take=0, damp=.12, t60=4.5):
    """电吉他的干声：弦 + 拾音器。take 换一遍：时间、力度、音高都差一点，左右各录一遍才宽。"""
    N = [(max(0, s.t(a) + 0), max(.03, s.t(a + d) - s.t(a)), m, v) for a, d, m, v, *_ in seq]
    mute = [x[5] if len(x) > 5 else False for x in seq]
    slide = [x[4] if len(x) == 5 else 0.0 for x in seq]
    N = [(*n, sl) for n, sl in zip(loose(N, (key, take), .004, .08), slide)]
    y = pluck([n for n, q in zip(N, mute) if not q], s.n, (key, take), .13 + .05 * tone, 3000 + 4500 * tone, damp, t60, .05, .5, .05, (5.3, 9, .4), .1, seed=11 + take)
    if any(mute):
        y = y + pluck([n for n, q in zip(N, mute) if q], s.n, (key, take, "x"), .2, 2600, .7, .25, .03, .8, .05, (5, 0, 1), .1, seed=17 + take) * 1.3
    x = y.mean(1)
    return norm_(peak(lp(hp(x, 75), 6500 + 2500 * tone), 2600, 1.1, 1.5))


CAB = {  # 箱体加话筒的频响：(Hz, dB)。量过的箱子都是这个脾气：一百赫兹鼓一下，中间凹，三千赫兹冲出来，五千往上断崖
    "4x12": ((40, -26), (70, -6), (110, 4), (200, 1), (420, -1), (800, 0), (1500, 1), (2600, 3), (3600, 1), (4700, -5), (6000, -18), (8500, -32), (16000, -55)),
    "2x12": ((40, -24), (75, -6), (120, 3), (250, 0), (500, 0), (1000, 0), (2200, 1.5), (3500, 2), (5000, -3), (6800, -13), (9500, -28), (16000, -48)),
    "1x12": ((40, -30), (90, -5), (150, 3), (300, 1), (700, 0), (1500, 2), (2500, 4), (3800, 1), (5000, -8), (7500, -26), (16000, -55)),
}


@lru_cache(maxsize=8)
def _cab(name, seed=0):
    """频响 → 最小相位的脉冲。加一点细碎的起伏：纸盆分割振动，和话筒离箱子那点距离。"""
    N = 4096
    f = np.fft.rfftfreq(N, 1 / SR)
    c = np.interp(np.log(np.maximum(f, 20)), np.log([p[0] for p in CAB[name]]), [p[1] for p in CAB[name]])
    g = rng("cab", name, seed)
    w = np.interp(np.log2(np.maximum(f, 20)), np.linspace(4, 14.5, 90), g.normal(0, 1.7, 90))
    lm = (c + w * np.clip((f - 300) / 1200, 0, 1)) * np.log(10) / 20
    cep = np.fft.irfft(lm)
    cep[1:N // 2] *= 2
    cep[N // 2 + 1:] = 0
    ir = np.fft.irfft(np.exp(np.fft.rfft(cep)))[:1600]
    return ir * np.r_[np.ones(1100), np.linspace(1, 0, 500)]


def amp(x, kind="clean", drive=0.0, side=0):
    """箱头加箱体，单声道进出。clean 亮而干净，crunch 重弹才咬，drive 一直是满的，chump 小电子管箱子。"""
    x = norm_(x)
    if kind == "clean":
        y = lv2(x * .30 * db(drive), GX + "gx_alembic#alembic", bass=.45, middle=.4, treble=.62, volume=.6)
        cab = "2x12"
    elif kind == "chump":
        y = lv2(x * .35 * db(drive), GX + "gx_redeye#chump", Gain=.45, Tone=.5, Volume=.5)
        cab = "1x12"
    elif kind == "crunch":
        y = lv2(x * .35 * db(drive), GX + "gx_jcm800pre_#_jcm800pre_", P6v=.5, Bass=.45, Middle=.6, Treble=.55, GAIN=0, WET_DRY=100)
        cab = "2x12"
    else:
        y = lv2(x * .5 * db(drive), GX + "gxts9#ts9sim", fslider0_=-6, fslider1_=500, fslider2_=.5)
        y = lv2(norm_(y) * .8, GX + "gx_jcm800pre_#_jcm800pre_", P6v=.75, Bass=.45, Middle=.62, Treble=.55, GAIN=4, WET_DRY=100)
        cab = "4x12"
    y = hp(y - y.mean(), 60)
    return norm_(hp(fftconvolve(y, _cab(cab, side))[:len(x)], 85))


def guitars(s, seq, key, kind="crunch", tone=.6, wide=.85, drive=0.0, seq2=None, **kw):
    """左右各弹一遍、各过一个箱子。seq2 给另一只手别的把位更宽。"""
    l = amp(di(s, seq, key, tone, 0, **kw), kind, drive, 0)
    r = amp(di(s, seq2 or seq, key, tone * .9, 1, **kw), kind, drive, 1)
    return pan(l, -wide) + pan(r, wide)


def steel(s, seq, key, take=0, twelve=False):
    """木吉他：钢弦的弦振动过琴箱，和音色库的录音叠着，扫弦才有木头和拨片的声音。"""
    N = loose([(max(0, s.t(a)), max(.03, s.t(a + d) - s.t(a)), m, v) for a, d, m, v, *_ in seq], (key, take), .003, .08)
    mute = [x[5] if len(x) > 5 else False for x in seq]
    ring = [n for n, q in zip(N, mute) if not q]
    x = pluck(ring, s.n, (key, take), .16, 7500, .10, 5.0, .06, .8, .05, (5, 0, 1), .3, seed=21 + take)
    if any(mute):
        x = x + pluck([n for n, q in zip(N, mute) if q], s.n, (key, take, "x"), .2, 4500, .6, .22, .03, 1.4, .05, (5, 0, 1), .2, seed=27 + take)
    x = body(x, [(105, 6, .7), (205, 5, .5), (390, 6, .25), (620, 6, .15), (3200, 1.5, .25)], .85)
    y = norm_(peak(hp(x, 80), 250, .8, -2)) + .75 * norm_(font([(a, d, m, v * .85) for a, d, m, v in ring], s.n, 8 if twelve else 0, 25, ch_n=12))
    return norm_(y)


def wood(s, seq, key, take=0):
    """一把真的古典吉他（尼龙弦，录音）；捂住弦闷扫的那几下录音里没有，还用算出来的钢弦。没有录音就退回 steel。"""
    if not live.ready():
        return steel(s, seq, key, take)
    mute = [x for x in seq if len(x) > 5 and x[5]]
    N = loose([(max(0, s.t(a)), max(.03, s.t(a + d) - s.t(a)), m, v) for a, d, m, v, *r in seq if not (len(r) > 1 and r[1])], (key, take), .003, .08)
    y = norm_(font(N, s.n, 0, 24))
    if mute:
        x = pluck([(s.t(a), .06, m, v) for a, _, m, v, *_ in mute], s.n, (key, take, "x"), .2, 4500, .6, .22, .03, 1.4, .05, (5, 0, 1), .2, seed=27 + take)
        y = y + x * .5 / (np.percentile(np.abs(x), 99.9) + 1e-9) * np.percentile(np.abs(y), 99.5)
    return norm_(peak(hp(y, 75), 3000, .8, 2))


def acoustics(s, seq, key, wide=.7, seq2=None, twelve=False):
    return pan(steel(s, seq, key, 0).mean(1), -wide) + pan(steel(s, seq2 or seq, key, 1, twelve).mean(1), wide)


# ------------------------------------------------------------ 鼓 ----

LAYERS = {  # 一件鼓从轻到重
    "k": ["bassdrum-4mics-br-stereo-soft2", "bassdrum-4mics-br-stereo-soft4", "bassdrum-4mics-br-stereo-normal3"],
    "s": ["snare-opaque-normal-mic-normal_shot3", "snare-opaque-normal-mic-normal_shot2", "snare-opaque-2mics_normal-shot1", "snare-opaque-normal-mic-rimshot7", "snare-opaque-normal-mic-rimshot2"],
    "rim": ["stick-rim-9"], "h": ["hihat-closed-1", "hihat-closed-4", "hihat-closed-6"], "hh": ["hihat-semi-open-1", "hihat-semi-open-2"],
    "o": ["hihat-open-1", "hihat-open-4", "hihat-open-5"], "r": ["crash20i__ride4", "crash16i__ride2"], "bell": ["crash20i__ride-cup1", "crash16i__ride_cup4"],
    "c": ["crash16i__crash1"], "c2": ["crash20i__crash"],
}
SEAT = dict(k=0, s=.04, rim=.08, h=.38, hh=.38, o=.38, r=-.45, bell=-.45, c=.5, c2=-.6)     # 坐在鼓手后头看


@lru_cache(maxsize=256)
def one_shot(name, semis=0.0):
    x, sr = sf.read(KIT / (name + ".flac"), always_2d=True)
    x = st(x[:, 0]) if x.shape[1] == 1 else x
    if sr != SR:
        x = resample_poly(x, SR, sr, axis=0)
    m = np.abs(x).max(1)
    x = x[max(0, int(np.argmax(m > m.max() * .04)) - 30):]
    if semis:
        t = np.arange(0, len(x) - 1, 2 ** (semis / 12))
        x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    return x / np.abs(x).max() * np.minimum(1, np.arange(len(x))[::-1] / 400)[:, None]


def drums(s, ev, key="kit", tune=0.0, room=.22, rt=.5, squash=.35, bright=0.0, only=None):
    """一整套鼓一起录。ev: {件: [(拍, 力度), …]}，件的名字见 LAYERS，另有 t1 t2 t3（音色库的通鼓）、sh 沙锤、tb 铃鼓。
    轻的和重的是两段不同的录音，不是一段调音量；踩镲一合，前面开着的就断。"""
    if live.ready():
        return live_drums(s, {k: v for k, v in ev.items() if not only or k in only}, key, room, rt, squash, bright, tune)
    g = rng(s.name, key)
    out = s.buf()
    hats = sorted((bt, k, v) for k in ("h", "hh", "o") for bt, v in ev.get(k, []))
    nxt = {(a[0], a[1]): b[0] for a, b in zip(hats, hats[1:])}
    lev = dict(k=1.0, s=.95, rim=.5, h=.30, hh=.34, o=.34, r=.34, bell=.3, c=.55, c2=.6)
    for k, seq in ev.items():
        if k in ("t1", "t2", "t3", "sh", "tb") or only and k not in only:
            continue
        b = s.buf()
        for i, (bt, v) in enumerate(sorted(seq)):
            v = float(np.clip(v * (1 + .05 * g.normal()), .05, 1))
            L_ = LAYERS[k]
            j = min(len(L_) - 1, int(v * len(L_) * .999))
            if v > .9 and len(L_) > 3 and i % 2:
                j -= 1
            x = one_shot(L_[j], tune + (((i * 7) % 5) - 2) * .07)
            t0 = max(0, s.t(bt) + g.normal() * s.human * .7)
            if (bt, k) in nxt:
                n = max(400, int((s.t(nxt[bt, k]) - s.t(bt)) * SR))
                if n < len(x):
                    x = x[:n + 600] * np.r_[np.ones(min(n, len(x))), np.linspace(1, 0, 600)][:len(x[:n + 600])][:, None]
            s.add(b, t0, lp(x, 5000 + 13000 * v) if k in "sk" and v < .6 else x, v ** 1.25)
        out += pan(b, SEAT[k]) * lev[k]
    extra = [(bt, .3, {"t1": 48, "t2": 45, "t3": 41, "sh": 70, "tb": 54}[k], v) for k in ("t1", "t2", "t3", "sh", "tb") for bt, v in ev.get(k, []) if not only or k in only]
    if extra:
        out += norm_(font(s.notes(extra, key + "x"), s.n, 128, 8)) * (.55 if any(k in ev for k in ("t1", "t2", "t3")) else .2)
    wetb = verb(out, rt, 1.0, 7500, .012, 160, 31, only=True)
    y = out + wetb * room * 1.6
    q = comp(norm_(y), -26, 6, .004, .09)                           # 并一条压狠的：鼓皮的余音和屋子都出来
    y = norm_(y) + squash * norm_(q)
    y = shelf(peak(peak(y, 380, .9, -1.5), 72, .9, 3.5), 4500, -3)
    return shelf(y, 7000, bright) if bright else y


def live_drums(s, ev, key, room, rt, squash, bright, tune):
    """真录音的那一套（live.kit），照流行歌的规矩收拾：底鼓底下垫一颗短的正弦、上头提出鼓槌声，军鼓提鼓皮和沙带，镲片往前请，再并一条压狠的。"""
    k, sn, top = live.kit(s, ev, key, room)
    r = 2 ** (tune / 12)
    sub = s.hits(ev.get("k", []), lp(kick(47 * r, 120 * r, .03, .17, .05, 1.4), 900), key + "sub", human=0)
    k = peak(peak(shelf(peak(hp(k, 34), 88, 1.2, -4), 2500, 9), 300, .9, -4), 3600, .9, 5)
    k = k + sub * .5 * np.abs(k).max() / max(1e-9, np.abs(sub).max())
    sn = shelf(peak(peak(hp(sn, 95), 210, .9, 1.5), 620, 1.0, -3), 3800, 8)
    top = shelf(hp(top, 90 if any(x in ev for x in ("t1", "t2", "t3")) else 260), 6000, 3)
    out = k * db(-3) + sn * db(1) + top * db(8)
    y = norm_(out) + (norm_(verb(out, rt, 1.0, 8000, .012, 180, 31, only=True)) * room * .35 if room > .3 else 0)
    y = norm_(y) + squash * .8 * norm_(comp(norm_(y), -26, 6, .004, .09))
    return shelf(y, 7000, bright) if bright else y


def fill(bar, kind=0, v=.85):
    """句尾一小节的过门 → 各件的 (拍, 力度)。"""
    o = bar * 4
    if kind == 0:                 # 后两拍军鼓走到通鼓
        return {"s": [(o + 2, v), (o + 2.25, v * .6), (o + 2.5, v * .8)], "t1": [(o + 3, v), (o + 3.25, v * .8)], "t3": [(o + 3.5, v), (o + 3.75, v)], "k": [(o + 2, .7), (o + 3, .7)]}
    if kind == 1:                 # 一整小节往下滚
        return {"s": [(o + i * .25, v * (.5 + .06 * i)) for i in range(6)], "t1": [(o + 1.5 + i * .25, v) for i in range(4)], "t2": [(o + 2.5 + i * .25, v) for i in range(3)], "t3": [(o + 3.25 + i * .25, v) for i in range(3)],
                "k": [(o + i, .7) for i in range(4)]}
    return {"s": [(o + 3, v), (o + 3.5, v), (o + 3.75, v)], "k": [(o + 2.5, .7)]}


def merge(*evs):
    out = {}
    for e in evs:
        for k, v in e.items():
            out.setdefault(k, []).extend(v)
    return out


# ------------------------------------------------------------ 别的 ----

def organ(s, seq, key="org", prog=16, fast=True, drive=.35):
    """拉杆风琴过会转的喇叭。"""
    x = font(s.notes(seq, key, human=.004), s.n, 0, prog)
    x = sat(norm_(x), 1 + 2 * drive)
    return norm_(leslie(x.mean(1), 6.6 if fast else .75))


def leslie(x, hz_):
    """会转的喇叭：高音号角和低音鼓分开转，转过来音高声音都往上抬，两支话筒对着站。"""
    t = np.arange(len(x)) / SR
    lo = lp(x, 800)
    out = np.zeros((len(x), 2))
    for y, r, dp, am in ((x - lo, hz_, .00032, .32), (lo, hz_ * .87, .00012, .16)):
        for c in (0, 1):
            ph = TAU * r * t + c * np.pi * .8
            out[:, c] += np.interp(t - .002 - dp * np.sin(ph), t, y) * (1 - am + am * np.cos(ph))
    return out


def pbass(s, seq, key="pb", prog=33, dirt=1.6, pick=.25):
    """乐队的贝斯：录音的身子，弦的音头，过小电子管箱子，留一点中频给手机。"""
    N = loose(s.notes(seq, key), key, .003, .06)
    if live.ready():
        x = norm_(comp(norm_(hp(font(N, s.n, 0, prog).mean(1), 34)), -22, 3.5, .012, .12))
        g = norm_(hp(amp(lp(x.mean(1), 4000), "chump"), 300))
        return phone(peak(peak(norm_(sat(x, 1 + .2 * dirt).mean(1)) + .22 * g, 78, .8, 2), 250, .9, -1.5))
    x = norm_(font(N, s.n, 0, prog)) + pick * norm_(pluck(N, s.n, key, .14, 2600, .3, 2.6, .05, .6, .05, (5, 0, 1), .0, seed=5))
    x = sat(comp(norm_(hp(x, 34)), -20, 3.5, .012, .12), dirt)
    m = x.mean(1)
    g = amp(lp(m, 4000), "chump")
    y = norm_(m) + .35 * norm_(hp(g, 300))
    return st(peak(y, 75, .8, 3.5))


def bow(s, seq, key, prog=40, bank=0, bright=2.0, late=0.0, slide=True):
    """连着的真乐器：长音从低半音滑进来、晚一点才揉。"""
    N = s.notes(seq, key, late=late, leg=1.02)
    N = [(a, d, m, v, *(r or ((-.6,) if slide and d > .8 else ()))) for a, d, m, v, *r in N]
    x = font(N, s.n, bank, prog, vib=(5.2, 11, .32), slide_t=.05)
    return peak(hp(x, 150), 2800, .8, bright)


# ------------------------------------------------------------ 谱子的零件 ----

ROOT = {"D/F#": 30, "A/C#": 37}


def chords(rows, at=0, beats=4):
    """[["G", "A"], ["F#m"], …] 一行一小节 → [(拍, 拍数, 贝斯, 手, 名)]，和 theme.prog 一个样子，手上按的是真的把位。"""
    out = []
    for i, r in enumerate(rows):
        k = beats / len(r)
        for j, name in enumerate(r):
            fr = [m for _, m in fret(name)]
            low = ROOT.get(name, 28 + (fr[0] - 28) % 12)
            out.append((at + i * beats + j * k, k, low, fr[-4:], name))
    return out


def bars_of(ch, bars, beats=4):
    """挑出落在这些小节里的和弦 → (拍, 拍数, 名)，给 strum、picking 用。"""
    return [(b, du, nm) for b, du, _, _, nm in ch if int(b // beats) in bars]


def picking(chs, pat, vel=.6, step=.5, ring=2.0):
    """指弹：pat 一格一个：b 低音弦，2 3 4 第几高的弦（1 是最高的那根），p 低音加最高弦一起捏，. 空着。"""
    out = []
    for b, du, name in chs:
        fr = fret(name)
        for k in range(int(round(du / step))):
            at = b + k * step
            c = pat[int(round(at / step)) % len(pat)]
            if c == ".":
                continue
            low = fr[0] if k == 0 or len(fr) < 5 else fr[1]
            hit = [low] if c == "b" else [low, fr[-1]] if c == "p" else [fr[-min(int(c), len(fr))]]
            for i, m in hit:
                out.append((at, min(ring, b + du - at + .3), m, vel * (1.15 if at % 2 == 0 else .92) * (1.05 if (i, m) == fr[-1] else 1), i, False))
    return out


def groove(bars, pats, beats=4, step=.5):
    """一小节的鼓谱重复到这些小节上。pats: {件: "9..5..9."}，一格一个力度（1~9），. 不打。"""
    out = {}
    for b in bars:
        for k, p in pats.items():
            out.setdefault(k, []).extend((b * beats + i * step, int(c) / 9) for i, c in enumerate(p) if c != ".")
    return out


def under(seq, at=0, vel=.6):
    """「合」：副歌旋律底下跟着走的和音，三度六度，都落在和弦里。"""
    to = {3: (1, 0), 1: (6, -1), 2: (7, -1), 5: (3, 0), 6: (3, 0), 7: (5, 0)}
    return L([(b, d, to[g][0], o + to[g][1]) for b, d, g, o in seq], at, vel=vel)
