# 真录音的原料

`tap.flac`（自来水）和 `dishes.flac`（洗碗）截自 Google 的 Speech Commands v0.02 数据集里的
`_background_noise_/running_tap.wav`（28~44 秒）和 `doing_the_dishes.wav`（43~66 秒），Pete Warden 2017 年录。
许可 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，出处
<https://storage.googleapis.com/download.tensorflow.org/data/speech_commands_v0.02.tar.gz>。

16 kHz 单声道。`tongsui_audio/tape.py` 读它们，剪、滤、叠到游戏的声音里（流水、后厨、刷碗、澡堂）。署名见 `client/audio/LICENSE.md`。
加新的录音先核实许可，写进这里和那份文件。
