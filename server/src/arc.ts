// 一辈子的线（docs/WANTS.md）：同一条线上的一步一步，不跟随机池抢，够条件的那天傍晚一定来。纯函数，不依赖 Nakama。
//
// 事件上写 arc: <线>.<第几步>（yard.2、mate.1）。写了 arc 的：
//   - 不进随机池（worldStartDay 抽各自的事时跳过），另排在 fate.arc[role] 上：那天原来有什么照旧有什么，这是多出来的一件；
//   - 同一个 arc 可以写好几个版本（TA 替你交了钱的、没交的），碰上一个，别的就都不来了；
//   - 够条件的不止一件时 weight 大的先来，一样大的抽一个，剩下的明天再说；
//   - 傍晚起才发生（写了 when 的照 when）：上学上班的钟点让出来，睡早了没碰上，明天还来。
// 所以岁数的段要留够两三个日子（青年一个日子一年，中年三年，老年五年）。
// 只有各自的事（solo）写得了 arc，不写 where：不用人走到哪儿去找。

/** 没写 when 的，从第几段起（SLOTS：早上 / 上午 / 下午 / 傍晚 / 晚上） */
var ARC_SLOT = 3;

/** 这个人走过的步子：{ "yard.2": true } */
function arcPast(s: LifeState, c: Content, role: Role): { [arc: string]: boolean } {
  var past: { [arc: string]: boolean } = {};
  for (var i = 0; i < s.log.length; i++) {
    var id = s.log[i].events[role];
    var ev = id ? lifeIndex(c).byId[id] : null; // 只有随机池里的事写得了 arc，主线不用看
    if (ev && ev.arc) past[ev.arc] = true;
  }
  return past;
}

/** 今天轮到这个人走哪一步，没有就是 null。只有一件够条件时不吃随机数：没有 arc 的人生一步不差 */
function arcToday(s: LifeState, c: Content, role: Role, ok: (e: LifeEvent) => boolean): string | null {
  var past = arcPast(s, c, role);
  var top: LifeEvent[] = [];
  for (var i = 0; i < c.events.length; i++) {
    var e = c.events[i];
    if (!e.arc || past[e.arc] || !ok(e)) continue;
    if (top.length > 0 && e.weight < top[0].weight) continue;
    if (top.length > 0 && e.weight > top[0].weight) top = [];
    top.push(e);
  }
  if (top.length === 0) return null;
  return top.length === 1 ? top[0].id : lifePickWeighted(s, top, function (x) { return x.weight; })!.id;
}

/** 早上排好的这一步，这一段来不来。看对方的那几条再看一遍：对方今天先走了一步，这一版可能就不对了，明天重排 */
function arcStill(s: LifeState, c: Content, role: Role, id: string): boolean {
  var ev = lifeFindEvent(c, id);
  if (!(ev.when ? storyNow(ev, s.world!.slot) : s.world!.slot >= ARC_SLOT)) return false;
  var ta = ev.requires.ta, flags = s.persons![lifeOther(role)].flags;
  return !ta || (lifeHasAll(flags, ta.flags) && lifeHasNone(flags, ta.notFlags));
}
