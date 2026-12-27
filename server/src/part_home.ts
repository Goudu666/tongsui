// 自由日子里的家：两个人一点点攒起来的东西（docs/PURSUITS.md 第 7 节、docs/HOME.md 第七节）。规则都在 nest.ts，这儿只接口子。

var PART_HOME: LifePart = {
  key: "home",
  keep: ["nest", "keepsake"],
  round: function (x) { return nestRound(x.s, x.c, x.role, x.t, x.self); },
  dawn: function (s, c) {
    var logs = nestDay(s, c, true);
    ROLES.forEach(function (r) { if (s.free && s.free.who[r] && s.free.who[r]!.self) logs = logs.concat(nestPal(s, c, r)); });
    return logs;
  },
  asks: function (s, c, role) {
    var o = nestOwn(s, role), d = nestFind(c, o.old);
    if (!d) return nestAsks(s, c, role);
    var pass = nestPassOk(s, c, role), you = s.persons![lifeOther(role)].name, options: FreeAskDef["options"] = [{ label: "卖了", text: "收旧货的来了，掂了掂，给了几个钱。" }];
    if (pass) options.unshift({ label: "给" + you + "搬去", text: "擦干净了搬过去。" + you + "说正缺这个。" });
    return [{ id: "nest_old", now: true, text: "换下来的" + d.name + "堆在门边，绊了你一下。怎么着？", options: options }];
  },
  picked: function (s, c, role, id, i) {
    if (id !== "nest_old") { nestPicked(s, c, role, id, i); return; }
    nestHear(s, c, role, { old: i === 0 && nestPassOk(s, c, role) ? "pass" : "sell" }, []);
  },
  sight: function (s) { return { qing: nestMoved(s, "qing"), mei: nestMoved(s, "mei") }; }, // 自己攒钱搬过去住在哪张图：地图上的门牌照它改
  hear: function (s, c, role, body) { return nestHear(s, c, role, body, []); },
  view: function (s, c) { return nestView(s, c); },
  boost: function (s, c, role, def) { var b = nestBoost(s, c, role, def); return b.x > 1 ? b : null; },
  rest: function (s, c, role, how) { return nestRest(s, c, role, how); },
  aims: function (s, c, role) { return nestAims(s, c, role); },
  repair: function (s, c, notes) { nestRepair(s, c, notes); }
};
