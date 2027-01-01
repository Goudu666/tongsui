"""metro《下一站》：南非钢琴浩室（amapiano）味的流行，112 BPM，36 小节 77 秒。沙锤像铁轨一样不停，木鼓似的低音在空拍里蹦，
颤音琴先说半句（进站那声提示音就是它），哼的人接下半句。站厅里只听得见和弦，车一开鼓才进来。"""
from . import layers
from .band import *
from .engine import vox_line
from .real import rhodes
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 32
BARS = 36
PLACE = {"blocks": ["metro"]}
VER = [["Bm9"], ["Gmaj9"], ["Em9"], ["F#m11"]] * 2
CHO = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Gmaj9"], ["A13sus"], ["Dmaj9"], ["Dmaj9"]]
VQ = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1.25, 6, 0), (2.5, 1, 2, 1), (3.5, 2.25, 1, 1),
      (16, .5, 3, 0), (16.5, .5, 5, 0), (17, 1.25, 6, 0), (18.5, 1, 3, 1), (19.5, 1.5, 2, 1), (21.5, 1.25, 1, 1)]
VM = [(8.5, .5, 5, 0), (9, .5, 6, 0), (9.5, .75, 5, 0), (10.5, .5, 3, 0), (11, 1.75, 2, 0), (13.5, .5, 1, 1), (14, 1.25, 6, 0),
      (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, .75, 1, 1), (26.5, .5, 2, 1), (27, 1.75, 6, 0), (29.5, .5, 5, 0), (30, 1.25, 3, 0)]
# 副歌：四分之三拍一个音往上迈，像一站一站数过去
CQ = [(0, .75, 5, 0), (.75, .75, 6, 0), (1.5, 1, 1, 1), (2.75, .5, 2, 1), (3.25, 1.5, 3, 1), (5, .5, 2, 1), (5.5, .5, 1, 1), (6, 1.5, 6, 0),
      (16, .75, 5, 0), (16.75, .75, 6, 0), (17.5, 1, 1, 1), (18.75, .5, 2, 1), (19.25, 1.5, 3, 1), (21, .5, 5, 1), (21.5, .5, 3, 1), (22, 1.5, 2, 1)]
CM = [(8, .75, 6, 0), (8.75, .75, 7, 0), (9.5, 1, 2, 1), (10.75, .5, 3, 1), (11.25, 1.5, 2, 1), (13, .5, 1, 1), (13.5, .5, 7, 0), (14, 1.5, 6, 0),
      (24, .75, 3, 1), (24.75, .75, 2, 1), (25.5, 1, 1, 1), (26.75, .5, 6, 0), (27.25, 1.25, 1, 1), (29, 2.5, 5, 0)]


def log(m, d, v):
    """木鼓低音：一碰就响，音高从上头掉下来，尾巴圆。"""
    n = n_of(.55)
    t = np.arange(n) / SR
    f = hz(m) * (1 + .7 * np.exp(-t / .014))
    p = TAU * np.cumsum(f) / SR
    x = np.sin(p + .9 * np.exp(-t / .05) * np.sin(2 * p)) * np.exp(-t / .2) + .3 * np.sin(3 * p) * np.exp(-t / .035)
    return np.tanh(x * 1.8) * np.minimum(1, t / .002) * np.minimum(1, (n - np.arange(n)) / 900) * v


def build():
    s = Song(112, BARS, swing=.06, name="metro", human=.003)
    B = lambda b: b * 4
    ch = prog(VER[:4], 0) + prog(VER, B(V1)) + prog(CHO, B(CH1)) + prog([["Em9"], ["Gmaj9"], ["Em9"], ["A13sus"]], B(BRK)) + prog(CHO, B(CH2)) + prog([["Gmaj9"], ["A13sus"], ["Dmaj9"], ["Dmaj9"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g16 = lambda bars, p: groove(bars, p, step=.25)
    main = [b for b in range(V1, BARS - 1) if b not in (CH1 - 1, BRK, BRK + 1, CH2 - 1)]
    ev = merge(g16(range(0, BARS - 1), {"sh": "6253625362536254"}),
               g16([b for b in main], {"k": "8...7...8...7...", "rim": "...6..7...6.7..."}),
               g16([b for b in main if b % 2], {"rim": "..............6."}),
               g16(sorted(cho), {"s": "............7...", "h": "..6...6...6...6.", "tb": "5...4...5...4..."}),
               g16([CH1 - 1, CH2 - 1], {"rim": "...6..7...6.7.77", "s": "........4.5.6778"}), g16([BRK, BRK + 1], {"rim": "...5..6...5.6..."}),
               {"c": [(B(CH1), .5), (B(CH2), .6)], "k": [(B(BARS - 1), .9)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.12, rt=.35, squash=.35), -20.5)
    # 轮子过轨缝：「哒当，哒当」，两下一组，前头和当中听得最清
    rail = [(B(b) + x, .2, m, v) for b in range(0, BARS - 1) for x, m, v in ((0, 64, .75), (.25, 62, .6), (2, 64, .65), (2.25, 62, .5))]
    s.put("drums", "rail", verb(pan(font(s.notes(rail, "rl"), s.n, 128, 8), -.4), 1.0, .22), -25)

    lg = []
    for b, du, r, h, nm in ch:
        bar = int(b // 4)
        if bar < 2 or bar in (BRK, BRK + 1):
            continue
        r2 = r if r >= 33 else r + 12
        if bar >= BARS - 1:
            lg += [(b, 1, r2, .9)]
            continue
        up, fi = r2 + 12, r2 + 7
        lg += [(b + .75, .3, r2, .95), (b + 1.5, .3, r2, .75), (b + 2.5, .3, fi, .8), (b + 2.75, .3, r2, .95)]
        if bar in cho:
            lg += [(b + .25, .2, up, .55), (b + 3.25, .2, up, .8), (b + 3.5, .2, fi, .75)]
        if bar % 4 == 3:
            lg += [(b + 3 + .25 * i, .2, (up, fi, up, r2)[i], .7 + .07 * i) for i in range(4)]
    lx = s.play(lg, log, "log", human=.002)
    s.put("base", "log", phone(peak(hp(st(lx), 38), 110, .8, 1)), -17)
    sb = [(b, du * .96, r if r >= 33 else r + 12, .7) for b, du, r, h, nm in ch if b >= B(2)]
    s.put("base", "sub", s.duck(lp(mono_line(s.notes(sb, "sb", human=0), s.n, .05, 1, 0, 0, 0, 170, 200, .1, .7, .01, .12, (5, 0, 1), s=.95), 240), .5, .1), -25)

    # 电钢琴：抢在拍子前头按一把，再轻轻补一下
    ep = []
    for b, du, r, h, nm in ch:
        if b >= B(BARS - 1):
            ep += [(b + .03 * i, 3.6, m, .6) for i, m in enumerate(h)]
            continue
        ep += [(b, 1.3, m, .62) for m in h] + [(b + 1.75, .9, m, .5) for m in h[1:]] + [(b + 2.75, 1.1, m, .58) for m in h]
    s.put("base", "rhodes", verb(rhodes(loose(s.notes(ep, "ep"), "ep"), s.n, bpm=112, bark=1.0), 1.6, .22), -17.5)
    pad = s.play([(b, du * .99, m, .5) for b, du, _, h, _ in ch for m in h], lambda m, d, v: synth(m, d, v, 7, 16, 1, 0, 800, 500, 1.2, .7, .2, .5, .9, .6), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 230), 3.0, .4), .3, .12), -28)
    pl = []
    for b, du, r, h, nm in ch:
        up = sorted(m + 12 if m < 64 else m for m in h)
        if int(b // 4) in cho or int(b // 4) < V1:
            pl += [(b + x, .3, up[j % len(up)] + 12, v) for x, j, v in ((.5, 3, .6), (1.25, 1, .7), (2, 2, .6), (2.75, 3, .7), (3.5, 1, .55))]
    s.put("base", "pluck", verb(pingpong(pan(font(s.notes(pl, "pl"), s.n, 0, 12), .5), s.t(.75), .35, .25), 1.4, .2), -24.5)
    sg = [(b, du * .98, m + 12, .5) for b, du, _, h, _ in ch if int(b // 4) in cho for m in h[-2:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 300), 2.4, .34), -27)

    q = L(HOOK_Q[:5], 0, vel=.62) + L(VQ, B(V1), vel=.72) + L(CQ, B(CH1), vel=.84) + L(HOOK_Q[:5], B(BRK), vel=.6) + L(CQ, B(CH2), vel=.88) + L(HOOK_Q[:5], B(OUT), vel=.66)
    m = L(VM, B(V1), vel=.74) + L(CM, B(CH1), vel=.84) + L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 1.25, 6, 0), (10.5, 1, 3, 0), (11.5, 2.5, 5, 0)], B(BRK), vel=.66) + L(CM, B(CH2), vel=.88) + L([(8, 3.5, 1, 1)], B(OUT), vel=.6)
    vb = norm_(font(s.notes(q, "q", leg=1.1), s.n, 0, 11)) + .4 * norm_(font(s.notes([(a, .5, mm + 12, v) for a, d, mm, v in q], "q2"), s.n, 0, 9))
    s.put("qing", "q", verb(pingpong(pan(hp(vb, 200), -.16), s.t(.75), .34, .2), 1.9, .24), -16)
    N = s.notes(m, "m", late=.01)
    v = norm_(st(sing(N, s.n, ("u", "a"), seed=12)))
    fl = norm_(font([(a, d, mm + 12, x * .6, *r) for a, d, mm, x, *r in N], s.n, 0, 73))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(v + .22 * fl, 210), 3000, .8, 2), -20, 3, .006, .1), .14), s.t(.75), .34, .2), 1.7, .22), -16)
    hm = under(CQ + CM, B(CH2))
    s.put("he", "gang", verb(vox_line(s.notes(hm, "h", late=.014), ["a", "o"], s.n, .05, (5.3, 14, .3), .1, .02, .12, 31, 3, 9), 1.7, .26), -24)
    layers.reply(s, ch, q + m, (0, 24), -26, step=.5)
    layers.tails(s, ch, q + m, (0, 73), -29, lo=78)
    s.warm(3.5, -2.5, 1)
    s.arc([(0, -2), (V1, -1.5), (CH1, 0), (BRK, -2.5), (CH2, .4), (OUT, -1.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1.5, 1.4)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]


# ------------------------------------------------------------ 车站里的几声提示音：和这首歌同一把颤音琴、同一句 ----
# 听见报站前那五个音，就是《下一站》开头那半句；车厢里报下一站只用两个音（3 往下落到 1），关门是三声短的

def chimes():
    import soundfile as sf
    import subprocess
    from pathlib import Path
    out = Path(__file__).resolve().parents[3] / "client/audio/metro"
    bell = lambda seq, sec: norm_(font([(t, d, m, v) for t, d, m, v in seq], n_of(sec), 0, 11) + .35 * font([(t, d, m + 12, v) for t, d, m, v in seq], n_of(sec), 0, 9))
    d5 = 74
    had = {"chime": bell([(0, .5, d5 + 4, .7), (.24, .5, d5 + 7, .72), (.48, .7, d5 + 9, .78), (.86, .6, d5 + 14, .8), (1.2, 1.3, d5 + 12, .8)], 2.9),
           "ding": bell([(0, .6, d5 + 16, .75), (.42, 1.2, d5 + 12, .75)], 1.9)}
    t = np.arange(n_of(1.3)) / SR
    tone = np.sin(TAU * 1568 * t) + .28 * np.sin(TAU * 3136 * t) + .1 * np.sin(TAU * 4704 * t)
    on = sum(np.clip((t - a) / .004, 0, 1) * np.clip((a + .17 - t) / .012, 0, 1) for a in (0, .34, .68))
    had["beeps"] = st(tone * on)
    for k, x in had.items():
        x = hp(x.mean(1)[:, None] if x.ndim > 1 else x[:, None], 240)[:, 0]
        x = x / np.abs(x).max() * (.3 if k == "beeps" else .6)
        x[-1500:] *= np.linspace(1, 0, 1500)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "pipe:0", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "4", str(out / (k + ".ogg"))], input=(x * 32767).round().astype("<i2").tobytes(), check=True)
        print(k, round(len(x) / SR, 2))


if __name__ == "__main__":
    chimes()
