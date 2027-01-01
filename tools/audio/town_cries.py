#!/usr/bin/env python3
"""街上的叫卖：真说得出词的吆喝。先让嗓子照平常念一遍，再一个字一个字拉长、定调，念成喊。

嗓子和地铁报站是同一个（metro_voice.py 里写了怎么装），拉长定调用 pyworld：
    KOKORO=模型文件夹 python tools/audio/town_cries.py [哪几句]     # 出 client/audio/amb/cry_*.ogg，记进 manifest.json

一句写成：谁念（嗓子号、比原来高几个半音、基准音多少赫兹），再一个字一行：(字, 几秒, 从哪个音, 到哪个音)，音是比基准高几个半音。
原来的四声留三成，听得出是哪个字；字头照原样快，只拉后头那一截，和人扯着嗓子喊一样。
"""
import os
import sys
from functools import partial
from pathlib import Path

import numpy as np
import pyworld as pw
from scipy.ndimage import uniform_filter1d
from scipy.signal import resample_poly

sys.path.insert(0, str(Path(__file__).resolve().parent))
SR, HOP = 24000, .005
# 名字: (嗓子, 口型大小, 基准赫兹, [(字, 秒, 起, 落) 或 秒数（换气）], 念的时候在后头补的字)
CRIES = {
    "radish": (58, 1.0, 196, [("沙", .30, 5, 5), ("窝", .26, 5, 5), ("萝", .30, 0, 3), ("卜", .75, 5, 3), .16, ("赛", .32, 8, 5), ("鸭", .34, 7, 7), ("梨", .46, 3, 7), ("嘞", 1.25, 7, 0)]),
    "knife": (61, 1.03, 175, [("磨", .36, 0, 2), ("剪", .34, 3, 2), ("子", .3, 5, 5), ("嘞", 1.15, 7, 5), .3, ("抢", .36, 2, 5), ("菜", .36, 9, 7), ("刀", 1.35, 7, 0)]),
    "tea": (64, 1.0, 185, [("茶", .5, 2, 7), ("汤", 1.15, 9, 5), .3, ("热", .26, 5, 4), ("乎", .24, 4, 4), ("的", .16, 2, 2), ("茶", .42, 2, 7), ("汤", 1.3, 7, 0)]),
    "junk": (66, 1.0, 165, [("收", .6, 7, 7), ("旧", .28, 5, 3), ("书", .28, 3, 3), .1, ("旧", .28, 5, 3), ("报", .26, 5, 3), ("纸", .5, 2, 3), .2, ("酒", .28, 2, 3), ("瓶", .28, 3, 5), ("子", .24, 3, 3), ("卖", 1.2, 7, 0)]),
    "tang": (70, 1.0, 190, [("又", .26, 7, 5), ("酸", .30, 5, 5), ("又", .26, 7, 5), ("甜", .46, 2, 7), .14, ("大", .30, 5, 3), ("糖", .36, 3, 7), ("堆", .55, 9, 8), ("儿", .7, 8, 2)]),
    "fish": (74, 1.02, 180, [("活", .30, 2, 5), ("鱼", .9, 5, 9), .18, ("大", .28, 7, 5), ("鲤", .30, 2, 3), ("鱼", 1.1, 7, 0)]),
    "egg": (8, 1.0, 290, [("鸡", .36, 5, 5), ("蛋", .8, 7, 3), .2, ("新", .28, 5, 5), ("下", .26, 7, 4), ("的", .15, 2, 2), ("鸡", .30, 4, 4), ("蛋", 1.1, 5, -2)]),
    "cloth": (14, 1.0, 280, [("布", .30, 7, 4), ("头", .8, 3, 7), .16, ("便", .22, 3, 4), ("宜", .22, 4, 4), ("了", .55, 5, 3), .14, ("扯", .30, 0, 2), ("两", .28, 0, 2), ("尺", .28, 2, 3), ("吧", .9, 5, -1)]),
    "gaba": (79, 1.0, 178, [("嘎", .32, 5, 5), ("巴", .28, 5, 5), ("菜", 1.1, 9, 3), .25, ("热", .30, 7, 4), ("乎", .24, 4, 4), ("的", .9, 4, -2)]),
    "ring": (83, 1.0, 190, [("套", .34, 7, 4), ("圈", .36, 5, 5), ("嘞", .9, 7, 2), .18, ("套", .24, 7, 5), ("着", .18, 4, 4), ("哪", .24, 2, 3), ("个", .18, 4, 3), ("拿", .28, 2, 5), ("哪", .24, 2, 3), ("个", .8, 5, -1)]),
    "peep_a": (89, 1.03, 185, [("往", .30, 2, 3), ("里", .30, 3, 3), ("瞧", .42, 3, 7), ("来", .75, 9, 7), .1, ("往", .30, 2, 3), ("里", .30, 3, 3), ("看", 1.2, 7, 0)]),
    "peep_b": (89, 1.03, 185, [("这", .30, 7, 5), ("一", .30, 5, 5), ("片", .5, 7, 3), ("来", .55, 3, 5), .1, ("又", .30, 7, 5), ("一", .30, 5, 5), ("片", 1.2, 5, -2)]),
    "ferry": (94, 1.04, 165, [("坐", .30, 7, 5), ("稳", .34, 2, 3), ("了", .45, 4, 3), .3, ("开", .55, 7, 7), ("船", .8, 5, 9), ("嘞", 1.5, 7, 0)]),
    "potato": (68, 1.02, 172, [("热", .28, 7, 4), ("乎", .24, 4, 4), ("的", .16, 2, 2), ("烤", .34, 0, 3), ("红", .34, 3, 7), ("薯", .34, 2, 3), ("嘞", 1.3, 7, 0)]),
    "teaegg": (12, 1.0, 285, [("茶", .4, 2, 6), ("叶", .38, 7, 5), ("蛋", .8, 8, 4), .18, ("五", .28, 1, 3), ("香", .36, 5, 5), ("茶", .32, 2, 5), ("叶", .36, 6, 5), ("蛋", 1.1, 6, -1)]),
    "wonton": (76, 1.03, 170, [("馄", .5, 2, 7), ("饨", 1.0, 7, 4), .3, ("开", .4, 7, 7), ("锅", .5, 5, 5), ("的", .18, 3, 3), ("馄", .36, 2, 5), ("饨", 1.3, 6, 0)]),
    "skewer": (85, 1.0, 188, [("羊", .32, 2, 6), ("肉", .32, 7, 4), ("串", .9, 9, 3), .16, ("刚", .28, 5, 5), ("烤", .26, 1, 3), ("得", .18, 3, 3), ("的", .18, 3, 2), ("羊", .28, 2, 5), ("肉", .28, 7, 4), ("串", 1.0, 7, 0)]),
    "popsicle": (14, 1.0, 275, [("冰", .42, 7, 7), ("棍", .6, 8, 4), .18, ("小", .3, 1, 3), ("豆", .36, 7, 4), ("冰", .36, 5, 5), ("棍", .9, 7, 1)]),
    "candy": (91, 1.0, 180, [("棉", .36, 2, 6), ("花", .5, 7, 7), ("糖", 1.0, 3, 8), .2, ("又", .26, 7, 4), ("香", .3, 5, 5), ("又", .26, 7, 4), ("甜", 1.1, 5, 0)]),
    "flower": (23, 1.0, 265, [("鲜", .4, 5, 5), ("花", .9, 7, 4), .2, ("买", .3, 1, 3), ("束", .28, 6, 4), ("花", .36, 5, 5), ("吧", .8, 4, -1)]),
    "noodle": (99, 1.0, 182, [("炒", .36, 1, 4), ("面", .9, 9, 4), .16, ("现", .3, 7, 4), ("炒", .28, 1, 3), ("现", .3, 7, 4), ("卖", 1.0, 7, 0)]),
    "fruit": (31, 1.0, 270, [("水", .34, 1, 4), ("果", .5, 2, 5), ("篮", .9, 4, 7), .2, ("新", .3, 5, 5), ("鲜", .3, 5, 5), ("水", .28, 1, 3), ("果", .9, 3, -1)]),
}


# 戏台上唱的四句（台上站的是位清唱的女票友），词是自己写的。一拍 0.75 秒，音写 midi 号；念好存在缓存里，songs/opera.py 拿去配胡琴锣鼓
BEAT = .75
SUNG = {
    "一条海河向东流": [(.5, 69), (1, 66, 69), (.5, 64, 66), (1.5, 66, 71, 69), (.5, 71, 69), (1, 69, 69), (3, 66, 69, 71, 69, 66, 64)],
    "两岸人家灯火稠": [(.5, 62, 64), (1, 71, 66), (.5, 64, 69), (1.5, 69, 71, 69), (.5, 69), (1, 62, 64), (3, 64, 66, 69, 66, 64, 62)],
    "少年结伴桥头走": [(.5, 71, 69), (1, 66, 71), (.5, 69, 71), (1.5, 74, 71, 69), (.5, 66, 69), (1, 69, 71), (3, 66, 64, 66, 69, 71, 69)],
    "回首已是几十秋": [(.5, 64, 69), (1, 62, 64), (.5, 62, 64), (1.5, 71, 69, 66), (.5, 64), (1, 66, 69), (3, 69, 71, 69, 66, 64, 62)],
}

# 公园亭子里那位大姐唱的两句，慢一点，就一把胡琴托着
PAVILION_BEAT = .9
PAVILION = {
    "湖上清风荷叶香": [(.5, 66, 69), (1, 69, 66), (.5, 69), (1.5, 71, 69, 71), (.5, 66, 69), (1, 71, 69), (3, 69, 71, 69, 66, 64, 66)],
    "一把胡琴坐西廊": [(.5, 69), (1, 64, 66), (.5, 66, 69), (1.5, 69, 66, 64), (.5, 62, 64), (1, 66, 64), (3, 64, 66, 69, 66, 64, 62)],
}
# 课间操喊的拍子：一拍一个字，平平地喊，末一个字往下落。songs/street.py 拿去配乐
DRILL_BEAT = 60 / 116
DRILL = ["一二三四五六七八", "二二三四五六七八", "三二三四五六七八", "四二三四五六七八"]


def spans(sp, n):
    """一句念好的话切成 n 个字：口型变得最厉害的地方下刀，又要切得大致匀。"""
    e = np.log(sp[:, :200].sum(1) + 1e-12)
    hot = np.flatnonzero(e > e.max() - 7.5)
    a, b = hot[0], hot[-1] + 1
    q = np.log(sp[a:b, 4:260] + 1e-10)
    q = uniform_filter1d(q, 9, axis=1)[:, ::6]
    q = uniform_filter1d(q, 5, axis=0)
    d = np.zeros(b - a)
    d[4:-4] = np.sqrt(((q[8:] - q[:-8]) ** 2).mean(1))
    d = (d - d.mean()) / (d.std() + 1e-9) - .8 * (e[a:b] - e[a:b].mean()) / (e[a:b].std() + 1e-9)
    m, w = b - a, (b - a) / n
    best = np.full((n + 1, m + 1), -1e9)
    back = np.zeros((n + 1, m + 1), int)
    best[0, 0] = 0
    for k in range(1, n + 1):
        for j in range(1, m + 1):
            if k < n and j == m:
                continue
            i = np.arange(max(0, j - int(w * 2.2)), max(0, j - int(w * .45)) + 1)
            c = best[k - 1, i] - 3.0 * np.log((j - i) / w + 1e-9) ** 2 + (d[j] if j < m else 0)
            x = int(c.argmax())
            best[k, j], back[k, j] = c[x], i[x]
    cut, j = [b], m
    for k in range(n, 0, -1):
        j = back[k, j]
        cut.append(a + j)
    return cut[::-1]


def shout(y, size, base, line, seed=0, push=8.0, wave=.45):
    """y 是照平常念的一句（24 kHz）。返回喊出来的。"""
    g = np.random.default_rng(seed)
    y = y.astype(np.float64)
    f, t = pw.harvest(y, SR, f0_floor=70, f0_ceil=520, frame_period=HOP * 1000)
    sp, ap = pw.cheaptrick(y, f, t, SR), pw.d4c(y, f, t, SR)
    words = [q for q in line if not isinstance(q, float)]
    cut = spans(sp, len(words))
    lf = np.where(f > 0, np.log2(np.maximum(f, 1)) * 12, np.nan)
    mid = np.nanmedian(lf)
    src, note, amp = [], [], []
    i, last = 0, None
    for q in line:
        if isinstance(q, float):
            k = int(q / HOP)
            src += [0] * k
            note += [note[-1]] * k
            amp += [0.0] * k
            last = None
            continue
        a, b = cut[i], cut[i + 1]
        i += 1
        n, m = int(q[1] / HOP), b - a
        head = min(int(m * .42), n // 2)                      # 字头照原样快
        v = np.flatnonzero(f[a + head:b - 1] > 0)
        tail = a + head + (v[-1] if len(v) else m - head - 2)
        tail = max(a + head + 1, int(a + head + (tail - a - head) * (.8 if n > m * 1.5 else 1)))
        p = np.concatenate([np.arange(a, a + head), a + head + (tail - a - head) * np.linspace(0, 1, n - head) ** 1.0])
        src += list(p)
        x = np.linspace(0, 1, n)
        if len(q) > 4:                                        # 唱：一个字拐好几个音，每个音站稳了再滑到下一个
            k = len(q) - 2
            c = uniform_filter1d(np.array(q[2:], float)[np.minimum((x * k).astype(int), k - 1)], max(3, int(.07 / HOP)), mode="nearest")
        else:                                                 # 喊：长的先稳住，末了再往下甩
            c = q[2] + (q[3] - q[2]) * (x ** 2.2 if n * HOP > .9 else x ** 1.2)
        own = np.nan_to_num(np.interp(p, np.arange(len(lf)), np.nan_to_num(lf, nan=mid)) - mid)
        c = c + .3 * np.clip(own, -6, 6) * (1 - .6 * x)
        tt = x * n * HOP
        if last is not None:
            c = c + (last - c[0]) * np.exp(-tt / .045)
        last = c[-1]
        c = c + wave * np.clip((tt - .35) / .4, 0, 1) * np.sin(2 * np.pi * (5.4 + .3 * g.normal()) * tt + g.random())
        note += list(c)
        e = np.ones(n)
        if n * HOP > .5:
            e *= 1 - .45 * x ** 3
        if i == len(words) or (line.index(q) + 1 < len(line) and isinstance(line[line.index(q) + 1], float)):
            e *= np.clip((1 - x) * n * HOP / .09, 0, 1)
        amp += list(e)
    src, note, amp = np.array(src), np.array(note), np.array(amp)
    lo = src.astype(int)
    hi, w = np.minimum(lo + 1, len(sp) - 1), (src - lo)[:, None]
    S = np.exp(np.log(sp[lo] + 1e-16) * (1 - w) + np.log(sp[hi] + 1e-16) * w)
    A = ap[lo] * (1 - w) + ap[hi] * w
    K = S.shape[1]
    S = np.stack([np.interp(np.arange(K) * size, np.arange(K), s) for s in S])
    fr = np.arange(K) * SR / 2 / (K - 1)
    S = S * 10 ** (push / 10 * np.clip(np.log2(np.maximum(fr, 200) / 900), -1, 1.4))[None]        # 扯着嗓子：两千赫上下往外顶
    lvl = uniform_filter1d(np.sqrt(S.sum(1)), 15) + 1e-9
    S = S * ((lvl / lvl.max()) ** -1.1)[:, None] * (uniform_filter1d(amp, 5) ** 2)[:, None] + 1e-16
    on = f[lo] > 0
    jit = uniform_filter1d(g.standard_normal(len(note)), 7) * .12
    F = np.where(on, base * 2 ** ((note + jit) / 12), 0)
    z = pw.synthesize(F.copy(order="C"), S.copy(order="C"), np.clip(A, .001, 1).copy(order="C"), SR, HOP * 1000)
    return z / np.abs(z).max()


def say(v, who, line):
    t = "".join("，" if isinstance(q, float) else q[0] for q in line) + "。"
    a = v.generate(t, sid=who, speed=.8)
    return resample_poly(np.array(a.samples), SR, a.sample_rate) if a.sample_rate != SR else np.array(a.samples)


def main(only=()):
    import json

    import metro_voice
    from songs.engine import verb
    from tongsui_audio.dsp import SR as OUT_SR, lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[2] / "client" / "audio"
    v = metro_voice.voice()
    had = {}
    for k, (who, size, base, line) in CRIES.items():
        if only and k not in only:
            continue
        z = resample_poly(shout(say(v, who, line), size, base, line, len(k)), OUT_SR, SR)
        z = np.concatenate([z, np.zeros(int(OUT_SR * .7))])
        z = verb(np.stack([z, z], 1), .9, .16, 4200).mean(1)                     # 街上两边有墙，带一点点回声
        z[-4000:] *= np.linspace(1, 0, 4000)
        z = z / np.abs(z).max() * 10 ** (-4 / 20)
        rel = "amb/cry_%s.ogg" % k
        write_ogg(out / rel, z, 2.0)
        had[rel] = dict(seconds=round(len(z) / OUT_SR, 3), lufs=round(lufs(z), 1), peak=round(peak_db(z), 1), bytes=(out / rel).stat().st_size)
        print(rel, had[rel], flush=True)
    home = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui"
    for what, lines, beat, who in (("opera", SUNG, BEAT, 47), ("pavilion", PAVILION, PAVILION_BEAT, 41)):
        if only and what not in only:
            continue
        (home / what).mkdir(parents=True, exist_ok=True)
        for i, (words, notes) in enumerate(lines.items()):
            line = [(c, q[0] * beat, *(q[1:] if len(q) > 2 else (q[1], q[1]))) for c, q in zip(words, notes)]
            np.save(home / what / ("%d.npy" % i), resample_poly(shout(say(v, who, line), 1.0, 440 / 2 ** (69 / 12), line, i, 5.0, .6), OUT_SR, SR))
    if not only or "drill" in only:
        (home / "drill").mkdir(parents=True, exist_ok=True)
        for i, words in enumerate(DRILL):
            line = [(c, DRILL_BEAT, 4 if k % 4 == 0 else 2, 0 if k == 7 else 1) for k, c in enumerate(words)]
            np.save(home / "drill" / ("%d.npy" % i), resample_poly(shout(say(v, 62, line), 1.0, 175, line, i, 6.0, 0), OUT_SR, SR))
    man = json.loads((out / "manifest.json").read_text())                       # 几份一起跑的时候后写的不盖掉先写的
    man["files"] = dict(sorted({**man["files"], **had}.items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main(sys.argv[1:])
