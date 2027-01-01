#!/usr/bin/env python3
"""街上喇叭里、窗口里说的话：学校点歌、厂里广播、火车站、医院叫号、划船的码头，还有传达室收音机里的评书。

嗓子和地铁报站是同一个（metro_voice.py 里写了怎么装），词都是自己写的：
    KOKORO=模型文件夹 python tools/audio/town_talk.py [哪几句]       # 出 client/audio/amb/say_*.ogg，记进 manifest.json

一句写成：谁念、念多快、从什么里头传出来、说什么。horn 是电线杆上的大喇叭，带一下对过楼弹回来的；hall 是大厅里的喇叭；radio 是小收音机；mega 是手里举着的电喇叭。
「现在」（2010 年以后）的街上多了三样：box 是柜台上那种报到账的小音箱，phone 是谁的手机外放，clean 是新车站、新商场里清楚得多的喇叭。最后多写一个字的，前头先「叮」一下。
"""
import json
import sys
from pathlib import Path

import numpy as np
from scipy.signal import resample_poly

sys.path.insert(0, str(Path(__file__).resolve().parent))
TALK = {
    "request": (5, 1.0, "horn", "下面这首歌，是初三二班全体同学，点给毕业班的。祝哥哥姐姐们，一路顺风。"),
    "drill": (62, 1.0, "horn", "现在是课间操时间，请各班同学，到操场集合。"),
    "works": (36, .95, "horn", "厂广播站，今天的播音到这里就结束了。下班的同志们，路上请慢走。"),
    "train_a": (27, .95, "hall", "旅客们请注意，开往山海关方向的列车，就要开车了。送亲友的同志，请您下车。"),
    "train_b": (27, .95, "hall", "由北京方向开来的列车，大约晚点二十分钟。接站的同志，请您到候车室休息等候。"),
    "ward_a": (17, .95, "hall", "请二十三号，到内科二诊室。"),
    "ward_b": (17, .95, "hall", "请十八号，到三号窗口取药。"),
    "boat": (60, 1.0, "mega", "八号船，八号船，时间到了，请您靠岸。"),
    "sale": (9, 1.05, "mega", "新店开业，全场八折，里边请，里边看一看。"),
    "story_a": (72, .9, "radio", "话说那一年，海河发大水，桥头上站着一个人。您猜，他是谁？"),
    "story_b": (72, .9, "radio", "只听得咣当一声，门开了，进来一位大高个儿。要知后事如何，咱们下回再说。"),
    # 「现在」的
    "pay_a": (3, 1.1, "box", "收款到账，八元五角。", "叮"),
    "pay_b": (3, 1.1, "box", "收款到账，十二元。", "叮"),
    "pay_c": (3, 1.1, "box", "收款到账，三元。", "叮"),
    "order": (7, 1.1, "box", "您有新的订单，请及时处理。", "咚"),
    "parcel": (19, 1.1, "box", "取件成功，请核对您的包裹。", "嘀"),
    "welcome": (21, 1.05, "box", "您好，欢迎光临。", "咚"),
    "punch": (24, 1.1, "box", "早上好，打卡成功。", "嘀"),
    "recycle": (61, .95, "mega", "回收，冰箱，彩电，洗衣机，空调，电脑，旧手机。"),
    "price": (66, 1.05, "mega", "西红柿，两块五一斤。两块五一斤，便宜卖了。"),
    "gate": (9, 1.0, "mega", "请各位家长，在白线外面等候。接到孩子，请您慢走。"),
    "backup": (27, 1.0, "box", "倒车，请注意。倒车，请注意。", "倒"),
    "bus": (17, 1.0, "box", "车辆进站，请您先下后上，注意安全。"),
    "train_c": (27, 1.0, "clean", "旅客朋友们，开往北京方向的城际列车，现在开始检票。请您排好队，依次进站。", "咚"),
    "train_d": (27, 1.0, "clean", "列车就要进站了，请您站在安全线以内，照看好老人和孩子。", "咚"),
    "ward_c": (17, 1.0, "clean", "请二十七号，到三号窗口取药。", "咚"),
    "ward_d": (17, 1.0, "clean", "请一百一十五号，到内科二诊室就诊。", "咚"),
    "lift": (21, 1.0, "clean", "乘坐扶梯，请您站稳扶好，照看好老人和孩子。"),
    "screen": (5, 1.05, "clean", "百货大楼周年庆，满三百，减一百，就在这个周末。"),
    "lake": (60, .95, "clean", "湖边路滑，请您看好老人和孩子，不要下水游泳。", "咚"),
    "boat_now": (60, 1.0, "mega", "六号船，时间到了。请您靠岸，扫码结账。"),
    "reel_a": (58, 1.15, "phone", "大伙儿看好了啊，这道菜，关键就在这一步！"),
    "reel_b": (72, 1.1, "phone", "哎，你猜怎么着？他还真去了！"),
    "reel_c": (30, 1.15, "phone", "三个小妙招，教您把衣柜收拾利索，第二个最管用。"),
}


def ding(kind):
    """先响的那一下：叮是到账，咚是叮咚两声，嘀是扫码枪，倒是倒车的嘟嘟。"""
    from songs.engine import SR
    def tone(f, d, dec, h=.25):
        t = np.arange(int(SR * d)) / SR
        return (np.sin(2 * np.pi * f * t) + h * np.sin(4 * np.pi * f * t) + h * .4 * np.sin(2 * np.pi * f * 3.01 * t)) * np.exp(-t / dec) * np.minimum(1, t / .002)
    gap = lambda d: np.zeros(int(SR * d))
    return {"叮": [tone(1760, .10, .2), tone(2349, .42, .13), gap(.04)], "咚": [tone(1175, .32, .3), tone(880, .6, .3), gap(.08)],
            "嘀": [tone(2700, .09, .5, .1), gap(.3)], "倒": [tone(1250, .28, 9, .5), gap(.22), tone(1250, .28, 9, .5), gap(.25)]}[kind]


def through(y, sr, how, key, before=""):
    from songs.engine import SR, hp, lp, peak, verb
    y = resample_poly(np.asarray(y, float), SR, sr)
    hot = np.flatnonzero(np.abs(y) > np.abs(y).max() * .02)
    y = y[max(0, hot[0] - 400):hot[-1] + 2600]
    lo, hi, drive, squeeze = {"horn": (420, 4200, 2.4, .5), "hall": (280, 7000, 1.6, .45), "radio": (320, 3600, 1.8, .35), "mega": (600, 4600, 3.2, .55),
                              "box": (330, 7500, 1.7, .5), "phone": (650, 8500, 1.6, .4), "clean": (170, 9500, 1.15, .4)}[how]
    if before:
        y = np.concatenate([*[x * .5 for x in ding(before)], y / np.abs(y).max()])
    y = lp(lp(hp(hp(y, lo), lo), hi), hi)
    e = np.sqrt(np.convolve(y ** 2, np.hanning(1400) / np.hanning(1400).sum(), "same")) + 1e-4
    y = y / e ** squeeze
    y = np.tanh(y / np.abs(y).max() * drive) / np.tanh(drive)
    y = peak(y, {"horn": 1300, "hall": 2200, "radio": 900, "mega": 1900, "box": 1500, "phone": 2600, "clean": 2400}[how], 1.0, 3)
    y = np.concatenate([y, np.zeros(int(SR * 1.6))])
    if how == "horn":                                                   # 两只喇叭隔着操场，一先一后
        for late, g in ((.19, .32), (.37, .14)):
            k = int(late * SR)
            y[k:] += lp(y[:-k].copy(), 2200) * g
    rt, wet = {"horn": (1.3, .2), "hall": (1.9, .24), "radio": (.25, .06), "mega": (.7, .12), "box": (.3, .07), "phone": (.25, .04), "clean": (1.5, .16)}[how]
    y = verb(np.stack([y, y], 1), rt, wet, 4000).mean(1)
    if how == "radio":                                                  # 台没对太准，底下一层沙沙
        g = np.random.default_rng(len(key))
        y = y / np.abs(y).max() + lp(hp(g.standard_normal(len(y)), 900), 3600) * .012
    y[-6000:] *= np.linspace(1, 0, 6000)
    return y / np.abs(y).max() * 10 ** (-4 / 20)


def main(only=()):
    import metro_voice
    from songs.engine import SR
    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[2] / "client" / "audio"
    v, had = metro_voice.voice(), {}
    for k, (who, speed, how, text, *before) in TALK.items():
        if only and k not in only:
            continue
        a = v.generate(text, sid=who, speed=speed)
        y = through(a.samples, a.sample_rate, how, k, *before)
        rel = "amb/say_%s.ogg" % k
        write_ogg(out / rel, y, 2.0)
        had[rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), bytes=(out / rel).stat().st_size)
        print(rel, had[rel], flush=True)
    man = json.loads((out / "manifest.json").read_text())
    man["files"] = dict(sorted({**man["files"], **had}.items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main(sys.argv[1:])
