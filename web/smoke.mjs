// 网页版的开门冒烟：真开一个浏览器，在标题页点进去，看画面还在不在走。
//   node web/smoke.mjs <网页版目录> [出图目录]      浏览器用 CHROME 指定，不给就找常见的几个名字
// 起因：网页版没有线程，等后台线程的地方会原地转圈，画面死在标题页；服务器那半的测试（local.test.mjs）和导出都看不出来。
import fs from "node:fs";
import path from "node:path";
import { openPage, sleep } from "./browser.mjs";

const dir = path.resolve(process.argv[2] || "build/web");
const shots = process.argv[3];
const DOORS = [["一个人过", 0], ["逛河畔里", 2]]; // 标题页的按钮：名字、从头一个往下数几格
let bad = 0;
const page = await openPage(dir);
try {
  const { send, press } = page;
  const frames = () => page.eval("window.__frames || 0");
  await send("Page.addScriptToEvaluateOnNewDocument", { source: "(function f(){ window.__frames = (window.__frames || 0) + 1; requestAnimationFrame(f); })()" });
  for (const [name, down] of DOORS) {
    try {
      await page.goto();
      await sleep(15000);
      const title = await page.shot();
      for (let i = 0; i < down; i++) await press("ArrowDown", 40);
      await press("Enter", 13);
      await sleep(8000);
      // 卡死是一帧都不走；没有显卡的机器头几秒慢得很，所以数够三帧就算活着，最多等一分钟
      const before = await frames();
      const since = Date.now();
      let moved = 0;
      while (moved < 3 && Date.now() - since < 60000) {
        await sleep(1000);
        moved = (await frames()) - before;
      }
      const took = Math.round((Date.now() - since) / 1000);
      const inside = await page.shot();
      if (shots) {
        fs.mkdirSync(shots, { recursive: true });
        fs.writeFileSync(path.join(shots, `${down}.png`), Buffer.from(inside, "base64"));
      }
      if (moved < 3) throw new Error(`一分钟只走了 ${moved} 帧`);
      if (title === inside) throw new Error("按了没反应，还停在标题页");
      // 边玩边下（stream.mjs）：有几回是玩到了才现取的，多了说明 web/first.txt 旧了，重录一遍（trace.mjs）
      const late = await page.eval("TongsuiPack.late");
      if (await page.eval("TongsuiPack.lost")) throw new Error("有东西没取下来");
      console.log(`✓ ${name}：进去了，${took} 秒走了 ${moved} 帧，现取 ${late} 回`);
    } catch (e) {
      bad++;
      console.error(`✗ ${name}：${e.message}`);
      break; // 页面卡死以后调试口也不回话，后面的不用试了
    }
  }
} finally {
  page.close();
}
process.exit(bad ? 1 : 0);
