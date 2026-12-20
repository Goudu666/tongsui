// 楼顶影戏班。一件一件做，工序全班认，长大以后挣戏钱还是带徒弟各人自己挑。
// 只用人物已有的标记存进度。WORLD.tracks[role].unlocks 随每次完工换菜单（见 docs/PUPPET.md）。
interface Action {
  puppet?: { flag: string; share?: string[]; hint: string; text: string };
}
interface LogEntry {
  puppet?: { role: Role; act: string; memory?: string };
}

/** 已经走完 ACT 校验、扣过时长；只有做满一回才会到这里。一起演出的后到者直接把回忆记在搭伴那一条上 */
function puppetStep(s: LifeState, c: Content, role: Role, act: Action, together: LogEntry | null): { tie: { f: string; l: string; k: string }; log?: LogEntry } | null {
  var step = act.puppet!;
  var p = s.persons![role], other = s.persons![lifeOther(role)];
  var repeat = lifeHasFlag(p, step.flag);
  var encore = act.id === "puppet_return" && together;
  // 老了独自唱过，等对门赶来还能再唱。回忆只在两个人真搭上的那回给，独唱不反复记长卷
  if (repeat && !encore) return null;

  lifeAddFlags(p, [step.flag]);
  lifeAddFlags(p, step.share);
  lifeAddFlags(other, step.share);
  var entry = together || lifeEntry(s, "puppet", step.text);
  var memory = "";
  var stamp = act.label;
  if (act.id === "puppet_cut" || act.id === "puppet_voice") {
    var cut = act.id === "puppet_cut";
    var complete = lifeHasAll(p.flags, ["p_puppet_cut", "p_puppet_voice"]);
    stamp = complete ? "傍晚能开锣了" : (cut ? "还差唱腔" : "还差纸驴");
    if (lifeHasFlag(other, cut ? "puppet_voice" : "puppet_cut")) {
      memory = "小毛驴开口了";
      entry.text = "一人剪的驴，一人配的嗓。驴一张嘴，晾衣绳上两只鸽子全飞了。";
      lifeApplyBond(s, c, { close: 2, sync: 2 });
      s.world!.warm = true;
    }
  } else if (encore) {
    lifeAddFlags(p, ["p_puppet_encore"]);
    lifeAddFlags(other, ["p_puppet_encore"]);
    memory = "往后走半步";
    stamp = "又同台了";
  } else if (act.id === "puppet_show" && together) {
    memory = "两个人的头一场";
  } else if (act.id === "puppet_finish" && together) {
    memory = "迟了几十年的戏";
  }
  entry.puppet = { role: role, act: act.id };
  if (memory) {
    entry.puppet.memory = memory;
    s.memories.push({ title: memory, eventId: act.id, turn: s.turn, age: entry.age, vivid: 3 });
  }
  s.log.push(entry);
  return { tie: { f: step.flag, l: stamp, k: "影戏班" }, log: together ? undefined : entry };
}

/** 单机对门有空时会补另一道工序，或者跟你上台。签约和收徒是个人选择，不能替别人决定 */
function puppetPartner(s: LifeState, c: Content, role: Role, sp: Spot, yourId: string): { spot: Spot; act: Action } | null {
  var want = yourId;
  if (yourId === "puppet_cut") want = "puppet_voice";
  else if (yourId === "puppet_voice") want = "puppet_cut";
  else if (yourId !== "puppet_show" && yourId !== "puppet_finish" && yourId !== "puppet_return") return null;
  if (worldCanAct(s, c, role, sp.id, true, want)) return null;
  return { spot: sp, act: worldFindAction(c, want) };
}
