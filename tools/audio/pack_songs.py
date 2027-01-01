#!/usr/bin/env python3
"""把写好的歌（无损分轨 + song.json）压进游戏 → client/audio/songs/ 和歌单 songs.json。

    python3 tools/audio/pack_songs.py <交歌的目录> [id ...]     # 目录里一首一个子目录
    python3 tools/audio/pack_songs.py --check                   # 只查已经在仓库里的歌单

一首歌的目录里：song.json，和 mix.flac（title / roll / ending）、
drums / base / qing / mei / he / night.flac（五个年纪；第二首在 song.json 里写 age，可以没有 night；夜里的歌写 night：[哪几个年纪]，只要 base / qing / mei / he）或者 drums / base.flac（地方的歌，别的名字都算，song.json 里要写 place）。短的放 shorts/<名字>.flac（名字和老的那套一样：
young_pass、grow_teen……，还有投胎抽到上两等人家的 rich）。wav 也行。

做的事：查分轨一样长、整数小节、段落在小节里、全开的响度；整首一起推到 −20 LUFS（分轨之间的比例不动）；
压成 Ogg Vorbis；写歌单。查不过就停下说清楚哪儿不对，不会写一半。
需要 numpy、scipy、ffmpeg（和 build_audio.py 一样）。
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from tongsui_audio.dsp import SR, lufs, read_audio, true_peak, write_ogg  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "client" / "audio" / "songs"
LIST = OUT / "songs.json"
STAGES = ("child", "teen", "young", "middle", "old")
SINGLES = ("title", "roll", "ending")
STEMS = ("drums", "base", "qing", "mei", "he", "night")
QUALITY = dict(drums=1.2, base=1.2, qing=0.5, mei=0.5, he=0.0, night=0.0, mix=3.0, short=2.0)
LOUD = dict(title=-23.0, roll=-24.0)   # 其余的 −20：和老的那套一个响度，换来换去不用重调音量。roll 压低，rich 砸下来才有落差
SHORT_DB = -1.0                        # 短的交来约 −17，一起压 1 dB 到 −18；一段一段各推各的，top 接 pass 就接不平了
RICH_DB = -2.0                         # rich 交来 −16
PEAK = -1.5                            # 真峰值不过这个数
PARTS = ("child", "teen", "young", "middle", "old", "close")
BUDGET_MB = 66.0


def find(folder: Path, name: str) -> Path | None:
    for ext in ("flac", "wav"):
        p = folder / ("%s.%s" % (name, ext))
        if p.exists():
            return p
    return None


def two(x: np.ndarray) -> np.ndarray:
    return x if x.ndim == 2 else np.stack([x, x], axis=1)


def gain_for(mix: np.ndarray, target: float) -> float:
    """推到目标响度要乘多少；峰值顶住了就少推一点。"""
    g = target - lufs(mix)
    return 10 ** (min(g, PEAK - true_peak(mix)) / 20)


def problems(sid: str, s: dict) -> list[str]:
    """歌单里一首歌的数对不对。"""
    bad = []
    bar = 60.0 / s["bpm"] * s.get("beats", 4)
    body = s["bars"] * bar
    if sid in ("title", "roll") and abs(body - s["seconds"]) > 0.002:
        bad.append("循环的长度 %.3f 秒不是 %d 小节（%.3f 秒），接头会错拍" % (s["seconds"], s["bars"], body))
    at = [x["bar"] for x in s.get("sections", [])]
    if at != sorted(at) or (at and not (0 <= at[0] and at[-1] < s["bars"] + 0.01)):
        bad.append("段落要从前到后、落在曲子里面：%s" % at)
    names = [x["name"] for x in s.get("sections", [])]
    if "age" in s and s["age"] not in STAGES:
        bad.append("age 只能是五个年纪里的：%s" % s["age"])
    if "night" in s and (not s["night"] or set(s["night"]) - set(STAGES)):
        bad.append("night 要写是哪几个年纪的夜里：%s" % s["night"])
    if sid not in STAGES + SINGLES and "age" not in s and "night" not in s:
        bad += place_problems(s.get("place", {}))
    if (sid in STAGES or "age" in s) and "chorus" not in names:
        bad.append("没有写副歌（chorus）从第几小节起，过线和长大时进不来")
    if sid == "ending":
        if names != list(PARTS):
            bad.append("结局曲的段落要正好是 %s" % (PARTS,))
        else:
            close = at[-1] * bar
            hits = s.get("hits") or [close + 1.2, close + 2.2, close + 3.45]
            if len(hits) != 3 or not close < hits[0] < hits[1] < hits[2]:
                bad.append("hits 要正好三个数，都在收住（%.2f 秒）以后：%s" % (close, hits))
            elif hits[2] + 3.75 > s["seconds"] - 1.0:
                bad.append("最后一下以后要留 4.8 秒以上给镜头拉远，现在只有 %.2f 秒" % (s["seconds"] - hits[2]))
    return bad


def place_problems(place: dict) -> list[str]:
    """地方的歌：图、地点、要顶掉的现场音乐都得真有。"""
    world = json.loads((ROOT / "client/data/content.json").read_text())["map"]
    scape = json.loads((ROOT / "client/audio/soundscape.json").read_text())
    town = json.loads((ROOT / "client/audio/town.json").read_text())["blocks"]
    known = dict(blocks=set(town), scenes={z["scene"] for z in world["zones"]}, zones={z["id"] for z in world["zones"]},
                 instead_of={b["file"] for b in scape["beds"] if b.get("music")})
    bad = ["place 的 %s 里没有这个：%s" % (k, x) for k in known for x in place.get(k, []) if x not in known[k]]
    if not any(place.get(k) for k in ("scenes", "zones", "blocks")):
        bad.append("没写 place：在哪张图（scenes）、哪个地点（zones）、四面走的哪一块（blocks）放")
    return bad


def pack(folder: Path, sid: str) -> tuple[dict, dict[str, tuple[np.ndarray, float]]]:
    meta = json.loads((folder / "song.json").read_text())
    single = sid in SINGLES
    names = ("mix",) if single else STEMS
    parts = {}
    for n in names:
        p = find(folder, n)
        if p is not None:
            parts[n] = read_audio(p)
    need = {"mix"} if single else {"base", "qing", "mei"} if sid in STAGES or "age" in meta or "night" in meta else {"base", "drums"}
    if need - set(parts):
        raise SystemExit("%s 缺文件：%s" % (sid, sorted(need - set(parts))))
    lens = {n: len(x) for n, x in parts.items()}
    if len(set(lens.values())) != 1:
        raise SystemExit("%s 的分轨不一样长（采样数）：%s" % (sid, lens))
    g = gain_for(sum(two(x) for x in parts.values()), LOUD.get(sid, -20.0))
    song = {k: meta[k] for k in ("name", "bpm", "beats", "key", "bars", "sections", "hits", "age", "night", "place", "credits") if k in meta}
    song["seconds"] = round(next(iter(lens.values())) / SR, 4)
    song["stems"] = [] if single else list(parts)
    bad = problems(sid, song)
    if bad:
        raise SystemExit("%s：\n  %s" % (sid, "\n  ".join(bad)))
    files = {}
    for n, x in parts.items():
        y = x * g
        if n in meta.get("mono", []) and y.ndim == 2:
            y = y.mean(axis=1)
        files[sid if single else "%s_%s" % (sid, n)] = (y, QUALITY[n])
    return song, files


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src", nargs="?", type=Path)
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    book = json.loads(LIST.read_text()) if LIST.exists() else {"songs": {}, "shorts": {}}
    if args.src and not args.check:
        ids = args.ids or sorted(p.name for p in args.src.iterdir() if p.is_dir())
        for sid in ids:
            if sid == "shorts":
                for p in sorted((args.src / sid).iterdir()):
                    if p.suffix in (".flac", ".wav"):
                        x = read_audio(p)
                        if not -18.5 < lufs(two(x)) < -15.0:
                            raise SystemExit("短的 %s 是 %.1f LUFS，说好 −17（rich −16）" % (p.stem, lufs(two(x))))
                        write_ogg(OUT / (p.stem + ".ogg"), x * 10 ** ((RICH_DB if p.stem == "rich" else SHORT_DB) / 20), QUALITY["short"])
                        book["shorts"][p.stem] = {"seconds": round(len(x) / SR, 4)}
                        print("短的 %s  %.2f 秒" % (p.stem, len(x) / SR))
                continue
            song, files = pack(args.src / sid, sid)
            for name, (y, q) in files.items():
                write_ogg(OUT / (name + ".ogg"), y, q)
            book["songs"][sid] = song
            size = sum((OUT / (n + ".ogg")).stat().st_size for n in files) / 1e6
            print("%-7s %s  %.1f 秒  %d 条  %.2f MB" % (sid, song.get("name", ""), song["seconds"], len(files), size))
        LIST.write_text(json.dumps(book, ensure_ascii=False, indent=1) + "\n")
    bad = [(sid, b) for sid, s in book["songs"].items() for b in problems(sid, s)]
    total = sum(p.stat().st_size for p in OUT.glob("*.ogg")) / 1e6 if OUT.exists() else 0.0
    if total > BUDGET_MB:
        bad.append(("体积", "%.1f MB，超过了留的 %.0f MB" % (total, BUDGET_MB)))
    print("歌单：%d 首、%d 段短的，%.2f MB" % (len(book["songs"]), len(book["shorts"]), total))
    for sid, b in bad:
        print("✗ %s：%s" % (sid, b))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
