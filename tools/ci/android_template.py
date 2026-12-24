"""导出模板里补一项：系统设置变了，别把开着的游戏拆掉重建。

安卓碰到「配置变了」（字体大小、粗体字、换壁纸带来的主题色……），会把界面拆掉再搭一个，除非清单里写明「我自己接着」。
Godot 的界面一拆，引擎就整个关掉，游戏当场退出；自带模板漏写了好几项。这里把它们补上，在导出以前改模板里的
AndroidManifest.xml（二进制的，只改一个整数，长度不变），Godot 照旧拿去打包签名。

python3 tools/ci/android_template.py <模板.apk>…          改
python3 tools/ci/android_template.py --check <装好的.apk>  只看，没补上就退出码 1
"""
import os
import struct
import sys
import zipfile

ATTR = 0x0101001F  # android:configChanges
NEED = {  # R.attr.configChanges 的各位
    0x0008: "touchscreen",
    0x4000: "colorMode",
    0x8000: "grammaticalGender",
    0x10000000: "fontWeightAdjustment",
    0x40000000: "fontScale",
    0x80000000: "assetsPaths",  # 换壁纸、换主题色；Android 12 起
}
ALL = sum(NEED)


def spots(xml: bytes) -> list[int]:
    """清单里每个 configChanges 的值在第几个字节。"""
    if struct.unpack_from("<H", xml)[0] != 0x0003:
        raise SystemExit("不是二进制的 AndroidManifest.xml")
    ids: list[int] = []
    out = []
    at = struct.unpack_from("<H", xml, 2)[0]
    while at + 8 <= len(xml):
        kind, head, size = struct.unpack_from("<HHI", xml, at)
        if kind == 0x0180:  # 资源号对照表：第几个字符串是哪个属性
            ids = list(struct.unpack_from(f"<{(size - head) // 4}I", xml, at + head))
        elif kind == 0x0102:  # 一个标签开头
            ext = at + head
            start, each, count = struct.unpack_from("<HHH", xml, ext + 8)
            for i in range(count):
                a = ext + start + i * each
                name = struct.unpack_from("<I", xml, a + 4)[0]
                if name < len(ids) and ids[name] == ATTR:
                    out.append(a + 16)
        if size <= 0:
            break
        at += size
    return out


def missing(xml: bytes) -> list[str]:
    where = spots(xml)
    if not where:
        return ["configChanges"]
    return [n for bit, n in NEED.items() if any(not struct.unpack_from("<I", xml, at)[0] & bit for at in where)]


def patch(path: str) -> None:
    tmp = path + ".tmp"
    with zipfile.ZipFile(path) as src:
        xml = bytearray(src.read("AndroidManifest.xml"))
        where = spots(xml)
        if not where:
            raise SystemExit(f"{path}：清单里找不到 configChanges，模板换样子了？")
        for at in where:
            struct.pack_into("<I", xml, at, struct.unpack_from("<I", xml, at)[0] | ALL)
        with zipfile.ZipFile(tmp, "w") as dst:
            for one in src.infolist():
                # 压得松一点快二十秒；Godot 出包时会自己重压
                dst.writestr(one, bytes(xml) if one.filename == "AndroidManifest.xml" else src.read(one.filename), one.compress_type, 1)
    os.replace(tmp, path)
    print(f"{path}：补上 {'、'.join(NEED.values())}")


if __name__ == "__main__":
    if sys.argv[1] == "--check":
        with zipfile.ZipFile(sys.argv[2]) as z:
            lack = missing(z.read("AndroidManifest.xml"))
        if lack:
            sys.exit(f"系统设置一变游戏会退出，清单里漏了：{'、'.join(lack)}")
        print("清单里该接着的系统设置变化都写了")
    else:
        for p in sys.argv[1:]:
            patch(p)
