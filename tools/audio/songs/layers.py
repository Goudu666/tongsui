"""给一首编得疏的歌添一层：副旋律、远处的长音、背景的分解和弦、句尾的小过门、副歌里八度叠一遍。

写法是配器书上那几条（出处见 docs/AUDIO_STUDY.md）：
  主旋律唱着，副旋律就按住一个长音；主旋律歇气，副旋律才走两步（一静一动，两条都听得清）
  副旋律走和弦的三音、七音，一步一步挪，不跳；放在主旋律底下那个音区，换一种音色
  背景的那层只要「有」，单独听得见、合起来觉不出是哪件
  句尾两拍空着的地方才填，填完落在下一句头一个音之前
每一层都只算出「一轨声音」，放多响、放不放，由各首歌自己定。
"""
from .engine import *

SCALE = {1: (0, 2, 4, 5, 7, 9, 11), 5: (0, 2, 4, 7, 9)}


def _near(pcs, at, lo, hi):
    """离 at 最近的、音名在 pcs 里的音。"""
    return min((m for m in range(lo, hi + 1) if m % 12 in pcs), key=lambda m: (abs(m - at), m))


def busy(lead, a, b):
    """a 到 b 拍之间，主旋律有几成在响。"""
    return sum(max(0, min(b, x[0] + x[1]) - max(a, x[0])) for x in lead) / max(b - a, 1e-6)


def counter(ch, bars, lead, lo=50, hi=67, beats=4, key=62, vel=.62):
    """副旋律。ch: [(拍, 拍数, 贝斯, 手, 名)]；lead: 主旋律两个人的音。返回 (拍, 拍数, midi, 力度)。"""
    out, at = [], (lo + hi) // 2
    ch = sorted(ch)
    for i, (b, du, r, h, *_) in enumerate(ch):
        if int(b // beats) not in bars:
            continue
        pcs = {m % 12 for m in h}
        guide = {p for p in pcs if (p - r) % 12 in (3, 4, 10, 11, 2, 9)} or pcs
        m = _near(guide, at, lo, hi)
        nxt = ch[i + 1] if i + 1 < len(ch) else ch[i]
        goal = _near({p % 12 for p in nxt[3]}, m, lo, hi)
        # 后半截主旋律歇着，就走两三个音过去
        half = b + du / 2
        if du >= 2 and busy(lead, half, b + du) < .55:
            step = [x for x in range(lo - 3, hi + 4) if (x - key) % 12 in SCALE[1]]
            j, g = min(range(len(step)), key=lambda q: abs(step[q] - m)), min(range(len(step)), key=lambda q: abs(step[q] - goal))
            way = 1 if g > j else -1 if g < j else (1 if m < (lo + hi) / 2 else -1)
            k = du / 2 / (4 if du >= 4 else 2)
            walk = [step[int(np.clip(j + way * q, 0, len(step) - 1))] for q in ((2, 1, 2, 1) if du >= 4 else (2, 1))]
            if g != j:
                walk[-1] = step[g - way]
            out.append((b, du / 2, m, vel))
            for q, x in enumerate(walk):
                out.append((half + q * k, k, x, vel * (.92 if q else 1)))
        else:
            out.append((b, du, m, vel))
        at = out[-1][2]
    return out


def held(ch, bars, lo=79, hi=88, beats=4, vel=.5):
    """高处一根长音：能不换就不换，几个和弦共用一个音。"""
    out, at = [], (lo + hi) // 2
    for b, du, r, h, *_ in sorted(ch):
        if int(b // beats) not in bars:
            continue
        pcs = {m % 12 for m in h}
        m = at if at % 12 in pcs else _near(pcs & {2, 4, 6, 9, 11} or pcs, at, lo, hi)
        if out and out[-1][2] == m and abs(out[-1][0] + out[-1][1] - b) < .01:
            out[-1] = (out[-1][0], out[-1][1] + du, m, vel)
        else:
            out.append((b, du, m, vel))
        at = m
    return out


def rolling(ch, bars, step=.5, lo=66, beats=4, vel=.5, shape=(0, 2, 1, 3, 2, 4, 3, 1)):
    """背景的分解和弦：和弦音往上叠两层，照 shape 走。"""
    out = []
    for b, du, r, h, *_ in ch:
        if int(b // beats) not in bars:
            continue
        pcs = sorted({m % 12 for m in h})
        up = sorted(m for m in range(lo, lo + 24) if m % 12 in pcs)
        for i in range(int(round(du / step))):
            out.append((b + i * step, step * 1.6, up[shape[i % len(shape)] % len(up)], vel * (1.15 if i % 4 == 0 else .85)))
    return out


def fills(ch, bars, lead, every=4, lo=74, beats=4, key=62, vel=.6, seed=0):
    """句尾的小过门：每 every 小节的最后两拍，主旋律空着才填。五声音阶上滚几个音。"""
    g = rng("fills", seed)
    out = []
    pen = [m for m in range(lo - 5, lo + 20) if (m - key) % 12 in SCALE[5]]
    shapes = ((0, 1, 2, 4), (4, 3, 2, 0), (0, 2, 1, 3, 2, 4), (4, 2, 3, 1, 2, 0), (0, 1, 2, 3, 4, 5))
    for bar in sorted(bars):
        if (bar - min(bars)) % every != every - 1:
            continue
        a, b = (bar + 1) * beats - 2, (bar + 1) * beats
        if busy(lead, a, b) > .5:
            a = b - 1
            if busy(lead, a, b) > .5:
                continue
        sh = shapes[int(g.integers(len(shapes)))]
        base = int(g.integers(0, 4))
        k = (b - a) / len(sh) if b - a < 2 else .25
        a = b - k * len(sh)
        for i, q in enumerate(sh):
            out.append((a + i * k, k * 1.8, pen[base + q], vel * (.7 + .3 * (i + 1) / len(sh))))
    return out


def rests(lead, a, b, least=1.0):
    """a 到 b 拍之间主旋律歇着的地方：[(起, 止)]，短过 least 拍的不要。"""
    out, at = [], a
    for on, off in sorted((x[0], x[0] + x[1]) for x in lead):
        if on >= b:
            break
        if on - at >= least and on > a:
            out.append((at, min(on, b)))
        at = max(at, off)
    if b - at >= least:
        out.append((at, b))
    return out


def answers(ch, lead, a, b, lo=60, hi=74, step=.5, vel=.75):
    """答话：主旋律一歇，三个音一句接上（短、短、长），两个声部，音照当时的和弦走。"""
    ch, out = sorted(ch), []
    for on, off in rests(lead, a, b):
        t0, top = float(np.ceil(on / step - 1e-6) * step), (lo + hi) // 2
        for i, (k, d) in enumerate([(0, .3), (step, .3), (step * 2, .8)] if off - t0 >= step * 2 + .5 else [(0, .6)]):
            if t0 + k + d > off + .3:
                continue
            hand = max((c for c in ch if c[0] <= t0 + k + 1e-6), key=lambda c: c[0], default=ch[0])[3]
            pcs = {m % 12 for m in hand}
            top = _near(pcs, top + (2 if i % 2 else -1), lo, hi)
            out += [(t0 + k, d, top, vel), (t0 + k, d, _near(pcs - {top % 12} or pcs, top - 4, lo - 9, hi), vel * .8)]
    return out


def doubled(lead, bars, oct=1, beats=4, vel=.7):
    """副歌的主旋律，高八度（或低八度）叠一遍。"""
    return [(x[0], x[1], x[2] + 12 * oct, x[3] * vel) for x in lead if int(x[0] // beats) in bars]


# ------------------------------------------------------------ 放进歌里 ----
# prog 是 live.MAP 里的 (bank, prog)；lu 比主旋律低十来分贝，合起来觉不出是哪件，抽掉就觉得空

def arp(s, ch, prog, lu, step=.5, bars=None, lo=67, p=.4, name="roll", **kw):
    """背景的分解和弦。"""
    seq = rolling(ch, bars or range(2, s.bars - 1), step, lo, s.beats, .5 if step >= .5 else .42, **kw)
    s.put("base", name, verb(pan(hp(font(s.notes(seq, name), s.n, *prog), 300), p), 1.4, .25), lu)


def counterline(s, ch, lead, prog, lu, lo=50, hi=65, bars=None, p=-.25, name="counter"):
    """副旋律。"""
    seq = counter(ch, bars or range(2, s.bars - 1), lead, lo, hi, s.beats)
    s.put("base", name, verb(pan(hp(font(s.notes(seq, name), s.n, *prog), 120), p), 1.2, .18), lu)


def tails(s, ch, lead, prog, lu, bars=None, lo=74, p=-.4, name="tails"):
    """句尾的小过门。"""
    seq = fills(ch, bars or range(2, s.bars - 1), lead, 4, lo, s.beats)
    if seq:
        s.put("base", name, verb(pan(font(s.notes(seq, name), s.n, *prog), p), 1.6, .3), lu)


# 下面几样要听得见才有用：藏在底下只差十三分贝，层次一点不涨；差九分贝，听得出有人接话，才涨（docs/AUDIO_STUDY.md 第十二轮）

def reply(s, ch, lead, prog, lu, step=.5, lo=60, hi=74, p=.35, name="reply", vel=.75, blown=False):
    """一件乐器在主旋律歇气的时候接话，铜管最合适。blown：音头从低半音滑上来，萨克斯用。"""
    from .band import bow
    seq = answers(ch, lead, 2 * s.beats, (s.bars - 1) * s.beats, lo, hi, step, vel)
    y = bow(s, seq, "asx", prog[1], prog[0]) if blown else hp(font(s.notes(seq, "an"), s.n, *prog), 180)
    s.put("base", name, verb(pan(y, p), 1.2, .2), lu)


def oohs(s, ch, bars, lu, name="oohs"):
    """副歌后头两个人声按住和弦。"""
    from .voice import sing
    seq = [(b, du * .95, m, .6) for b, du, _, h, *_ in ch if int(b // s.beats) in bars for m in (_near({h[-1] % 12}, 64, 58, 72), _near({h[-2] % 12}, 60, 55, 70))]
    s.put("he", name, verb(st(sing(s.notes(seq, "oo", late=.02), s.n, ("u", "o"), seed=33)), 2.0, .32), lu)


def plucks(s, ch, lu, step=.5, bars=None, p=-.35, name="plucks"):
    """提琴拨弦：和弦音一个一个往上拨，拨完再来。"""
    seq = [(b + k, .3, m + (12 if m < 60 else 0), .6) for b, du, _, h, *_ in ch if int(b // s.beats) in (bars or range(2, s.bars - 1))
           for i, k in enumerate(np.arange(0, du, step)) for m in (sorted(h)[i % len(h)],)]
    s.put("base", name, verb(pan(font(s.notes(seq, "pz"), s.n, 0, 45), p), 1.2, .2), lu)


def handdrum(s, lu, bars=None, triplet=False, p=-.5, name="handdrum"):
    """手鼓：低音踩正拍，边音和轻拍垫在缝里。"""
    from .band import groove
    from .live import hands
    row = {"doum": "7.....5.....", "tek": "..4...4..4..", "ka": ".2..2..2..2."} if triplet else {"doum": "7.......5.......", "tek": "...5..4....5..4.", "ka": ".2..2..2..2.2..2"}
    s.put("drums", name, verb(pan(hands(s, groove(list(bars or range(2, s.bars - 1)), row, step=1 / 3 if triplet else .25)), p), .7, .15), lu)


def octave(s, lead, bars, prog, lu, p=-.25, name="octave"):
    """副歌的主旋律高八度叠一遍。"""
    seq = doubled(lead, bars, 1, s.beats)
    s.put("base", name, verb(pan(font(s.notes(seq, name), s.n, *prog), p), 2.0, .3), lu)
