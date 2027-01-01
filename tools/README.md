# tools/ 里有什么

分四类：CI 每次都跑的门禁、改了数值手动跑的量表、生成美术和声音的、截图录屏的。
加新脚本时在这里登记一行，写清它属于哪一类；不再用的直接删，别留着。

## 门禁（CI 每次都跑）

| 脚本 | 做什么 | CI 里在哪 |
| --- | --- | --- |
| `build-content.mjs` | 把 `content/*.yaml` 校验后生成 `client/data/*.json` 和 `server/src/content.generated.ts`。`npm run content` | `build` → 服务端，随后 `git diff --exit-code` 查生成的文件提交了没有 |
| `check-shaders.mjs` | 着色器的静态巡检：括号配平、`smoothstep(a, b, x)` 不许新写反（存量 8 处只提醒）、不许新加 `global uniform`、3D 图懒加载、人偶缩放两边一致 | `build` → 服务端 |
| `ci/commit_identity.sh` | 三条协作分支的新提交按项目姓名和邮箱核对，所有非自动更新 PR 的作者不许是 AI，提交信息不许带 AI 的 `Co-Authored-By` 和会话链接尾巴（`CLAUDE.md` 4.1）。本地：`bash tools/ci/commit_identity.sh` | `build` → 服务端（只在 PR 上） |
| `check-events.mjs` | 事件的字数、方言预算、有没有得选。`--all` 全查，旧事件超字数只提醒 | `build` → 服务端 |
| `text-lint.mjs` | 文风和重复度。`--base origin/main` 只看这个分支新写、改过的文字，硬规则不过才拦。`npm run lint:text` 是全库体检，只报不拦 | `build` → 服务端（只在 PR 上） |
| `../eslint.config.mjs` | 静态检查，`npm run lint`。只查写出来多半是笔误的，不管格式；「没用到的变量」是提醒，条数被 `--max-warnings` 钉住，只许少不许多 | `build` → 服务端 |
| `playthrough.mjs` | 通关机器人：两个「人」在真房间里从配对玩到这一世走完 | `npm run server:test` 的最后一步 |
| `paths.mjs` | 活法模拟（见下）。`server/test/` 里的 `paths`、`means`、`legacy` 三个测试引用它 | 随服务端测试 |
| `ci/client_unit.sh` | 跑 `client/tests/unit_*.gd`（其中 `unit_parse.gd` 把每个脚本都读一遍，`unit_shaders.gd` 把每个着色器都编一遍，`unit_main_refs.gd` 查界面帮手里的 `m.xxx` 在 `main.gd` 上都有；日志里有 `SCRIPT ERROR` / `SHADER ERROR` 就算没过） | `build` → 客户端单测 |
| `ci/e2e_online.sh` | 真 PostgreSQL、真 Nakama、两个真 Godot 客户端联机 | `build` → 端到端 |
| `ci/build_apk.sh` | 拉插件和字体、裁字体、写服务器地址、冒烟、导出并签名 APK | `build` → 导出 APK |
| `subset_font.py` | 把字体裁成游戏里会出现的字 | `ci/build_apk.sh` 和 `web/build.sh` 调 |
| `fetch_addons.sh` | 拉字体；`--update-nakama` 升级随仓库的 nakama-godot 插件 | 端到端和出包前 |

部署脚本的冒烟在 `deploy/ci-smoke.sh`，网页单机版的构建和冒烟在 `web/`。

## 量表（改了数值手动跑）

都是让机器人按真实规则把人生过很多遍，打印分布。先 `npm run build`。测试只钉「谁高谁低」，具体的数看这些。

| 脚本 | 量什么 | 什么时候跑 | 设计说明 |
| --- | --- | --- | --- |
| `balance.mjs` | 成长曲线、寿命、结局的分布。`npm run balance` | 改了 `rules.yaml` | `docs/GROWTH.md` |
| `paths.mjs` | 十二种活法各有多少人够得着每条关口线 | 改了分数线 | `docs/GDD.md` 第 4 节 |
| `sprint.mjs` | 每道关有没有得拼 | 改了关口 | `docs/GROWTH.md` |
| `primary.mjs` | 九到十二岁「小升初」冲刺 | 改了童年的关口 | `docs/GROWTH.md` 5.6 节 |
| `career.mjs` | 两道升迁关每个行当有没有得拼、升上去挣多少 | 改了职业路线和工钱 | `docs/CAREER.md` |
| `career-means.mjs` | 同一种活法放进殷实、小康人家各过一遍 | 改了家境相关的线 | `docs/MEANS.md` |
| `origin.mjs` | 三档人家同一种活法各走到哪 | 改了家境 | `docs/MEANS.md` 第八节 |
| `eras.mjs` | 五个出生年代的对比；`--check` 断言默认年代和 `paths.mjs` 一致 | 改了年代内容 | `docs/ERAS.md` |
| `drama.mjs` | 把选完以后的几句照玩的人看见的顺序读出来；`--stat` 数每一件出现几回 | 改了 `content/drama.yaml` | `docs/DRAMA.md` |
| `variety.mjs` | 一局一局有多不一样：重复率、伏笔回收、没得选的事 | 加了一批随机事件 | `docs/EVENTS.md` |

## 手动跑的检查和联机测试

| 脚本 | 做什么 |
| --- | --- |
| `ci/shader_check.sh` | 用真渲染器（xvfb 加 OpenGL 3）把所有着色器编一遍，改了 `client/shaders/` 以后跑。CI 里靠 `unit_shaders.gd` 加日志里的 `SHADER ERROR` 拦，这个能多查出只有真 GL 才报的错 |
| `net_e2e.sh` | 在本机起两个无头 Godot 客户端连本地 Nakama：同框走动，一方硬断 socket 自动重连。CI 里同一个测试由 `ci/e2e_online.sh` 跑 |

## 生成美术和声音

| 目录 | 做什么 | 说明 |
| --- | --- | --- |
| `art/` | 2D 底图、分层、角色和街坊的精灵，都是 Python「印」出来的；`realtime3d/` 给主角的 glb 瘦身；`diorama/`、`pixel/`、`style_lab/` 是定画风时的试样 | `art/README.md` |
| `audio/` | 配乐、环境音、音效全部程序合成；`analyze.py` 量响度 | `audio/README.md`、`docs/AUDIO.md` |

## 截图和录屏（`shots/`）

不进 CI。用假的联机数据（`fake_net.gd`、`*_sample.json`）把界面摆出来截图，评审和写文档用。

- `run.sh <目录>`：各个界面的定点截图。`RES=2400x1080` 看长屏，`NOTCH=110` 假装两边有刘海。
- `tour.sh`、`side_reel.sh`、`reel.sh`、`life_reel.sh`：走一圈的截图和录屏。
- `*3d.gd`、`perf3d.gd`、`perf_enter.gd`：实时 3D 的截图和性能探针。
- `drama_dump.mjs` 加 `drama.gd`：选完以后的几句，一句一张。
- `*_dump.mjs`：从真规则里导出一份数据给截图脚本用。

## 一次性的

| 脚本 | 做什么 |
| --- | --- |
| `make_release_keystore.sh` | 生成正式签名密钥并交给 GitHub Actions，只做一次（`docs/DEPLOY.md`） |
