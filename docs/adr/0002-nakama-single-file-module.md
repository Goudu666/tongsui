# 0002 用 Nakama；服务端是全局脚本，拼成一个 ES5 文件

- 状态：已采纳
- 日期：2026-11，2026-12-19 补记

## 背景

联机需要账号、两人配对、一个权威的实时房间、存档。这些不好玩，但必须做对。
项目是一个人在做，服务器要一条命令能起、能备份、能回滚。

## 决定

- 用 Nakama 3.41 加 PostgreSQL 16：设备登录、存储、通知、权威房间（10 tick/秒）都是现成的。
- 服务端逻辑用 TypeScript 写。Nakama 的 JS 运行时不支持 ES Module，所以 `server/src/` 里所有文件都是全局脚本：
  没有 `import` / `export`，由 `tsc` 按 `outFile` 拼成一个 `build/index.js`，目标是 ES5。类型集中在 `types.ts`。
- 因为名字都在一个全局空间里，函数按所属模块加前缀：`lifeXxx`（sim）、`worldXxx`（world）、`growthXxx`、`storyXxx`、`kidXxx`……

## 没选的

- **Colyseus**：更轻，但账号和存储要自己做。
- **自己写 WebSocket 服务器**：会话、房间生命周期、条件写入都要自己做对。
- **打包器（rollup / esbuild）把模块打成一个文件**：多一层构建和一份要对的 source map；现在的规模用前缀约定够了。

## 后果

- 部署只有一个文件：`ship.sh` 把 `index.js` 换上去就行，Release 里也挂着它。
- 没有运行时依赖：`server/package.json` 里全是开发依赖。
- 模块边界靠约定，编译器不拦。所以要有护栏测试看着（只有 `main.ts` 出现 `nkruntime` 之类）。
- Nakama 会把全局对象冻住，内容的索引不能在加载时往全局对象上写。`arch.test.mjs` 第 8 项在冻住的全局对象上建一遍索引。
- 单文件、无模块的写法在文件多了以后不好找东西：`main.ts`、`world.ts`、`sim.ts` 都过了一千行。按职责拆文件不受这条决定限制，只是拆完仍是全局脚本。（2026-12-20：`main.ts` 已经这样拆成五个壳文件。）
- 什么时候重新考虑：Nakama 的运行时支持模块了，或者规则文件之间的隐式依赖开始出错。
