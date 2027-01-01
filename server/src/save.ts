// 存档的两种「过期」，都在房间拉起时（matchInit）处理一次：
//
// 1. 结构过期：LifeState 的字段变了。lifeUpgrade 按版本号一级一级升上来。
//    改 LifeState 时：LIFE_VERSION + 1，在 lifeUpgrade 里加一段「从上一版升到这一版」。
// 2. 内容过期：存档是在旧剧情下存的，里面记着的事件、行动、点位在新内容里可能已经改名或删掉了。
//    lifeRepair 把这些悬空的引用摘掉（今天的命运作废、卡着的事件取消、做到一半的行动停下），人生接着过。
//    不处理的话，规则代码一查这个 id 就抛错，房间每次拉起都崩，这条人生线就再也打不开了。
//
// 纯函数，不依赖 Nakama。

var LIFE_VERSION = 12;

/** 结构升级。返回做了什么（写服务器日志用）；存档比服务器还新时抛错（服务器被回滚了，不能硬读） */
function lifeUpgrade(s: any): string[] {
  var notes: string[] = [];
  var v = Number(s.version) || 0;
  if (v > LIFE_VERSION) throw new Error("存档版本 " + v + " 比服务器支持的 " + LIFE_VERSION + " 新，请更新服务器");
  if (v < 2) throw new Error("存档版本 " + v + " 太旧，无法升级");
  if (v === 2) {
    // v3：记下存档是在哪一版内容下存的
    s.contentVersion = s.contentVersion || "";
    v = 3;
    notes.push("v2→v3");
  }
  if (v === 3) {
    // v4：成长规则（growth.ts）要的字段。出生时的属性没记过，就拿现在的当底子：
    // 老存档里的人往后长得和新规则下的新生儿一样慢，不会凭空多出或少掉属性
    for (var i = 0; i < ROLES.length; i++) {
      var p = s.persons ? s.persons[ROLES[i]] : null;
      if (!p) continue;
      if (!p.born) p.born = { body: p.stats.body, mind: p.stats.mind, charm: p.stats.charm, luck: p.stats.luck };
      if (p.moodSum === undefined) { p.moodSum = 0; p.moodDays = 0; }
      if (!p.active) p.active = { body: false, mind: false };
      // 「普通的孩子」以前没有标记（标记是出生时拷进 flags 的），补上才长得匀、才遇得到它的专属事件
      if (p.talentId === "none" && p.flags && p.flags.indexOf("tal_plain") < 0) p.flags.push("tal_plain");
    }
    if (s.world && s.world.warm === undefined) s.world.warm = false;
    v = 4;
    notes.push("v3→v4");
  }
  if (v === 4) {
    // v5：日程按人生路线走。schoolDay 换成 rest（今天歇着），多了 dutyDone 和关口
    if (s.world) {
      s.world.rest = !s.world.schoolDay;
      delete s.world.schoolDay;
      s.world.dutyDone = {};
      if (s.world.fate) s.world.fate.milestone = null;
    }
    v = 5;
    notes.push("v4→v5");
  }
  if (v === 5) {
    // v6：传承（legacy.ts）。老存档当作头一世：没有攒下的东西，抽卡和人身上补上空的老物件栏
    legacyUpgrade(s);
    v = 6;
    notes.push("v5→v6");
  }
  if (v === 6) {
    // v7：传承里多了痕迹、出过的事、街坊记住的事、干过的营生。旧存档从空的开始
    legacyUpgrade2(s);
    v = 7;
    notes.push("v6→v7");
  }
  if (v === 7) {
    // v8：一天切成五段（world.ts 的 SLOTS）。存在半路的那一天从当时所在的那一段接着定；
    // 正在做的事照旧做到原来的钟点（没有 scale 就是做一遍）。放风筝小游戏拿掉了，问到一半的作废
    var w = s.world;
    if (w) {
      w.slot = worldSlotAt(Number(w.minute) || DAY_START);
      w.minute = Math.max(Number(w.minute) || DAY_START, SLOTS[w.slot][0]);
      w.ready = {};
      w.playing = false;
      w.wait = 0;
      w.quick = [];
      delete w.game;
      for (var ai = 0; ai < ROLES.length; ai++) {
        var actor = w.actors ? w.actors[ROLES[ai]] : null;
        if (!actor) continue;
        delete actor.boost;
        // 正在做的事（上学上班、睡觉）是在前面哪一段就开始了的：撤不回，不然这一天的日程就没了
        if (actor.action || actor.asleep) actor.from = -1;
      }
    }
    v = 8;
    notes.push("v7→v8");
  }
  if (v === 8) {
    // v9：出生年代和年代大事（era.ts）。老存档不写 cohort，按默认年代（九十年代初生）算；
    // eras 留空，lifeRepair 里按今天的年份悄悄补上已经过去的大事
    v = 9;
    notes.push("v8→v9");
  }
  if (v === 9) {
    // v10：成家和下一代（docs/FAMILY.md）。孩子是拿到 has_kid 那一刻生的；旧存档里已经有 has_kid 的人，下一个日子 kidSync 补上一个
    if (!Array.isArray(s.kids)) s.kids = [];
    v = 10;
    notes.push("v9→v10");
  }
  if (v === 10) {
    // v11：拉钩（promise.ts，docs/PROMISE.md）。旧存档里的人没拉过钩，从空的开始；往后到了摆钩的日子照样拉得了
    if (!Array.isArray(s.promises)) s.promises = [];
    v = 11;
    notes.push("v10→v11");
  }
  if (v === 11) {
    // v12：两个人各住各的（birth.ts，docs/BIRTH.md）。旧存档里的人生在「住对门」的规则下，都算住老楼；标记在 lifeRepair 里补（要读内容）
    s.abode = { qing: BIRTH_OLD_HOME, mei: BIRTH_OLD_HOME };
    v = 12;
    notes.push("v11→v12");
  }
  s.version = v;
  return notes;
}

function lifeHasId(list: { id: string }[], id: string | null | undefined): boolean {
  if (!id) return false;
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return true;
  return false;
}

/** 内容修复。返回摘掉了什么；什么都没动返回空数组 */
function lifeRepair(s: LifeState, c: Content): string[] {
  var notes: string[] = [];

  if (s.phase === "roll") {
    // 抽到的人家或天赋没了：替他重抽一次，不扣次数
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i];
      var roll = s.rolls[r];
      var kept = lifeHasId(c.families, roll.familyId);
      if (kept && lifeHasId(c.talents, roll.talentId)) continue;
      // 人家还在就不换（投胎不能重抽）；人家没了才重定一户
      var next = lifeRollOnce(s, c, s.rolls[lifeOther(r)].familyId, s.legacy, kept ? roll.familyId : undefined, !birthNextDoor(s));
      if (!kept && !birthNextDoor(s)) s.abode![r] = birthTierHome(c, birthFamilyTier(c, next.familyId));
      notes.push("roll." + r + " " + roll.familyId + "/" + roll.talentId + " 已不存在，重抽");
      roll.familyId = next.familyId;
      roll.talentId = next.talentId;
      roll.stats = next.stats;
      roll.house = legacyHouse(c, s.legacy, next.familyId);
      roll.confirmed = false;
    }
  }

  // 房间散了，没说完的结果接着压：两个人一起放下手机吃个饭，回来还得听 TA 亲口说。对不上内容的放开，长卷上那一条本来就是全的（tell.ts）
  if (s.tell && !tellFits(s, c)) { notes.push("tell " + s.tell.event + " 对不上，放开"); delete s.tell; }

  // 住的那张图没了：搬回老楼
  if (s.abode) for (var ab = 0; ab < ROLES.length; ab++) {
    if (lifeHasId(c.map.scenes, s.abode[ROLES[ab]])) continue;
    notes.push("abode." + ROLES[ab] + " " + s.abode[ROLES[ab]] + " 已不存在，搬回老楼");
    s.abode[ROLES[ab]] = BIRTH_OLD_HOME;
  }
  birthMark(s, c); // 几等人家、住哪儿（旧存档没有）
  // 念过大学的旧存档没有 uni 这一个标记，考研那条路认它（docs/STUDY.md）
  if (s.persons) for (var un = 0; un < ROLES.length; un++) {
    var up = s.persons[ROLES[un]];
    if (up.flags.indexOf("uni") < 0 && ["uni_away", "uni_near", "uni_abroad"].some(function (f) { return up.flags.indexOf(f) >= 0; })) up.flags = up.flags.concat(["uni"]);
  }

  dayRepair(s, c, notes); // 挪到后几天的那几件（breath.ts）

  var w = s.world;
  if (s.phase === "life" && w) {
    var slots: ("mirror" | "qing" | "mei" | "milestone")[] = ["mirror", "qing", "mei", "milestone"];
    for (var f = 0; f < slots.length; f++) {
      var fid = w.fate[slots[f]];
      if (fid && !lifeHasEvent(c, fid)) {
        notes.push("fate." + slots[f] + " " + fid + " 已不存在，作废");
        w.fate[slots[f]] = null;
      }
    }
    if (w.fate.arc) for (var fa = 0; fa < ROLES.length; fa++) {
      var aid = w.fate.arc[ROLES[fa]];
      if (!aid || lifeHasEvent(c, aid)) continue;
      notes.push("fate.arc." + ROLES[fa] + " " + aid + " 已不存在，作废");
      delete w.fate.arc[ROLES[fa]];
    }
    if (w.fate.treat && !lifeHasEvent(c, w.fate.treat)) {
      notes.push("fate.treat " + w.fate.treat + " 已不存在，作废");
      delete w.fate.treat;
    }
    talkRepair(s, c, notes); // 商量着的那件、多排的那件（talk.ts）
    if (w.ferry) for (var fe = 0; fe < ROLES.length; fe++) {
      var fsc = w.ferry[ROLES[fe]];
      if (!fsc || c.map.scenes.some(function (x) { return x.id === fsc; })) continue;
      notes.push("ferry." + ROLES[fe] + " " + fsc + " 已不存在，作废");
      delete w.ferry[ROLES[fe]];
    }
    if (w.fate.force) delete w.fate.force; // 章末硬塞的主线（2027-01 拿掉了）
    if (w.event) {
      if (!lifeHasEvent(c, w.event.eventId)) {
        notes.push("event " + w.event.eventId + " 已不存在，取消");
        w.event = null;
      } else {
        // 事件还在，但已经选的选项被改掉了：让他重新选
        var ev = lifeFindEvent(c, w.event.eventId);
        for (var k = 0; k < ROLES.length; k++) {
          var picked = w.event.choices[ROLES[k]];
          if (picked && !lifeFindOption(ev, picked)) {
            notes.push("event " + ev.id + " 的选项 " + picked + " 已不存在，重选");
            delete w.event.choices[ROLES[k]];
            var gone = ROLES[k];
            w.event.shadow = w.event.shadow.filter(function (x) { return x !== gone; }); // 不原地 splice（宿主对象上会留空位）
          }
        }
      }
    }
    for (var j = 0; j < ROLES.length; j++) {
      var a = w.actors[ROLES[j]];
      if (!a) continue;
      if (a.action && !lifeHasId(c.map.actions, a.action)) {
        notes.push("actor." + ROLES[j] + " 的行动 " + a.action + " 已不存在，停下");
        worldClearAction(a);
        a.shadow = false;
      }
      if (a.spot && !lifeHasId(c.map.spots, a.spot)) a.spot = null;
      // 地图改了（变小了、某张图拿掉了、换成一张张横图以前的老坐标）：人得站在某张图的某层地面上。
      // 站不住的：手上有事就站回那个点位，没事就回自己家床边
      var sc = worldSceneAt(c, a.y);
      if (!sc || sc.floors.indexOf(a.y) < 0 || a.x < 0 || a.x > sc.width) {
        var home = a.spot ? lifeAt(lifeMapIndex(c).spots, a.spot) : null;
        var at = home ? home.at : worldBedAt(s, c, ROLES[j]).at;
        notes.push("actor." + ROLES[j] + " 站在地图外面（" + Math.round(a.x) + ", " + Math.round(a.y) + "），挪到 " + (home ? home.id : "家里"));
        a.x = at[0];
        a.y = at[1];
      }
    }
  }

  // 一起做过的事（world.ts 的 worldTrace）：行动没了，那处痕迹也就没了
  for (var tr in s.traces || {}) {
    if (lifeHasId(c.map.actions, tr)) continue;
    notes.push("traces." + tr + " 已不存在，抹掉");
    delete s.traces![tr];
  }

  eraRepair(s, c, notes); // 出生年代、发生过的年代大事（era.ts）
  duetRepair(s, c, notes); // 欠着没回的话（duet.ts）也记着事件和选项的 id
  legacyRepair(s, c, notes); // 攒下的老物件（legacy.ts）记着内容里的 id
  promiseRepair(s, c, notes); // 拉过的钩（promise.ts）记着内容里的 id
  focusRepair(s, c, notes); // 心思（focus.ts）记着内容里的 id
  habitRepair(s, c, notes); // 养成的习惯（habit.ts）也记着内容里的 id
  backRepair(s, c, notes); // 背后贴的条（back.ts）记着贴在哪儿
  pursuitRepair(s, c, notes); // 爱好和停下来的日子（pursuit.ts、free.ts）记着内容里的 id
  sportRepair(s, c, notes); // 对手的账（sport.ts）记着 content/sport.yaml 的 id
  sealedRepair(s, c, notes); // 封着的字（sealed.ts）记着是哪一种纸

  if (s.contentVersion !== c.version) {
    if (notes.length === 0 && s.contentVersion) notes.push("内容 " + s.contentVersion + " → " + c.version + "，存档不用改");
    s.contentVersion = c.version;
  }
  return notes;
}
