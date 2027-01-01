"""「现在」（2010 年以后）街上的曲子和电子声。全是现写现算的，没用谁的歌、谁的提示音。

    python3 -m songs.now [哪几样]        # 在 tools/audio 里跑，出 client/audio/amb/*.ogg，记进 manifest.json

square_now   广场舞：拉杆音箱里放的舞曲，一分钟 130 拍，旋律是主题那几个字「3 5 6」改的
run_song     大课间跑操：操场大喇叭里的快歌，一分钟 168 拍，一步一拍正好跑
mall_now     商场里放的：软和的浩室，木琴和电钢，112 拍
chime_now    学校的音乐铃，代替电铃
ring_now     手机铃声
bike_open    共享单车开锁：嘀嘀，锁舌弹开
ebike_horn   电动车的喇叭；ebike_arm 上锁时叫的两声；scan 扫码枪
"""
from pathlib import Path

from .band import chords, drums, groove
from .engine import *
from .palette import norm
from .street import wrap
from .theme import P, prog

TUNE_A = [(0, 1, 3, 0), (1, 1, 5, 0), (2, 1.5, 6, 0), (3.5, .5, 6, 0), (4, 1, 1, 1), (5, 1, 6, 0), (6, 2, 5, 0), (8, 1, 3, 0), (9, 1, 5, 0), (10, 1, 6, 0), (11, 1, 1, 1), (12, 3, 6, 0),
          (16, 1, 2, 1), (17, 1, 2, 1), (18, 1, 1, 1), (19, 1, 6, 0), (20, 1, 5, 0), (21, 1, 6, 0), (22, 2, 1, 1), (24, 1, 6, 0), (25, .5, 5, 0), (25.5, .5, 3, 0), (26, 1, 2, 0), (27, 1, 3, 0), (28, 3, 6, -1)]
TUNE_B = [(0, 1.5, 3, 1), (1.5, .5, 3, 1), (2, 1, 2, 1), (3, 1, 1, 1), (4, 1.5, 2, 1), (5.5, .5, 1, 1), (6, 2, 6, 0), (8, 1.5, 1, 1), (9.5, .5, 1, 1), (10, 1, 6, 0), (11, 1, 5, 0), (12, 1, 6, 0), (13, 1, 5, 0), (14, 2, 3, 0),
          (16, 1.5, 3, 1), (17.5, .5, 3, 1), (18, 1, 2, 1), (19, 1, 1, 1), (20, 1, 2, 1), (21, 1, 3, 1), (22, 2, 5, 1), (24, 1, 3, 1), (25, 1, 2, 1), (26, 1, 1, 1), (27, 1, 2, 1), (28, 3, 6, 0)]


def box(x, lo, hi, drive, wet, rt, hump=()):
    """从哪种喇叭里出来：收窄、垫一点它自己的鼓包、推一推、带一点那儿的回声。"""
    y = lp(hp(x, lo), hi)
    for f, g in hump:
        y = peak(y, f, 1.0, g)
    y = np.tanh(y / np.sqrt(np.mean(y ** 2)) * .2 * drive) / drive
    return verb(st(y), rt, wet, 5000).mean(1)


def square():
    bars = 16
    s = Song(130, bars, tail=2, name="square_now", human=0)
    rows = [["Bm"], ["G"], ["D"], ["Bm"], ["G"], ["D"], ["A"], ["Bm"]] + [["G"], ["Em"], ["A"], ["Bm"], ["G"], ["A"], ["F#"], ["Bm"]]
    ch = prog(rows)
    tune = [(b, d * .92, P(x, o), .85) for b, d, x, o in TUNE_A] + [(32 + b, d * .92, P(x, o), .9) for b, d, x, o in TUNE_B]
    k = s.hits([(b, 1) for b in range(bars * 4)], kick(52, 210, .03, .22, .5, 2.4), "k", human=0)
    c = s.hits([(b, 1) for b in range(1, bars * 4, 2)], clap(.14), "c", human=0)
    h = s.hits([(b + .5, .8) for b in range(bars * 4)] + [(b + .25 * q, .35) for b in range(bars * 4) for q in (1, 3)], lambda v, i: hat(.05, 7000, i % 3), "h", human=0)
    bs = [(b + .5 * q, .2 if q % 2 else .15, r + (12 if r < 31 else 0) + (12 if q % 2 else 0), .9 if q % 2 else .5) for b, du, r, _, _ in ch for q in range(int(du * 2))]
    bass = s.play(bs, lambda m, d, v: synth(m, d, v, 2, 8, .1, 1, 400, 2200, .08, 1.1, .002, .1, .5, .03), "b", human=0)
    ld = mono_line(s.notes(tune, "l"), s.n, .035, 5, 14, .4, 0, 2400, 3800, .3, .9, .006, .08, (5.6, 24, .2), s=.9)
    ld2 = mono_line(s.notes([(b, d, m + 12, v) for b, d, m, v in tune if b >= 32], "l2"), s.n, .03, 2, 6, .2, 1, 3000, 2500, .2, .8, .004, .06, (5.6, 18, .2), s=.9)
    st_ = [(b + .5 + q, .22, m, .7) for b, du, _, hh, _ in ch for q in range(int(du)) for m in hh[-3:]]
    stab = s.play(st_, lambda m, d, v: synth(m + 12, d, v, 5, 18, .5, 0, 1800, 3000, .08, 1, .003, .1, .4, .05), "st", human=0)
    an = [(28 + i * .25, .2, P([6, 1, 2, 3][i % 4], 0 if i % 4 == 0 else 1) + 12 * (i // 8), .6) for i in range(16)]       # 换段前往上跑一串
    run = s.play(an, lambda m, d, v: synth(m, d, v, 2, 6, .2, 1, 3000, 2000, .05, 1, .002, .08, .3, .03), "r", human=0)
    y = norm(k) * db(0) + norm(c) * db(-7) + norm(h) * db(-15) + norm(bass) * db(-3) + norm(pingpong(ld, s.t(.75), .3, .2)) * db(0) + norm(ld2) * db(-9) + norm(stab) * db(-9) + norm(run) * db(-10)
    return wrap(box(y.mean(1), 70, 9500, 2.2, .12, .8, ((130, 4), (2600, 3))), n_of(bars * 4 * 60 / 130)), True


def run():
    bars = 24
    s = Song(168, bars, tail=2, name="run_song", human=.002)
    rows = ([["D"], ["A"], ["Bm"], ["G"]] * 2 + [["G"], ["A"], ["D"], ["Bm"], ["G"], ["A"], ["D"], ["D"]] + [["Bm"], ["G"], ["D"], ["A"], ["Bm"], ["G"], ["A"], ["A"]])
    ch = chords(rows)
    a = [(0, 2, 5, 0), (2, 1, 3, 0), (3, 1, 5, 0), (4, 3, 2, 1), (8, 2, 1, 1), (10, 1, 7, 0), (11, 1, 6, 0), (12, 3, 5, 0), (16, 2, 5, 0), (18, 1, 3, 0), (19, 1, 5, 0), (20, 2, 2, 1), (22, 2, 3, 1), (24, 2, 1, 1), (26, 2, 2, 1), (28, 3.5, 1, 1)]
    b_ = [(0, 1.5, 2, 1), (1.5, 1.5, 3, 1), (3, 1, 5, 1), (4, 3, 3, 1), (8, 2, 3, 1), (10, 2, 1, 1), (12, 3, 6, 0), (16, 1.5, 2, 1), (17.5, 1.5, 3, 1), (19, 1, 5, 1), (20, 2, 6, 1), (22, 2, 5, 1), (24, 3, 3, 1), (27, 1, 2, 1), (28, 3.5, 1, 1)]
    c_ = [(0, 3, 6, 0), (3, 1, 1, 1), (4, 3, 2, 1), (8, 3, 3, 1), (11, 1, 2, 1), (12, 3.5, 2, 1), (16, 3, 6, 0), (19, 1, 1, 1), (20, 3, 2, 1), (24, 4, 3, 1), (28, 3.5, 2, 1)]
    tune = [(i * 32 + b, d * .95, P(x, o), .85) for i, part in enumerate((a, b_, c_)) for b, d, x, o in part]
    ld = mono_line(s.notes(tune, "l"), s.n, .03, 5, 14, .5, 0, 2600, 3600, .3, .8, .005, .1, (5.5, 16, .25), s=.9)
    br = font(s.notes(tune, "br"), s.n, 0, 61)
    bs = [(b + .5 * q, .24, r + (12 if r < 31 else 0), .85) for b, du, r, _, _ in ch for q in range(int(du * 2))]
    bass = font(s.notes(bs, "bs"), s.n, 0, 34)
    gt = [(b + .5 * q, .3, m - 12 if m > 64 else m, .8 if q % 4 == 0 else .55) for b, du, _, hh, _ in ch for q in range(int(du * 2)) for m in hh[1:3]]
    gtr = font(s.notes(gt, "g"), s.n, 0, 29)
    kit = drums(s, groove(range(bars), {"k": "6.5.6.5.", "s": "..6...6.", "h": "5.5.5.5."}), room=.15, rt=.3)
    y = norm(ld) * db(-1) + norm(br) * db(-3) + norm(bass) * db(-3) + norm(gtr) * db(-9) + norm(kit) * db(-2)
    y = box(y.mean(1), 260, 5200, 2.2, .14, 1.2, ((1300, 2),))
    y = np.concatenate([y, np.zeros(SR)])
    for late, g in ((.19, .2), (.37, .09)):                              # 隔着操场一先一后
        k = n_of(late)
        y[k:] += lp(y[:-k].copy(), 2200) * g
    return wrap(y, n_of(bars * 4 * 60 / 168)), True


def mall():
    bars = 16
    s = Song(112, bars, tail=3, name="mall_now", human=.004)
    ch = prog([["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Gmaj9"], ["A13sus"], ["Dmaj9"], ["Dmaj9"]] * 2)
    k = s.hits([(b, 1) for b in range(bars * 4)], kick(50, 170, .03, .18, .15, 1.3), "k", human=0)
    c = s.hits([(b, 1) for b in range(1, bars * 4, 2)], clap(.1), "c")
    h = s.hits([(b + .5, .8) for b in range(bars * 4)], lambda v, i: hat(.04, 8000, i % 3), "h")
    sh = s.hits([(b * .25, .5 + .3 * (b % 4 == 2)) for b in range(bars * 16)], lambda v, i: shaker(.04, i % 4), "sh")
    ep = font(s.notes([(b + q, d, m, .6) for b, du, _, hh, _ in ch for q, d in ((0, 1.3), (1.5, .8), (2.75, 1.1)) for m in hh], "ep"), s.n, 0, 4)
    bs = font(s.notes([(b + q, d, r + (12 if r < 31 else 0) + o, .85) for b, du, r, _, _ in ch for q, d, o in ((0, .7, 0), (1.5, .4, 0), (2, .7, 7), (3.5, .4, 12))], "bs"), s.n, 0, 33)
    mar = [(b + q * .5, .4, sorted(hh)[[0, 2, 1, 3, 2, 1, 3, 2][q]] + 12, .55 + .2 * (q % 3 == 0)) for b, du, _, hh, _ in ch for q in range(8) if q not in (2, 5)]
    mm = font(s.notes(mar, "m"), s.n, 0, 12)
    hook = [(32 + b, d, P(x, o) + 12, .7) for b, d, x, o in [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1.5, 6, 0), (2.5, 1, 2, 1), (3.5, 2, 1, 1), (8, .5, 2, 1), (8.5, .5, 1, 1), (9, 1.5, 6, 0), (10.5, 1, 3, 0), (11.5, 2, 5, 0),
                                                            (16, .5, 3, 0), (16.5, .5, 5, 0), (17, 1.5, 6, 0), (18.5, 1, 3, 1), (19.5, 2, 2, 1), (24, 1, 1, 1), (25, 1, 6, 0), (26, 4, 1, 1)]]
    fl = font(s.notes(hook, "f"), s.n, 0, 11)
    y = norm(k) * db(-3) + norm(c) * db(-12) + norm(h) * db(-17) + norm(sh) * db(-20) + norm(ep) * db(-2) + norm(bs) * db(-5) + norm(pingpong(mm, s.t(.75), .35, .25)) * db(-5) + norm(fl) * db(-4)
    return wrap(box(y.mean(1), 130, 8500, 1.2, .3, 1.8), n_of(bars * 4 * 60 / 112)), True


def soft(m, d, v=1.0, bright=.35):
    """电子钟琴：一个音叉带一点上头的泛音。"""
    t = np.arange(n_of(d)) / SR
    f = hz(m)
    return (np.sin(TAU * f * t) * np.exp(-t / (d * .38)) + bright * np.sin(TAU * f * 3 * t) * np.exp(-t / (d * .12)) + .15 * np.sin(TAU * f * 6.2 * t) * np.exp(-t / .05)) * np.minimum(1, t / .002) * np.clip((d - t) / .02, 0, 1) * v


def line(seq, sec, total, tone=soft):
    y = np.zeros(n_of(total))
    for b, d, m, v in seq:
        x = tone(m, d * sec, v)
        a = n_of(b * sec) if b else 0
        y[a:a + len(x)] += x[:len(y) - a]
    return y


def chime():
    seq = [(0, 3, P(3, 1), .8), (1, 3, P(5, 1), .8), (2, 4, P(6, 1), .9), (4, 3, P(2, 2), .8), (5, 5, P(1, 2), .9), (8, 3, P(2, 2), .8), (9, 3, P(1, 2), .8), (10, 3, P(6, 1), .8), (11, 6, P(1, 2), .9)]
    seq += [(0, 6, P(1, 0), .5), (4, 4, P(5, 0), .5), (8, 4, P(4, 0), .5), (11, 6, P(1, 0), .55)]
    y = box(line(seq, .34, 6.6), 350, 6500, 1.4, .18, 1.5)
    y = np.concatenate([y, np.zeros(SR // 2)])
    k = n_of(.21)
    y[k:] += lp(y[:-k].copy(), 2500) * .2
    return y, False


def ring():
    one = [(0, 2, P(6, 1), .9), (1, 2, P(3, 1), .7), (2, 2, P(5, 1), .9), (3, 2, P(6, 1), .8), (5, 2, P(2, 2), .9), (6, 3, P(1, 2), .9)]
    y = line(one + [(b + 10, d, m, v) for b, d, m, v in one], .14, 3.4, lambda m, d, v: soft(m, d, v, .5))
    return box(y, 600, 8000, 1.5, .05, .3), False


def beep(f, d, h=.3):
    t = np.arange(n_of(d)) / SR
    return (np.sin(TAU * f * t) + h * np.sin(TAU * 2 * f * t) + h * .5 * np.sin(TAU * 3 * f * t)) * np.clip(t / .003, 0, 1) * np.clip((d - t) / .008, 0, 1)


def pieces(*xs):
    return np.concatenate([np.zeros(n_of(x)) if isinstance(x, float) else x for x in xs])


def bike():
    from tongsui_audio import amb
    clack = norm(st(amb.render_shot("lock_clack"))).mean(1)
    y = pieces(beep(2093, .09), .07, beep(2637, .13), .12)
    y = np.concatenate([y / np.sqrt(np.mean(y ** 2)) * .6, clack / np.sqrt(np.mean(clack ** 2))])
    return box(y, 300, 9000, 1.2, .08, .4), False


def horn():
    """小喇叭片子响的，又尖又扁：两个音叠着，短短两声。"""
    one = lambda d: np.sign(beep(415, d, .2)) * .6 + np.sign(beep(523, d, .2)) * .5
    return box(pieces(one(.11), .09, one(.2), .1), 380, 6000, 1.8, .14, .6, ((2900, 6),)), False


def arm():
    return box(pieces(beep(2450, .07, .5), .1, beep(2450, .07, .5), .15), 900, 9000, 1.6, .12, .5), False


def scan():
    return box(pieces(beep(2730, .1, .15), .2), 900, 9000, 1.2, .06, .3), False


WHAT = {"square_now": square, "run_song": run, "mall_now": mall, "chime_now": chime, "ring_now": ring, "bike_open": bike, "ebike_horn": horn, "ebike_arm": arm, "scan": scan}

if __name__ == "__main__":
    import json
    import sys

    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[3] / "client" / "audio"
    had = {}
    for nm in sys.argv[1:] or WHAT:
        y, loop = WHAT[nm]()
        y = y * db(-19 - loud(np.stack([y, y], 1)))
        y = limit(np.stack([y, y], 1), -4).mean(1)
        rel = "amb/%s.ogg" % nm
        write_ogg(out / rel, y, 2.0)
        had[rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), **({"loop": True} if loop else {}), bytes=(out / rel).stat().st_size)
        print(rel, had[rel], flush=True)
    man = json.loads((out / "manifest.json").read_text())
    man["files"] = dict(sorted({**man["files"], **had}.items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")
