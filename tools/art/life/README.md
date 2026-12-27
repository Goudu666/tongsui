# 真人的动作：出处、许可、怎么抽

`client/art3d/humans/life.json`（站着、坐着干活时身子的底子）、`steps.json`（整段的舞步）和 `strokes.json`（游泳划水的一圈）抽自 CMU 的动作捕捉库。原始文件没有收进仓库，只收了抽出来的数，三份一共 107 KB。

- 来源：CMU Graphics Lab Motion Capture Database，<http://mocap.cs.cmu.edu>。用的是 Bruce Hahne 转成 BVH 的那一版，取自镜像 [una-dinosauria/cmu-mocap](https://github.com/una-dinosauria/cmu-mocap)，提交 `09a07f54f3bbb58797325f009282d0b2048a2871`。
- 许可：镜像里的 `READMEFIRST.txt` 写着 “This data is free for use in research and commercial projects worldwide.”。可以放进要卖的东西里，但不要把原始数据拿去单卖。
- 对方请求写上的致谢：

> The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

看过没用的：Bandai Namco 的动作集只许非商用，不能用；100STYLE（CC BY 4.0）和 Quaternius 的动作库（CC0）许可没问题，这回没下。

## 用了哪几段

| 名字 | 哪一段 | 是什么 |
| --- | --- | --- |
| `wait`、`wait2`、`lady`、`gangly`、`old` | 40_10、137_28、137_23、137_19、137_32 | 等车、等人：寻常人、端着点的女人、手脚没处放的半大小子、老人 |
| `busy`、`keys`、`tell` | 80_69、80_70、19_08 | 刷漆、弹琴、比划着说话 |
| `twist`、`charleston`、`kick`、`groove`、`chicken` | 141_12、93_08、93_03、111_05、143_34 | 扭扭舞、花样查尔斯顿、查尔斯顿、随便跳、小鸡舞 |
| `frog`、`crawl`、`back`（`strokes.json`） | 126_05、125_06、126_02 | 蛙泳、自由泳、仰泳，趴在架子上录的 |

趴在架子上录，腿伸不直、身子滚不开，`bake.py` 的 `stroke()` 收了仰泳往下塌的腰，把蛙泳左右理成一样；滚身子、伸腿在 `swim3d.gd` 里再放开一点。

## 重新抽、重新量

```bash
git clone --filter=blob:none https://github.com/una-dinosauria/cmu-mocap 某处
python3 tools/art/life/bake.py 某处            # 写 life.json、steps.json、strokes.json，要 numpy、scipy
godot --headless --path client -s res://../tools/shots/joints.gd -- --out=/tmp/joints qing:young:idle:60 mei:young:walk:20 qing:teen:dance:8
python3 tools/art/life/measure.py 某处 /tmp/joints
```

加一段舞：在 `bake.py` 的 `STEPS` 里写哪一段、哪几秒，它自己找头尾接得上的一圈；再到 `client/scripts/world3d/steps3d.gd` 的 `SET` 里排进去。
