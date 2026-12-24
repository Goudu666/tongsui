// 双人戏「认座位」（十六七岁，考试前一晚停了电）：一个打手电，一个拿着准考证摸黑往里走，找着了换过来。规矩和底子见 duo.ts。
//
// 打手电的  光往哪儿照随手指头走。光底下桌角的号只有他看得清，点一下就是念出来，两个人都听得见。也能往对方脸上照。
// 找座位的  手里的准考证只有他看得见。点哪张桌子就往哪儿走；那张没照着就是摸黑走，半道撞翻一把椅子，多费一会儿。
// 号是挨着排的，一列往前、一列往后（蛇形）：听见两个号就算得出自己的在哪儿。
// 有的晚上里头蹲着一只猫，光扫到它，两个人都吓一跳。
// 上一世来过的（d.again）：猫一定在，而且认得他们。光扫到它，它不跑，跳到该坐的那张桌子上蹲着；换过手，它又先到了另一张上头。
//
// 服务器替着动（auto）的时候：打手电的先照两张念给你听，再照着你那张等你；找座位的听够两个号就往对的那张走，没人念就瞎走。

/** 四列三行；一列隔多宽、一行隔多深（米），人走多快 */
var TORCH_COLS = 4;
var TORCH_ROWS = 3;
var TORCH_WIDE = 1.9;
var TORCH_DEEP = 1.05;
var TORCH_WALK = 1.7;
/** 光圈多大算照着（桌子的格子）；撞了椅子多费多久 */
var TORCH_LIT = 0.75;
var TORCH_TRIP = 1.3;
/** 坐下以后亮多久再换手 */
var TORCH_SIT = 2.6;
/** 照脸、念号隔多久才算下一回 */
var TORCH_FACE_REST = 1.6;
var TORCH_READ_REST = 0.35;
/** 里头有猫的机会 */
var TORCH_CAT = 0.45;
/** 替着打手电的隔多久换一张；替着走的听见号以后愣多久、没人念的时候多久瞎走一回 */
var TORCH_AUTO_AIM = 1.5;
var TORCH_AUTO_THINK = 1.4;
var TORCH_AUTO_LOST = 7;

interface TorchState {
  turn: number;
  phase: "find" | "sit";
  since: number;
  /** 头一张桌子是几号；两个人各是哪张桌子 */
  base: number;
  want: { [R in Role]: number };
  /** 光照在哪儿（列、行，带小数）、亮着没有 */
  beam: number[];
  on: boolean;
  /** 走的人这会儿在哪张桌子边上（-1 门口）；往哪儿走、什么时候到、撞没撞 */
  at: number;
  to: number;
  arrive: number;
  bump: boolean;
  /** 念出来过、走到过的桌子 */
  said: number[];
  readAt: number;
  cat: number;
  met: boolean;
  /** 第二世：猫这一趟领着路呢（蹲在该坐的那张上）；领到过几回 */
  guide?: boolean;
  guided?: number;
  bumps: { [R in Role]: number };
  dazzle: { [R in Role]: number };
  faceAt: number;
  reads: number;
  auto: { aim: number; go: number };
}
interface DuoState { torch?: TorchState }

function torchHolder(d: DuoState): Role {
  return d.torch!.turn === 0 ? d.lead : lifeOther(d.lead);
}

/** 第 i 张桌子（一行一行数，0 在后排左边）排第几号：头一列从讲台往后，第二列从后往讲台 */
function torchOrder(i: number): number {
  var col = i % TORCH_COLS, row = Math.floor(i / TORCH_COLS); // row 越大越靠讲台
  return col * TORCH_ROWS + (col % 2 === 0 ? TORCH_ROWS - 1 - row : row);
}
function torchNo(t: TorchState, i: number): string {
  return ("000" + (t.base + torchOrder(i))).slice(-4);
}
function torchFar(t: TorchState, i: number): number {
  var dx = t.beam[0] - (i % TORCH_COLS), dy = t.beam[1] - Math.floor(i / TORCH_COLS);
  return Math.sqrt(dx * dx + dy * dy);
}

function torchFresh(s: LifeState, d: DuoState, turn: number) {
  var t = d.torch!;
  t.turn = turn;
  t.phase = "find";
  t.since = d.clock;
  t.at = -1; // 换过来的那个也从门口往里走
  t.to = -1;
  t.said = [];
  t.readAt = -9;
  t.beam = [1.5, -0.6];
  t.on = false;
  if (d.again && turn === 1) { t.cat = t.want[lifeOther(torchHolder(d))]; t.guide = false; } // 猫先到了
  t.auto = { aim: d.clock + TORCH_AUTO_AIM, go: d.clock + TORCH_AUTO_LOST };
  d.moved = { qing: d.clock, mei: d.clock };
}

var DUO_TORCH: DuoScene = {
  open: function (s, c, d) {
    var n = TORCH_COLS * TORCH_ROWS;
    var a = Math.floor(lifeRand(s) * n), b = (a + 2 + Math.floor(lifeRand(s) * (n - 3))) % n;
    var cat = lifeRand(s) < TORCH_CAT ? Math.floor(lifeRand(s) * n) : -1;
    d.torch = {
      turn: 0, phase: "find", since: 0, base: 101 + Math.floor(lifeRand(s) * 800), want: { qing: a, mei: b }, beam: [1.5, -0.6], on: false,
      at: -1, to: -1, arrive: 0, bump: false, said: [], readAt: -9, cat: cat === a || cat === b ? -1 : cat, met: false,
      bumps: { qing: 0, mei: 0 }, dazzle: { qing: 0, mei: 0 }, faceAt: -9, reads: 0, auto: { aim: 0, go: 0 },
    };
    if (d.again) while (d.torch.cat < 0) { var x = Math.floor(lifeRand(s) * n); if (x !== a && x !== b) d.torch.cat = x; }
    torchFresh(s, d, 0);
  },

  input: function (s, c, d, role, body, out) {
    var t = d.torch!;
    if (t.phase !== "find") return;
    if (torchHolder(d) !== role) {
      if (typeof body.go === "number") torchGo(d, t, role, body.go, out);
      return;
    }
    if (Array.isArray(body.beam) && body.beam.length === 2 && isFinite(Number(body.beam[0])) && isFinite(Number(body.beam[1])))
      torchAim(d, t, role, Number(body.beam[0]) / 100, Number(body.beam[1]) / 100, body.on !== false, out);
    else if (body.on === false && t.on) { t.on = false; duoTell(d, lifeOther(role), { on: false }, out); }
    if (typeof body.read === "number") torchRead(d, t, body.read, out);
    if (body.face && t.on && d.clock - t.faceAt > TORCH_FACE_REST) {
      t.faceAt = d.clock;
      t.dazzle[role]++;
      duoTell(d, null, { face: lifeOther(role) }, out);
    }
  },

  step: function (s, c, d, dt, out) {
    var t = d.torch!;
    if (t.phase === "sit") {
      if (d.clock - t.since < TORCH_SIT) return null;
      if (t.turn === 1) return torchHow(t);
      torchFresh(s, d, 1);
      duoTellFull(s, c, d, out);
      return null;
    }
    var holder = torchHolder(d), walker = lifeOther(holder);
    if (d.auto[holder]) torchAutoAim(s, d, t, holder, walker, out);
    if (d.auto[walker]) torchAutoGo(s, d, t, walker, out);
    if (t.to < 0 || d.clock < t.arrive) return null;
    t.at = t.to;
    t.to = -1;
    if (t.said.indexOf(t.at) < 0) t.said = t.said.concat([t.at]);
    if (t.at !== t.want[walker]) { duoTell(d, null, { at: t.at, no: torchNo(t, t.at) }, out); return null; }
    t.phase = "sit";
    t.since = d.clock;
    duoTellFull(s, c, d, out);
    return null;
  },

  full: function (s, c, d, role) {
    var t = d.torch!, holder = torchHolder(d), mine = holder === role;
    var nos: { [i: string]: string } = {};
    for (var i = 0; i < TORCH_COLS * TORCH_ROWS; i++) if (mine || t.said.indexOf(i) >= 0) nos[i] = torchNo(t, i);
    return {
      turn: t.turn, phase: t.phase, holder: holder, beam: [Math.round(t.beam[0] * 100), Math.round(t.beam[1] * 100)], on: t.on,
      at: t.at, to: t.to, left: Math.max(0, Math.round((t.arrive - d.clock) * 10) / 10), bump: t.bump, nos: nos, said: t.said,
      // 准考证只有找座位的那个看得见；坐下了就都知道了
      card: !mine || t.phase === "sit" ? torchNo(t, t.want[lifeOther(holder)]) : "", cat: d.again ? (t.guide ? t.cat : -1) : t.met ? t.cat : -1,
    };
  },

  owes: function (d, role) {
    var t = d.torch!;
    if (t.phase !== "find" || t.to >= 0) return 0;
    return d.clock - Math.max(d.moved[role], t.since);
  },

  dice: function (s, c, d) {
    var t = d.torch!, x = lifeRand(s);
    if (d.again && x < 0.6) { t.met = true; t.guided = 2; return torchHow(t); }
    if (x < 0.25 && t.cat < 0) t.cat = 0;
    if (x < 0.25) t.met = true;
    else if (x < 0.5) t.dazzle[d.lead] = 4;
    else if (x < 0.75) t.bumps[d.lead] = 2 + Math.floor(lifeRand(s) * 3);
    return torchHow(t);
  },

  keep: function (s, c, d) {
    var t = d.torch!, bumps = t.bumps.qing + t.bumps.mei;
    var glare: Role = t.dazzle.mei > t.dazzle.qing ? "mei" : "qing";
    return {
      keep: { bumps: bumps, dazzle: { qing: t.dazzle.qing, mei: t.dazzle.mei }, cat: t.met, guided: t.guided || 0, no: { qing: torchNo(t, t.want.qing), mei: torchNo(t, t.want.mei) } },
      words: { n: TORCH_COUNT[Math.min(bumps, TORCH_COUNT.length - 1)], c: s.persons![glare].name, o: s.persons![lifeOther(glare)].name },
    };
  },
};

var TORCH_COUNT = ["零", "一", "两", "三", "四", "五", "六", "好几"];

/** 怎么成的：老往人脸上照 / 猫领着找着的 / 照着猫了 / 撞翻好几把椅子 / 一个念一个走 */
function torchHow(t: TorchState): string {
  if (t.dazzle.qing + t.dazzle.mei >= 4) return "dazzle";
  if (t.guided) return "guide";
  if (t.met) return "cat";
  return t.bumps.qing + t.bumps.mei >= 2 ? "bump" : "read";
}

function torchAim(d: DuoState, t: TorchState, role: Role, x: number, y: number, on: boolean, out: DuoMsg[]) {
  t.beam = [lifeClamp(x, -0.8, TORCH_COLS - 0.2), lifeClamp(y, -1.2, TORCH_ROWS)];
  t.on = on;
  duoTell(d, d.auto[role] ? null : lifeOther(role), { beam: [Math.round(t.beam[0] * 100), Math.round(t.beam[1] * 100)], on: on }, out);
  if (t.cat < 0 || (d.again ? t.guide : t.met) || !on || torchFar(t, t.cat) > 0.45) return;
  if (d.again) { // 认得他们：不跑，领着去
    var from = t.cat;
    t.met = t.guide = true;
    t.guided = (t.guided || 0) + 1;
    t.cat = t.want[lifeOther(torchHolder(d))];
    duoTell(d, null, { cat: from, to: t.cat }, out);
    return;
  }
  t.met = true;
  duoTell(d, null, { cat: t.cat }, out);
}

function torchRead(d: DuoState, t: TorchState, i: number, out: DuoMsg[]) {
  if (!(i >= 0 && i < TORCH_COLS * TORCH_ROWS) || i % 1 !== 0 || !t.on || torchFar(t, i) > TORCH_LIT || d.clock - t.readAt < TORCH_READ_REST) return;
  t.readAt = d.clock;
  t.reads++;
  if (t.said.indexOf(i) < 0) t.said = t.said.concat([i]);
  duoTell(d, null, { read: i, no: torchNo(t, i) }, out);
}

function torchGo(d: DuoState, t: TorchState, role: Role, i: number, out: DuoMsg[]) {
  if (!(i >= 0 && i < TORCH_COLS * TORCH_ROWS) || i % 1 !== 0 || t.to >= 0 || i === t.at) return;
  var from = t.at < 0 ? [0, -1] : [t.at % TORCH_COLS, Math.floor(t.at / TORCH_COLS)];
  var far = Math.abs(i % TORCH_COLS - from[0]) * TORCH_WIDE + Math.abs(Math.floor(i / TORCH_COLS) - from[1]) * TORCH_DEEP + 0.8;
  t.bump = !t.on || torchFar(t, i) > TORCH_LIT;
  if (t.bump) t.bumps[role]++;
  t.to = i;
  t.arrive = d.clock + far / TORCH_WALK + (t.bump ? TORCH_TRIP : 0);
  duoTell(d, null, { go: i, secs: Math.round((t.arrive - d.clock) * 10) / 10, bump: t.bump }, out);
}

/** 替着打手电：先照两张念了，再照着对的那张等 */
function torchAutoAim(s: LifeState, d: DuoState, t: TorchState, role: Role, walker: Role, out: DuoMsg[]) {
  if (d.clock < t.auto.aim || t.to >= 0) return;
  t.auto.aim = d.clock + TORCH_AUTO_AIM;
  var want = t.want[walker];
  if (t.on && t.said.length < 2) { // 光已经在一张上了：念
    for (var i = 0; i < TORCH_COLS * TORCH_ROWS; i++) if (torchFar(t, i) < 0.3 && t.said.indexOf(i) < 0) { torchRead(d, t, i, out); return; }
  }
  var to = want;
  if (t.said.length < 2 && !t.guide) { do { to = Math.floor(lifeRand(s) * TORCH_COLS * TORCH_ROWS); } while (to === want || t.said.indexOf(to) >= 0); }
  torchAim(d, t, role, to % TORCH_COLS, Math.floor(to / TORCH_COLS), true, out);
}

/** 替着找座位：听够两个号就算出来了，等光照着了再走 */
function torchAutoGo(s: LifeState, d: DuoState, t: TorchState, role: Role, out: DuoMsg[]) {
  if (t.to >= 0) { t.auto.go = Math.max(t.auto.go, t.arrive + TORCH_AUTO_LOST); return; }
  var want = t.want[role];
  var known = t.guide || t.said.length >= 2 || t.said.indexOf(want) >= 0;
  if (known && d.clock - t.readAt > TORCH_AUTO_THINK && t.on && torchFar(t, want) < TORCH_LIT) { torchGo(d, t, role, want, out); return; }
  if (d.clock < t.auto.go) return;
  t.auto.go = d.clock + TORCH_AUTO_LOST;
  var to = known ? want : Math.floor(lifeRand(s) * TORCH_COLS * TORCH_ROWS);
  if (to !== t.at) torchGo(d, t, role, to, out);
}
