"""rich：「中了」那一下，单独切出来，第一拍就在第 0 个采样。12 小节 20.6 秒，放一遍。"""
from . import luck
from .engine import n_of

BARS = 12


def build():
    s = luck.build(short=True)
    i, n = n_of(s.t(luck.WIN * 4)), n_of(BARS * 4 * 60 / s.bpm)
    s.stems = {k: v[i:i + n].copy() for k, v in s.stems.items()}
    s.n, s.bars = n, BARS
    return s


SECTIONS = [("win", 0), ("end", 8)]
HITS = [0.0, 4 * 4 * 60 / 140, 8 * 4 * 60 / 140, 10 * 4 * 60 / 140]
