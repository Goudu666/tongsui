# 声音的来源和许可

旋律、编曲、声景、音效都是《同岁》原创，随仓库同一授权。下面是用到的别人的录音。

## 自来水和洗碗：Speech Commands v0.02 的背景声（CC BY 4.0）

`amb/{creek_babble,kitchen,bathhouse,dish_a,dish_b,dish_c}.ogg`、`sfx/act_{bath,dish_wash,feast}.ogg` 里用到了
“Speech Commands: A public dataset for single-word speech recognition”（Pete Warden / Google，2017，v0.02）
里的 `running_tap.wav` 和 `doing_the_dishes.wav`，许可是 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。
改动：截取、滤波、调音量、和合成的声音叠在一起。原料在 `tools/audio/recordings/`。

## 新写的歌里的鼓和特效：sonic-pi-samples（CC0）

`songs/*.ogg` 里的单发采样（鼓、镲、特效）取自 [sonic-pi 的 etc/samples](https://github.com/sonic-pi-net/sonic-pi/tree/dev/etc/samples)，
CC0，不要求署名，记在这里方便查。旋律、和声、编曲原创；其余乐器是下面的 MuseScore_General 音色库和程序合成。每首用了什么写在 `songs/songs.json` 的 `credits`。

## 新写的歌里的真鼓：Colombo Acoustic Drumkit（GPL-2+，附作曲例外）

`songs/` 里 `credits` 写了它的那几首，鼓是 Marcos Guglielmetti 录的 [Colombo Acoustic Drumkit](https://packages.ubuntu.com/noble/hydrogen-drumkits)（2006）。
许可是 GPL-2+，带一条例外：把采样混进自己写的曲子，曲子不因此受 GPL 约束。这里只有混好的曲子，没有单独的采样；采样也不在仓库里。

## 配乐和部分环境声的乐器：MuseScore_General 音色库（MIT，部分 PD / CC0）

`music/*.ogg` 和 `amb/mus_*.ogg` 等里的钢琴、吉他、大提琴、单簧管、竖笛、口琴、鼓等，是用这个音色库里的录音渲染的
（`tools/audio/tongsui_audio/sampler.py`，从 Ubuntu 软件源的 `musescore-general-soundfont_0.2.1-1_all.deb` 取，校验 sha256）。
音色库本身不在仓库里。许可全文：

```
MuseScore_General_HQ SoundFont (MIT, parts PD or CC0):

MuseScore Drumline (MDL) samples (CC0) by S. Christian Collins & Amir Oosman
Splendid Grand piano from AKAI S5000 (verified Public Domain)

Marching Cymbals: open crash samples from Versilian Community Sample Library
https://github.com/sgossner/VCSL (CC0) by Sam Gossner

Ensemble strings from Versilian Studios Chamber Orchestra (VSCO) 2.1.1
Community Edition (CC0) by Sam Gossner, Simon Dalzell, Elan Hickler/Soundemote

Adaptation for MuseScore_General Copyright © 2018-2021 S. Christian Collins
Debian packaging, Metronome/documentation © 2018-2021 mirabilos <m@mirbsd.org>

Fluid (R3) Mono GM soundfont (MIT):

Mono version Copyright © 2014-2017 Michael Cowgill
Temple Blocks instrument Copyright © 2002 Ethan Winer
Drumline Cymbals Copyright © 2016 Michael Schorsch

(Original Stereo version) Fluid (R3) GM SoundFont (MIT):

Copyright © 2000-2002, 2008 Frank Wen <getfrank@gmail.com>
Inclusion into Debian derivatives © 2008 Toby Smithe

Fluid was constructed in part from samples found in the public
domain that I [Frank Wen] edited/cleaned/remixed/programmed and
largely from recordings of my own and in conjunction with the
people below who helped along the way: Suren M. Seron,
Scott Hanan, Steve Aupperle, Chris Gillman, Alex Taubr,
Chris Prola, Andrew Klenk, Winfried Hubbe, Dylan, Tim, Gort,
Uros Katic, Ethan Winer (http://www.ethanwiner.com)

Permission is hereby granted, free of charge, to any person
obtaining a copy of this software and associated documentation
files (the "Software"), to deal in the Software without
restriction, including without limitation the rights to use,
copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following
conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES
OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
OTHER DEALINGS IN THE SOFTWARE.
```
