# 声音生成器

《同岁》的配乐、环境音、音效全部由这里的 Python 代码生成。配乐的乐器取自录下来的音色库（MIT），许可见 [client/audio/LICENSE.md](../../client/audio/LICENSE.md)。
设计思路和每个声音的用途见 [docs/AUDIO.md](../../docs/AUDIO.md)。

和美术生成器（`tools/art/`）是同一个想法：改一个数、重新跑一遍，整套声音一起变。

## 运行

```bash
pip install -r tools/audio/requirements.txt      # numpy、scipy、pyfluidsynth
# 配乐还要系统里的 libfluidsynth（apt install libfluidsynth3 / brew install fluid-synth）；音色库第一次用时自动下载（75 MB）
# 另外需要命令行里有 ffmpeg（带 libvorbis）：macOS 上 brew install ffmpeg

python3 tools/audio/build_audio.py               # 全部，四核约四分钟 → client/audio/
python3 tools/audio/build_audio.py music         # 只做配乐（最慢的一部分）
python3 tools/audio/build_audio.py amb sfx       # 只做环境音和音效（几秒）
python3 tools/audio/build_audio.py --only whistle_a,radio,child   # 只做指定的几个
TONGSUI_AUDIO_OUT=/tmp/try python3 tools/audio/build_audio.py music --only old   # 生成到别处试听，不碰 client/audio
```

生成结果已经提交，不改声音不用跑。生成后用 Godot 打开一次项目让它重新导入。
同一份代码两次生成的文件逐字节相同（随机数的种子从素材名派生，编码器加了 `-bitexact`）。

## 结构

| 文件 | 内容 |
| --- | --- |
| `tongsui_audio/dsp.py` | 底层：包络、滤波、噪声、混响、响度（BS.1770）、循环无缝、导出 |
| `tongsui_audio/inst.py` | 乐器。拨的（八音盒、吉他、钢琴、颤音琴……）和吟的（竖笛、口琴、大提琴、单簧管……） |
| `tongsui_audio/sampler.py` | 真乐器：把 `inst.py` 里同名的乐器换成音色库里的录音，校音准、起音、力度、滑音 |
| `tongsui_audio/music.py` | 主题的谱子（A 曲、B 曲）、五个阶段的编曲和 morn / eve 两层、默契乐句、标题 / 投胎 / 一生 |
| `tongsui_audio/highlight.py` | 高光：关口揭晓（rise / pass / top / miss）和长大（grow_*） |
| `tongsui_audio/amb.py` | 河畔里的环境音：循环（`LOOPS`）和单发（`SHOTS`） |
| `tongsui_audio/sfx.py` | 界面音、行动音、脚步 |
| `analyze.py` | 量响度、真峰、刺耳带、音高、画频谱图；`--game` 按 mix_table.gd 算游戏里多响 |
| `ear.py` | 机器耳朵：让听音模型说这个声音像什么（`pip install ai-edge-litert`） |
| `build_audio.py` | 入口。并行渲染，写 `client/audio/manifest.json` |

## 怎么改

- **换一件乐器的音色**：改 `sampler.py` 的 `PLUCK` / `LINE` 里那一行（音色库里的乐器号、高切、力度范围）。还是合成的那几件在 `inst.py`。
- **改旋律**：`music.py` 的 `Q_FULL` / `M_FULL`（青 / 梅），每个音是 `(拍, 时值, 级, 八度)`；和弦在 `PROG`。
- **改某个阶段的乐器、速度、混响**：`music.py` 的 `STAGES`。各轨的相对响度在 `BALANCE`。
- **加环境音**：在 `amb.py` 写一个返回 numpy 数组的函数，登记到 `LOOPS` 或 `SHOTS`，
  再到 `client/audio/soundscape.json` 里写它在哪儿、几点、哪个年代响。
- **听一下改得对不对**：没有声卡的机器上可以录游戏里的实际混音，见 docs/AUDIO.md §7。
