// 音乐这条路（content/pursuits/music.yaml、content/events/music.yaml、server/src/pursuit_music.ts、pursuit_work.ts，docs/MUSIC.md）。钉住：
// 每一级都开得出东西 / 一直弹，每隔不多会儿就有个动静 / 写得出自己的歌、往后弹着弹着提起来 / 一人写词一人谱曲，记两个人的名字 /
// 事情叫得出那首歌的名字：没写过歌的碰不上、卡上带名字、长卷里换掉了、TA 写的和自己写的分得清 / 拿琴吃饭的路。
import assert from "node:assert/strict";
import { G, C, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"], P = C.pursuits, music = [...P.list].filter((k) => k.line === "music");
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
function lifeAt(age, sd = 11) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}
/** 一直做到 n 轮。each(这一轮给人看的, 第几轮) */
function rounds(s, role, id, way, n, each, mate = null) {
  s.free ||= { rng: 7 };
  const def = P.list.find((k) => k.id === id);
  let last;
  for (let i = 0; i < n; i++) {
    const w = def.ways.find((x) => x.id === (typeof way === "function" ? way(G("pursuitLv")(s.persons[role], id)) : way));
    s.persons[role].needs = { hunger: 80, energy: 80, mood: 70, clean: 80 };
    const { t } = G("pursuitRound")(s, C, role, def, w, { spark: 1, mate, nth: i, at: "yard|1|autumn|1000|0", last });
    last = t.say;
    each?.(t, i);
  }
}
const best = (id) => (lv) => P.list.find((k) => k.id === id).ways.filter((w) => w.lv <= lv && w.who !== "duo" && !w.makes.every((m) => m.with)).at(-1).id;
const song = (id, title, by, age, o = {}) => ({ id, p: "guitar", m: "x" + id, by, with: false, age, turn: 1, title, q: 60, tag: "song", at: "", ...o });

// ---------- 0. 内容 ----------
{
  assert.deepEqual([...music.map((k) => k.id)], ["guitar", "piano", "sing", "huqin"]);
  for (const k of music) for (let lv = 0; lv <= 10; lv++) assert.ok(k.ways.some((w) => w.lv === lv), `${k.name} ${lv} 级开得出一种做法`);
  const songs = music.flatMap((k) => k.ways.flatMap((w) => w.makes)).filter((m) => m.tag === "song");
  assert.ok(songs.length >= 40, `写得出 ${songs.length} 首歌`);
  assert.equal(new Set(songs.map((m) => m.title)).size, songs.length, "歌名不重");
  for (const m of songs) for (let n = 0; n < (m.vary ? 30 : 1); n++) { const t = G("varyFill")({ seed: 5 }, C, "qing", m, n, m.title); assert.ok([...t].length <= 8, `${t}：歌名要放得进一句话里`); }
  for (const k of music) for (const w of k.ways) assert.ok(w.says.raw.length >= 6 && w.says.good.length >= 6, `${w.id}：话够换着说`);
}

// ---------- 1. 一直弹：隔不多会儿就有个动静，写得出歌，歌会再响起来 ----------
for (const k of music) {
  const s = lifeAt(22, 5), stir = [], says = [];
  let ten = 0;
  rounds(s, "qing", k.id, best(k.id), 320, (t, i) => {
    if (t.lv || t.made || t.step) stir.push(i);
    if (t.say) says.push(t.say);
    if (t.lv === 10) ten = i;
  });
  const gap = Math.max(...stir.map((x, i) => x - (stir[i - 1] ?? 0)));
  assert.ok(ten >= 150 && ten <= 300, `${k.name} 一直弹 ${ten} 轮到 10 级`);
  assert.ok(gap <= 14, `${k.name} 最长 ${gap} 轮没动静（一轮二十秒）`);
  assert.ok(says.every((x) => !x.includes("#") && [...x].length <= 18), "话不带窟窿、不太长");
  const e = s.persons.qing.pursuits[k.id];
  assert.ok(e.lv === 10 && s.persons.qing.flags.includes("pl_music_2") && s.persons.qing.flags.includes("pl_music_8"));
}
{
  const s = lifeAt(22, 9), says = [];
  s.persons.qing.pursuits = { guitar: { xp: 800, n: 60, lv: 6, from: 12 } };
  rounds(s, "qing", "guitar", "mu_gt_write", 30);
  const mine = s.works.filter((w) => w.tag === "song");
  assert.ok(mine.length >= 2 && s.persons.qing.flags.includes("mu_song"), "写得出自己的歌");
  rounds(s, "qing", "guitar", "mu_gt_busk", 60, (t) => t.say && says.push(t.say));
  const back = says.filter((x) => mine.some((w) => x.includes(`《${w.title}》`)));
  assert.ok(back.length >= 5 && back.length <= 25, `楼下弹六十轮，提起自己的歌 ${back.length} 回`);
}

// ---------- 2. 一人写词，一人谱曲 ----------
{
  const s = lifeAt(24, 3);
  s.persons.qing.pursuits = { guitar: { xp: 800, n: 60, lv: 6, from: 12 } };
  rounds(s, "qing", "guitar", "mu_gt_set", 12);
  assert.ok(!(s.works || []).some((w) => w.tag === "song"), "TA 没在写词，谱不成");
  rounds(s, "qing", "guitar", "mu_gt_set", 12, null, { id: "sing", way: "mu_sg_words" });
  const two = s.works.find((w) => w.tag === "song");
  assert.ok(two && two.with, "一人一半的那首，算两个人的");
  assert.ok(s.persons.qing.flags.includes("mu_song_two"));
}

// ---------- 3. 事情叫得出那首歌的名字 ----------
{
  const by = (id) => C.events.find((e) => e.id === id), rope = by("mu_y_rope"), tape = by("mu_y_tape"), s = lifeAt(24);
  const t = G("lifeTimeAt")(s.turn), bond = { close: 40, sync: 40, distance: 0 };
  const can = (ev, works, role = "qing") => G("lifeEligible")(ev, t, ["mu_song"], {}, { bond, alone: false, ta: [], works, role });
  assert.equal(can(rope, undefined), false, "没写过歌的碰不上");
  assert.equal(can(rope, [song(1, "站台", "qing", 20)]), true);
  assert.equal(can(rope, [song(1, "站台", "mei", 20)]), false, "TA 写的不算自己的");
  assert.equal(can(tape, [song(1, "站台", "mei", 20)]), true, "TA 写的，有 TA 那件事");
  assert.equal(can(by("mu_y_rope"), [song(1, "一张水彩", "qing", 20, { tag: "watercolor" })]), false, "画不算歌");
  s.works = [song(1, "站台", "qing", 20), song(2, "老样子", "mei", 21)];
  const pe = (id, roles = ["qing"]) => ({ eventId: id, kind: by(id).kind, roles, choices: { qing: by(id).options[0].id, mei: by(id).options[0].id }, shadow: [] });
  assert.equal(G("eventView")(s, pe("mu_y_rope")).work, "站台", "摆卡的时候带名字");
  assert.equal(G("eventView")(s, pe("mu_y_tape")).work, "老样子");
  assert.equal(G("eventView")(s, pe("mu_t_lunchbox")).work, undefined, "不认作品的事不带");
  const log = G("lifeResolveEvent")(s, C, pe("mu_y_rope"));
  assert.equal(log.work.qing, "站台", "长卷里记着是哪一首");
  assert.ok(!log.text.includes("{work}"));
  s.works = [];
  assert.equal(G("eventView")(s, pe("mu_y_rope")).work, "从前那个", "那一件给挤掉了，话还说得通");
  for (const e of C.events) if (JSON.stringify([e.text, e.options, e.resonance, e.dissonance]).includes("{work}")) assert.ok(e.requires.work || e.requires.who, e.id);
  // 一辈子回来的不总是同一首
  s.works = ["甲", "乙", "丙", "丁"].map((x, i) => song(i + 1, x, "qing", 18));
  const names = new Set(["mu_y_paper", "mu_y_rope", "mu_m_young", "mu_m_stall", "mu_m_party"].map((id) => { s.turn = turnAtAge(40); return G("eventView")(s, pe(id)).work; }));
  assert.ok(names.size >= 2, `五件事说到 ${names.size} 首歌`);
}

// ---------- 4. 拿琴吃饭 ----------
{
  const p = lifeAt(24).persons.qing;
  p.flags = p.flags.filter((f) => !f.startsWith("job_")).concat(["job_odd", "mu_pro"]);
  assert.equal(G("lifeTrack")(C, p, 24).id, "job_gigs");
  p.flags.push("rank1");
  assert.equal(G("lifeTrack")(C, p, 30).id, "job_gigs_r1");
}
console.log("✓ 音乐这条路");
