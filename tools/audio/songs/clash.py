"""python3 -m songs.clash [歌…]：不出声音，只对谱子：主旋律的长音有没有和当时的和弦差半音，两个人同时唱有没有撞。"""
import ast
import importlib
import sys
from pathlib import Path

from .engine import Song

N = "C C# D Eb E F F# G G# A Bb B".split()
KEEP = {"B", "ch", "q", "m", "vq", "vm", "cq", "cm", "pq", "pm", "ask", "top", "last"}
MIN = .6                                 # 半拍以内的经过音不算；和弦里本来就有的音（七、九、十一、十三）也不算


def score(name):
    """只跑 build() 里写谱子的那几行。"""
    mod = importlib.import_module("songs." + name)
    fn = next(x for x in ast.parse(Path(mod.__file__).read_text()).body if isinstance(x, ast.FunctionDef) and x.name == "build")
    env = dict(vars(mod))
    env["s"] = Song(120, 1, name="x")
    env.update({a.arg: ast.literal_eval(d) for a, d in zip(fn.args.args[::-1], fn.args.defaults[::-1])})
    for st in fn.body:
        if isinstance(st, ast.Assign):
            t = st.targets[0]
            ids = {t.id} if isinstance(t, ast.Name) else {e.id for e in t.elts if isinstance(e, ast.Name)} if isinstance(t, ast.Tuple) else set()
            if ids & KEEP:
                try:
                    exec(compile(ast.Module([st], []), name, "exec"), env)
                except NameError:
                    pass
    flat = lambda x: sum(x.values(), []) if isinstance(x, dict) else x
    return env.get("ch"), flat(env.get("q")), flat(env.get("m"))


def rub(ch, seq):
    for b, du, mm, *_ in seq:
        for cb, cd, root, hand, nm in ch:
            ov = min(b + du, cb + cd) - max(b, cb)
            if ov >= MIN:
                pcs = {x % 12 for x in hand} | {root % 12}
                bad = [] if mm % 12 in pcs else [N[p] for p in pcs if (mm - p) % 12 in (1, 11)]
                if bad:
                    yield b, N[mm % 12], nm, bad, ov


def main(names):
    for name in names:
        ch, q, m = score(name)
        if not (ch and q and m):
            print(name, "谱子没认出来")
            continue
        print("==", name, "青 %d 音 梅 %d 音 %d 个和弦" % (len(q), len(m), len(ch)))
        for who, seq in (("青", q), ("梅", m)):
            for b, n, nm, bad, ov in rub(ch, seq):
                print("  %s 第 %d 小节第 %.2f 拍 %s 压在 %s，蹭 %s，%.2f 拍" % (who, b // 4, b % 4, n, nm, " ".join(bad), ov))
        for a in q:
            for c in m:
                ov = min(a[0] + a[1], c[0] + c[1]) - max(a[0], c[0])
                if ov >= .4 and (a[2] - c[2]) % 12 in (1, 11, 6):
                    print("  两人撞 第 %d 小节第 %.2f 拍 %s-%s %.2f 拍" % (a[0] // 4, max(a[0], c[0]) % 4, N[a[2] % 12], N[c[2] % 12], ov))


if __name__ == "__main__":
    main(sys.argv[1:] or "title young child teen middle old seaside_day neon lobby platform courtyard tenement ending".split())
