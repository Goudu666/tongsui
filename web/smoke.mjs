// 网页版的开门冒烟：真开一个浏览器，在标题页点进去，看画面还在不在走。
//   node web/smoke.mjs <网页版目录> [出图目录]      浏览器用 CHROME 指定，不给就找常见的几个名字
// 起因：网页版没有线程，等后台线程的地方会原地转圈，画面死在标题页；服务器那半的测试（local.test.mjs）和导出都看不出来。
// 只用 Node 自带的东西：静态服务、WebSocket 接调试口。
import http from "node:http";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawn, spawnSync } from "node:child_process";

const dir = path.resolve(process.argv[2] || "build/web");
const shots = process.argv[3];
const DOORS = [["一个人过", 0], ["逛河畔里", 2]]; // 标题页的按钮：名字、从头一个往下数几格
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png" };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const chrome = [process.env.CHROME, "google-chrome", "chromium", "chromium-browser", "/opt/pw-browsers/chromium"]
  .find((c) => c && spawnSync(c, ["--version"]).status === 0);
if (!chrome) throw new Error("找不到浏览器，用 CHROME=<路径> 指一个");

const server = http.createServer((req, res) => {
  const file = path.join(dir, decodeURIComponent(new URL(req.url, "http://x").pathname).replace(/\/$/, "/index.html"));
  if (!file.startsWith(dir + path.sep) || !fs.existsSync(file)) return res.writeHead(404).end();
  res.writeHead(200, { "content-type": TYPES[path.extname(file)] || "application/octet-stream" });
  fs.createReadStream(file).pipe(res);
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));

const profile = fs.mkdtempSync(path.join(os.tmpdir(), "tongsui-web-"));
const browser = spawn(chrome, ["--headless=new", "--no-sandbox", "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--window-size=960,540",
  "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--mute-audio", "about:blank"], { stdio: "ignore" });

/** 接上调试口：send 等不到回话就当页面卡死 */
async function attach() {
  const portFile = path.join(profile, "DevToolsActivePort");
  for (let i = 0; i < 100 && !fs.existsSync(portFile); i++) await sleep(200);
  const port = fs.readFileSync(portFile, "utf8").split("\n")[0];
  const pages = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
  const ws = new WebSocket(pages.find((p) => p.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  const waiting = new Map();
  let id = 0;
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data);
    waiting.get(m.id)?.(m.result);
    waiting.delete(m.id);
  };
  return (method, params = {}, timeout = 60000) => new Promise((ok, no) => {
    const mine = ++id;
    const t = setTimeout(() => no(new Error(`页面 ${timeout / 1000} 秒没有回话（${method}）`)), timeout);
    waiting.set(mine, (r) => { clearTimeout(t); ok(r); });
    ws.send(JSON.stringify({ id: mine, method, params }));
  });
}

let bad = 0;
try {
  const send = await attach();
  const frames = async () => (await send("Runtime.evaluate", { expression: "window.__frames || 0" })).result.value;
  const press = async (key, code) => {
    for (const type of ["keyDown", "keyUp"]) await send("Input.dispatchKeyEvent", { type, key, code: key, windowsVirtualKeyCode: code, text: type === "keyDown" && key === "Enter" ? "\r" : undefined });
    await sleep(500);
  };
  await send("Page.enable");
  await send("Page.addScriptToEvaluateOnNewDocument", { source: "(function f(){ window.__frames = (window.__frames || 0) + 1; requestAnimationFrame(f); })()" });
  for (const [name, down] of DOORS) {
    try {
      await send("Page.navigate", { url: `http://127.0.0.1:${server.address().port}/index.html` });
      await sleep(15000);
      const title = (await send("Page.captureScreenshot", { format: "png" })).data;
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
      const inside = (await send("Page.captureScreenshot", { format: "png" })).data;
      if (shots) {
        fs.mkdirSync(shots, { recursive: true });
        fs.writeFileSync(path.join(shots, `${down}.png`), Buffer.from(inside, "base64"));
      }
      if (moved < 3) throw new Error(`一分钟只走了 ${moved} 帧`);
      if (title === inside) throw new Error("按了没反应，还停在标题页");
      console.log(`✓ ${name}：进去了，${took} 秒走了 ${moved} 帧`);
    } catch (e) {
      bad++;
      console.error(`✗ ${name}：${e.message}`);
      break; // 页面卡死以后调试口也不回话，后面的不用试了
    }
  }
} finally {
  browser.kill("SIGKILL");
  server.close();
}
process.exit(bad ? 1 : 0);
