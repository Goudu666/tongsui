#!/usr/bin/env python3
"""写书法用的三种毛笔字，裁成「内容里真写出来的字」，放进 client/art/ink/（三个一共两百来 KB，进仓库，不用现拉）。

  kai.ttf   马善政楷书    认认真真写的：描红、春联、福字、匾
  xing.ttf  志莽行书      两个人各写半副的另一只手、写给 TA 的
  cao.ttf   刘建毛草      写熟了以后的行草、大字
都是 OFL 1.1（client/art/ink/OFL.txt）。chars.txt 是裁进去的字，tools/build-content.mjs 照它查：爱好里 ink 写了没裁的字会报错，再跑一遍这个就行。

用法：python3 tools/art/ink_fonts.py    依赖：pip install fonttools
"""
import hashlib
import json
import pathlib
import tempfile
import urllib.request

from fontTools import subset

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "client/art/ink"
GF = "https://raw.githubusercontent.com/google/fonts/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/"
FONTS = {
    "kai": ("mashanzheng/MaShanZheng-Regular.ttf", "6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb"),
    "xing": ("zhimangxing/ZhiMangXing-Regular.ttf", "644e0cae9b40f0b10ab729a01bd32032e3973bac22be3dccae01bf6ae7fde969"),
    "cao": ("liujianmaocao/LiuJianMaoCao-Regular.ttf", "cab396b91a5b7c0b4005a35891180d06e6751f5ac261fe680aec65c1ae209033"),
}


def written() -> str:
    """内容里写的（ink）和落款要用的数目字。没跑过 npm run content 也行：直接从 yaml 里抠"""
    chars = set("一二三四五六七八九十岁")
    for f in ("live.yaml", "vary.yaml"):
        for row in (ROOT / "content/pursuits" / f).read_text(encoding="utf-8").splitlines():
            if "ink: [" in row:
                chars |= {c for c in row.split("ink: [", 1)[1].split("]", 1)[0] if "\u4e00" <= c <= "\u9fff"}
    return "".join(sorted(chars))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    chars = written()
    for name, (path, sha) in FONTS.items():
        with tempfile.TemporaryDirectory() as tmp:
            src = pathlib.Path(tmp) / "src.ttf"
            data = urllib.request.urlopen(GF + path, timeout=120).read()
            assert hashlib.sha256(data).hexdigest() == sha, f"{path} 校验和不对"
            src.write_bytes(data)
            opt = subset.Options(layout_features=[], hinting=False, name_IDs=[0, 1, 2, 13, 14], notdef_outline=False)
            font = subset.load_font(str(src), opt)
            missing = [c for c in chars if ord(c) not in font.getBestCmap()]
            assert not missing, f"{name} 没有这几个字：{missing}"
            cut = subset.Subsetter(opt)
            cut.populate(text=chars)
            cut.subset(font)
            subset.save_font(font, str(OUT / f"{name}.ttf"), opt)
    (OUT / "chars.txt").write_text(chars + "\n", encoding="utf-8")
    print(f"✓ {len(chars)} 个字，三种：" + "、".join(f"{n} {(OUT / f'{n}.ttf').stat().st_size // 1024} KB" for n in FONTS))


if __name__ == "__main__":
    main()
