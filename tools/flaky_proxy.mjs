// 一条会使坏的网线：夹在客户端和 Nakama 中间转发 TCP，随时能改成哪一种坏法。测断线重连用（tools/weak_net.sh）。
//   node tools/flaky_proxy.mjs --listen=7360 --to=127.0.0.1:7350 --control=7361 [--bind=0.0.0.0]
//   curl 'http://127.0.0.1:7361/?mode=hole'
// 坏法：
//   ok    正常转发。以前坏掉的那些连接不会活过来（手机换了网，老连接就是死的）
//   hole  掉进黑洞：两头的字节都吞掉，也不说断了。新连接连得上，发什么都没有回音
//   deaf  HTTP 都好，WebSocket 握手也过，过了握手就再没有回音（刚连上又没信号了）
//   cut   当场掐断所有连接，新来的也掐
import net from 'node:net';
import http from 'node:http';

const arg = (k, d) => (process.argv.find((a) => a.startsWith(`--${k}=`)) || `--${k}=${d}`).split('=')[1];
const [host, port] = arg('to', '127.0.0.1:7350').split(':');
const bind = arg('bind', '127.0.0.1');
let mode = 'ok';
const pairs = new Set();

net.createServer((a) => {
  if (mode === 'cut') { a.destroy(); return; }
  const b = net.connect(Number(port), host);
  const p = { a, b, dead: mode === 'hole', ws: false, answered: false };
  pairs.add(p);
  a.on('data', (d) => {
    if (!p.ws && /upgrade: websocket/i.test(d.toString('latin1', 0, 2048))) p.ws = true;
    if (!p.dead) b.write(d);
  });
  b.on('data', (d) => {
    if (p.dead) return;
    a.write(d);
    if (p.ws && !p.answered) { p.answered = true; if (mode === 'deaf') p.dead = true; }
  });
  const end = () => { if (!p.dead) { a.destroy(); b.destroy(); } pairs.delete(p); };
  for (const s of [a, b]) { s.on('close', end); s.on('error', end); }
}).listen(Number(arg('listen', 7360)), bind);

http.createServer((q, r) => {
  mode = new URL(q.url, 'http://x').searchParams.get('mode') || mode;
  for (const p of pairs) {
    if (mode === 'hole' || (mode === 'deaf' && p.ws)) p.dead = true;
    if (mode === 'cut') { p.a.destroy(); p.b.destroy(); }
  }
  r.end(mode + '\n');
}).listen(Number(arg('control', 7361)), bind);
