// 读书和画画两条路（content/pursuits/read.yaml、paint.yaml，docs/READ_PAINT.md）。钉住：
// 往后碰上的事（events/read.yaml、paint.yaml）都一定来，没练过的一件也碰不上 / 真练着过一辈子，回来找他的有几件、说得出是哪一本哪一张 / 落下的书和画慢慢补上 /
// 一个写一个画，真能合着做出那本书，两个人手里各记一半 / 十二种一生和那个两人的结局走得到，只练了几天的走不到。
// 抽样的 story.test 不停下来练爱好，读 pu_ / pm_ 的事和结局它都放过去，走不走得到全靠这里。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const P = C.pursuits, hobby = (id) => P.list.find((k) => k.id === id);
const mine = C.events.filter((e) => /^(rb|pb)_/.test(e.id));
const TURNS = 400;
const ages = Array.from({ length: TURNS }, (_, t) => G("lifeTimeAt")(t)).filter((t) => t && t.age !== undefined);

function lifeAt(turn, sd, flags = {}) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags.push(...(flags[r] ?? []));
  s.turn = turn;
  return s;
}
const top = () => ({ hunger: 80, energy: 80, mood: 70, clean: 80 });
/** 别的长线（爱人、想要的那样东西）今天来了，照样过掉：不结的话天天都是它 */
function pass(s, role, id) {
  const e = C.events.find((x) => x.id === id);
  if (e) s.log.push(G("lifeResolveEvent")(s, C, { eventId: id, kind: "solo", roles: [role], choices: { [role]: e.options[0].id }, shadow: [] }));
}
/** 做一轮 */
function one(s, role, id, way, nth) {
  const def = hobby(id);
  s.persons[role].needs = top();
  return G("pursuitRound")(s, C, role, def, def.ways.find((w) => w.id === way), { spark: 1, mate: null, nth, at: "yard|1|autumn|1000|0" }).t;
}
/** 一坐 n 轮：总做做得了的里头最难的 */
function sit(s, role, id, n) {
  for (let i = 0; i < n; i++) {
    const w = hobby(id).ways.filter((x) => x.who !== "duo" && !G("pursuitCant")(s, C, role, hobby(id), x)).sort((a, b) => b.lv - a.lv)[0];
    one(s, role, id, w.id, i);
  }
}
/** 这一天命运给他们俩排的事 */
function fateOn(s) { G("worldStartDay")(s, C); return s.world.fate; }

// ---------- 1. 各自的事都是「一定来」的，没练过的碰不上 ----------
{
  assert.ok(mine.length >= 60, "两条路往后碰上的事");
  for (const e of mine) {
    const need = [...(e.requires.flags ?? []), ...(e.requires.either?.flags ?? [])], w = e.requires.work;
    assert.ok(need.some((f) => /^(pu|pm)_(read|paint)_/.test(f)) || ["read", "paint"].includes(w?.p), `${e.id}：认的是读过、画过的东西`);
    assert.ok(e.kind === "mirror" || e.arc, `${e.id}：写成 arc，够条件那天一定来（放在随机池里，一世才碰上两三件）`);
  }
  for (const e of mine.filter((x) => x.kind === "mirror")) {
    const days = ages.map((t, i) => [t, i]).filter(([t]) => t.stage === e.stage && t.age >= (e.requires.minAge ?? 0) && t.age <= (e.requires.maxAge ?? 999)).map(([, i]) => i);
    let got = false;
    for (let sd = 1; sd <= 900 && !got; sd++) got = fateOn(lifeAt(days[sd % days.length], sd, { qing: e.requires.either.flags })).mirror === e.id;
    assert.ok(got, `${e.id}：抽得到`);
  }
  const plain = new Set();
  for (let sd = 1; sd <= 300; sd++) { const f = fateOn(lifeAt(ages.length * sd / 301 | 0, sd)); for (const id of [f.qing, f.mei, f.mirror, ...Object.values(f.arc ?? {})]) if (id) plain.add(id); }
  assert.ok(![...plain].some((id) => /^(rb|pb)_/.test(id)), "没练过的，一件也碰不上");
  console.log(`✓ 往后碰上的 ${mine.length} 件事：各自的都一定来，没练过的碰不上`);
}

// ---------- 2. 真练着过一辈子，回来找他的有几件 ----------
{
  // 八岁起隔一天停下来练八分钟（二十四轮），开了新做法就换：和打分的那把尺子一个过法（任务板「想一直玩下去」）
  const per = { read: [], paint: [] }, same = [];
  for (let sd = 1; sd <= 10; sd++) {
    const s = lifeAt(0, sd * 97, { qing: ["p_known"], mei: ["p_known"] }), n = { read: 0, paint: 0 };
    for (let t = 0; t < ages.length && ages[t].age <= 85; t++) {
      s.turn = t;
      s.free = { rng: sd * 1000 + t };
      if (t % 2 === 0 && ages[t].age >= 8) for (const [r, id] of [["qing", "read"], ["mei", "paint"]]) sit(s, r, id, 24);
      delete s.free;
      const f = fateOn(s);
      for (const [r, id] of [["qing", "read"], ["mei", "paint"]]) {
        const ev = f.arc?.[r];
        if (!ev || !/^(rb|pb)_/.test(ev)) { pass(s, r, ev); continue; }
        n[id]++;
        const e = mine.find((x) => x.id === ev), pick = e.options[sd % e.options.length].id;
        const pe = { eventId: ev, kind: "solo", roles: [r], choices: { [r]: pick }, shadow: [] };
        const piece = G("workPiece")(s, C, pe), log = G("lifeResolveEvent")(s, C, pe);
        if (e.requires.work) {
          assert.ok(piece && log.work[r] === piece.title && !log.text.includes("{work}"), `${ev}：叫得出是哪一件，那件跟着送过去`);
          if (e.requires.work.seen) { same.push(ev); assert.ok(s.works.find((w) => w.id === piece.id).on.includes(e.requires.work.seen), `${ev}：还是当年那一件`); }
        }
        s.log.push(log);
      }
    }
    per.read.push(n.read); per.paint.push(n.paint);
  }
  const mid = (a) => [...a].sort((x, y) => x - y)[a.length >> 1];
  console.log(`  一世回来找他的：看书的 ${per.read.join("、")} 件，画画的 ${per.paint.join("、")} 件`);
  for (const id of ["read", "paint"]) assert.ok(mid(per[id]) >= 11 && Math.min(...per[id]) >= 8 && Math.max(...per[id]) <= 22, `${id}：一世十一件往上，又不天天都是它`);
  assert.ok(same.length >= 10, "几十年后掉出来的那张纸");
}

// ---------- 2b. 枕边书、兜里的本子：换到后头的做法，前头落下的慢慢补上 ----------
{
  const s = lifeAt(ages.findIndex((t) => t.age >= 30), 5);
  s.free = { rng: 3 };
  s.persons.qing.pursuits = { read: { xp: P.xp[9], n: 1, lv: 10, from: 8 } };
  const says = [], books = [];
  for (let i = 0; i < 320; i++) { const t = one(s, "qing", "read", "rd_write", i); if (t.say) says.push(t.say); if (t.made) books.push(t.made.title); }
  assert.ok(books.includes("灯塔上的猫") && books.includes("看天") && books.includes("三楼到四楼"), "手上的书照写，枕边的也看完了");
  assert.ok(["pm_read_lamp", "pm_read_home", "pm_read_sky"].every((f) => s.persons.qing.flags.includes(f)), "算看过，往后用得上");
  assert.ok(says.includes("枕边搁着《看天》") && says.every((x) => !x.includes("#") && [...x].length <= 18));
  assert.equal(new Set(s.works.filter((w) => w.m === "lamp").map((w) => w.id)).size, 1, "一本只看完一回");
  const drawn = s.works.filter((w) => w.m === "another").map((w) => w.title);
  assert.ok(new Set(drawn).size >= 2 && drawn.includes("借伞的人"), "又写一本，各有各的书名");
  assert.deepEqual(["《粮店旧事》", "写给《河边》", "看天"].map(G("workBare")), ["粮店旧事", "写给〈河边〉", "看天"], "正文里已经有书名号，不套两层");
  // 说起过的那件不挤出单子
  s.works = Array.from({ length: P.works }, (_, i) => ({ id: i + 1, p: "read", m: "x" + i, by: "qing", with: false, age: 20, turn: 1, title: "一件", q: i ? 60 : 1, at: "", ...(i ? {} : { on: ["rb_c_note"] }) }));
  G("pursuitKeep")(s, C, { id: 999, p: "read", m: "y", by: "qing", with: false, age: 30, turn: 2, title: "新的", q: 50, at: "" });
  assert.ok(s.works.length === P.works && s.works[0].on && s.works.at(-1).id === 999);
  console.log("✓ 枕边书、兜里的本子：落下的慢慢补上，说起过的不丢");
}

// ---------- 2c. 上辈子的作品（events/pastworks.yaml）：各样各人留一件，下一世没练过也碰得上，老了那件还是小时候那件 ----------
{
  const s = lifeAt(ages.length - 1, 21), put = (id, by, p, m, tag, title, q, on) => ({ id, p, m, by, with: false, age: 40, turn: 90, title, q, tag, at: "yard|1|autumn|1000|0", ...(on ? { on } : {}) });
  s.life = 1;
  s.works = [
    ...Array.from({ length: 12 }, (_, i) => put(i + 1, "qing", "guitar", "g" + i, "song", "歌" + i, 99)),
    put(20, "qing", "read", "across", "mybook", "《河对岸》", 60), put(21, "qing", "read", "sky", "book", "看天", 55),
    put(22, "mei", "paint", "dusk", "water", "天擦黑", 50), put(23, "mei", "paint", "wall", "oil", "一面墙", 80), put(24, "mei", "paint", "back", "crayon", "咱们楼", 40, ["a", "b", "c", "d", "e"]),
  ];
  G("pursuitCarry")(s);
  const left = s.legacy.works;
  assert.ok(left.length === 8 && ["《河对岸》", "看天", "咱们楼"].every((t) => left.some((w) => w.title === t)), "书、画、歌各有份，不让一样占满；回来找过人的那张先留");
  assert.ok(left.every((w) => w.life === 1 && w.id && w.m && w.at), "认得出是存着的哪一张画");
  const past = C.events.filter((e) => e.requires.work?.past);
  assert.ok(past.length >= 10);
  const got = { qing: [], mei: [] };
  delete s.works;
  s.life = 2;
  s.legacy.lives = 1;
  for (const r of ["qing", "mei"]) s.persons[r].flags.push("p_known", "leg_any");
  for (let t = 0; t < ages.length && ages[t].age <= 80; t++) {
    s.turn = t;
    const f = fateOn(s);
    for (const r of ["qing", "mei"]) {
      const e = past.find((x) => x.id === f.arc?.[r]);
      if (!e) { pass(s, r, f.arc?.[r]); continue; }
      const pe = { eventId: e.id, kind: "solo", roles: [r], choices: { [r]: e.options[0].id }, shadow: [] }, piece = G("workPiece")(s, C, pe);
      assert.ok(piece.life === 1 && left.some((w) => w.id === piece.id), `${e.id}：说的是上辈子真做过的那件`);
      const log = G("lifeResolveEvent")(s, C, pe);
      assert.ok(!log.text.includes("{work}") && !piece.title.includes("《"));
      s.log.push(log);
      got[r].push([e.id, piece.title]);
    }
  }
  const of = (r, id) => got[r].find((x) => x[0] === id)?.[1];
  assert.ok(of("qing", "wl_r_stall") === "河对岸" && of("qing", "wl_r_sign") === "河对岸", "老了又翻开的，还是书摊上那本");
  assert.ok(of("mei", "wl_p_left") === "咱们楼" && of("mei", "wl_p_hang") === "咱们楼" && of("mei", "wl_r_next") === "河对岸", "画也是；TA 写的那本，TA 接得上");
  assert.ok(got.qing.length >= 5 && got.mei.length >= 5 && got.qing.length + got.mei.length <= 24);
  assert.deepEqual(J(JSON.parse(JSON.stringify(s.legacy))), J(s.legacy));
  // 头一世、老存档（没记是哪一张）都不出错
  assert.ok(!past.some((e) => fateOn(lifeAt(20, 3)).arc?.qing === e.id));
  console.log(`✓ 上辈子的作品：一世留 ${left.length} 件，下一世两个人碰上 ${got.qing.length}、${got.mei.length} 件`);
}

// ---------- 3. 一个写，一个画 ----------
{
  const turn = ages.findIndex((t) => t.age >= 20), s = lifeAt(turn, 7);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  const sixth = () => ({ xp: P.xp[5], n: 60, lv: 6, from: 8, done: {} });
  s.persons.qing.pursuits = { read: sixth() };
  s.persons.mei.pursuits = { paint: sixth() };
  assert.equal(G("freeDo")(s, C, "qing", "read", "rd_pair"), null);
  assert.equal(G("freeDo")(s, C, "mei", "paint", "pt_pair"), null);
  for (let m = 0; m < 3 * 930 && s.free; m += 0.5) G("freeTick")(s, C, 0.5, 0.2, 3);
  assert.ok(s.persons.qing.flags.includes("pm_read_tiger"), "写的那个，做成了《三楼半的老虎》");
  assert.ok(s.persons.mei.flags.includes("pm_paint_tigers"), "画的那个，十二张原画画完了");
  assert.equal(G("lifePairEndingOk")({ persons: J(s.persons), bond: { close: 60, sync: 40, distance: 0 }, memories: [] }, C.endings.pair.find((e) => e.id === "e_two_names_book"), { rate: 40, together: 0 }), true);
  console.log("✓ 一个写一个画，三天里把那本书做成了");
}

// ---------- 4. 走到头是什么样 ----------
{
  const end = (flags) => C.endings.lives.find((e) => G("lifeLifeEndingOk")({ flags, stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 }, e)).id;
  assert.equal(end(["pm_read_floors", "pm_paint_show"]), "l_rp_both");
  assert.equal(end(["pm_read_floors"]), "l_rp_author");
  assert.equal(end(["pm_read_floors", "pm_read_corner"]), "l_rp_corner");
  assert.equal(end(["pm_paint_show"]), "l_rp_show");
  assert.equal(end(["pm_paint_show", "pm_paint_pupil"]), "l_rp_pupil");
  for (const [flags, id] of [[["rx_rb_answer", "pu_read_6", "pm_read_corner"], "l_rp_note"], [["rx_rb_gave", "pu_read_6", "pm_read_corner"], "l_rp_gave"], [["rx_pb_paid", "pu_paint_6", "pm_paint_pupil"], "l_rp_swap"],
    [["rx_pb_both", "pu_paint_6", "pm_paint_show"], "l_rp_price"], [["rx_pb_redo", "pu_paint_6"], "l_rp_redo"], [["pu_read_7"], "l_rp_reader"], [["pu_paint_7"], "l_rp_sketch"]]) assert.equal(end(flags), id);
  assert.ok(!end(["pu_read_1", "pu_paint_1", "pm_read_lamp", "pm_paint_first"]).startsWith("l_rp_"), "只翻过一本、画过一张的，不算");
  const pair = (close, flags) => C.endings.pair.find((e) => G("lifePairEndingOk")({ persons: { qing: { flags: flags[0] }, mei: { flags: flags[1] } }, bond: { close, sync: 40, distance: 0 }, memories: [] }, e, { rate: 40, together: 0 })).id;
  assert.equal(pair(60, [["pm_read_tiger"], ["pm_paint_tigers"]]), "e_two_names_book");
  assert.notEqual(pair(60, [["pm_read_tiger"], []]), "e_two_names_book", "一个人做不成");
  assert.notEqual(pair(20, [["pm_read_tiger"], ["pm_paint_tigers"]]), "e_two_names_book", "后来不来往了的，也不是它");
  console.log("✓ 十二种一生、一个两人的结局都走得到");
}
