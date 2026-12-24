// 真开一个浏览器看网页版：静态服务、调试口都用 Node 自带的。smoke.mjs（冒烟）和 trace.mjs（录开门清单）共用。
import http from "node:http";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawn, spawnSync } from "node:child_process";

const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png" };
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** 打开 dir 里的 index.html。返回 send（直接喊调试口）、goto、eval、press、shot、settle、close，还有 served：取过哪些文件、多少字节 */
export async function openPage(dir, query = "") {
  const root = path.resolve(dir);
  const chrome = [process.env.CHROME, "google-chrome", "chromium", "chromium-browser", "/opt/pw-browsers/chromium"]
    .find((c) => c && spawnSync(c, ["--version"]).status === 0);
  if (!chrome) throw new Error("找不到浏览器，用 CHROME=<路径> 指一个");
  const served = [];
  const server = http.createServer((req, res) => {
    const file = path.join(root, decodeURIComponent(new URL(req.url, "http://x").pathname).replace(/\/$/, "/index.html"));
    if (!file.startsWith(root + path.sep) || !fs.existsSync(file)) return res.writeHead(404).end();
    const size = fs.statSync(file).size;
    served.push([path.relative(root, file), size]);
    res.writeHead(200, { "content-type": TYPES[path.extname(file)] || "application/octet-stream", "content-length": size });
    fs.createReadStream(file).pipe(res);
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), "tongsui-web-"));
  const browser = spawn(chrome, ["--headless=new", "--no-sandbox", "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--window-size=960,540",
    "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--mute-audio", "about:blank"], { stdio: "ignore" });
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
  /** 等不到回话就当页面卡死 */
  const send = (method, params = {}, timeout = 60000) => new Promise((ok, no) => {
    const mine = ++id;
    const t = setTimeout(() => no(new Error(`页面 ${timeout / 1000} 秒没有回话（${method}）`)), timeout);
    waiting.set(mine, (r) => { clearTimeout(t); ok(r); });
    ws.send(JSON.stringify({ id: mine, method, params }));
  });
  const page = {
    send, served,
    goto: () => send("Page.navigate", { url: `http://127.0.0.1:${server.address().port}/index.html${query}` }),
    eval: async (expression) => (await send("Runtime.evaluate", { expression })).result.value,
    shot: async () => (await send("Page.captureScreenshot", { format: "png" })).data,
    press: async (key, code) => {
      for (const type of ["keyDown", "keyUp"]) await send("Input.dispatchKeyEvent", { type, key, code: key, windowsVirtualKeyCode: code, text: type === "keyDown" && key === "Enter" ? "\r" : undefined });
      await sleep(500);
    },
    /** 等它不再读新东西（连着六秒没读），最多等 most 秒 */
    settle: async (most) => {
      const since = Date.now();
      let last = -1, quiet = Date.now();
      while (Date.now() - since < most * 1000 && (last <= 0 || Date.now() - quiet < 6000)) {
        await sleep(1000);
        const n = await page.eval("globalThis.TongsuiPack?.reads?.length || 0");
        if (n !== last) { last = n; quiet = Date.now(); }
      }
    },
    close: () => { browser.kill("SIGKILL"); server.close(); },
  };
  await send("Page.enable");
  return page;
}
