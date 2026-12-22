# 发束素材 `vroid_hair.npz`

只有头发的网格（位置、UV、面、每束从哪到哪），约 250 KB。`groom.py` 的 `borrow` 拿它当底，再改形、分束、加碎发。

| 束号 | 出自 | 用在哪 |
| --- | --- | --- |
| 0–113 | VRoid Studio 样例 `HairSample_Male` | 小满的刘海和后脑 |
| 114–171 | VRoid Studio 样例 `HairSample_Female` | 阿蘅的刘海和贴头皮那层 |
| 172–200 | 同一个镜像里的第三个头，VRM 文件里 `licenseName` 写的是 CC0；是谁没核实到，多半是官方的 `Sendagaya_Shino`（千驮谷篠） | 阿蘅后脑的里外两层（172–195），剩下的没用 |

- 许可：都是 CC0。两个 `HairSample` 有官方说明，见 [VRoid 帮助页](https://vroid.pixiv.help/hc/en-us/articles/4402614652569-Do-VRoid-Studio-s-sample-models-come-with-conditions-of-use-)。
- 文件取自镜像 [madjin/vrm-samples](https://github.com/madjin/vrm-samples) 的 `vroid/beta/`。
- 同一批里的 `AvatarSample_A/B/C` 不是 CC0，不要用。
