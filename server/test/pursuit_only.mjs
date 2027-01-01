// 非得停下来一直做某样爱好才碰得上的事、才走得到的结局（docs/PURSUITS.md 第 4 节）。
// 抽样过一辈子的测试（story.test）里没有人停下来练，抽多少世也抽不到它们；走不走得到由 pursuit_events.test 按链条钉着。
// 从爱好打的标记（pu_、pl_、pm_、makes 的 flags）往下推：要这种标记的事，它打的标记别处又没有，要那个标记的也算。

/** @returns {{ events: Set<string>, ends: Set<string>, tracks: Set<string>, flags: Set<string>, from: Map<string, object[]> }} from：标记 → 打它的事 */
export function pursuitOnly(C) {
  const made = new Set();
  for (const k of C.pursuits.list) {
    for (let n = 1; n <= 10; n++) made.add(`pu_${k.id}_${n}`);
    for (const n of [2, 5, 8]) made.add(`pl_${k.line}_${n}`);
    for (const f of k.gives ?? []) made.add(f); // 口子里发的（考了头名、登了论文）
    for (const w of k.ways) for (const m of w.makes) { made.add(`pm_${k.id}_${m.id}`); for (const f of [...(m.flags ?? []), ...(m.nth ?? []).flatMap((x) => x.flags ?? [])]) made.add(f); }
  }
  for (const f of C.work.gives) made.add(f); // 停下来干活打的（career.ts）
  const all = [...C.events, ...C.events.filter((e) => e.cue)], from = new Map(), give = (f, e, o) => from.set(f, [...(from.get(f) ?? []), { e, o }]);
  for (const e of all) {
    for (const o of e.options) for (const f of [...(o.effects.flags ?? []), ...(o.effects.flagsIf ?? []).flatMap((w) => w.add), ...(o.check?.success?.flags ?? []), ...(o.check?.fail?.flags ?? [])]) give(f, e, o);
    for (const r of [...Object.values(e.resonance ?? {}), e.dissonance]) for (const f of r?.flags ?? []) give(f, e, null);
    for (const g of e.grades ?? []) for (const f of g.flags ?? []) give(f, e, null);
  }
  const events = new Set(), flags = new Set(made);
  // 别处也打得到的不算（一样标记既能练出来、又能碰上）
  for (const f of flags) if (from.has(f)) flags.delete(f);
  // 要对方身上有的（requires.ta：TA 那扇窗还亮着，是 TA 在念书）也一样，两个人都没停下来练
  const needs = (rq) => !!rq?.work || !!rq?.who || [...(rq?.flags ?? []), ...(rq?.ta?.flags ?? [])].some((f) => flags.has(f));
  for (let more = true; more;) {
    more = false;
    for (const e of all) if (!events.has(e.id) && needs(e.requires)) { events.add(e.id); more = true; }
    for (const [f, list] of from) if (!flags.has(f) && list.every(({ e, o }) => events.has(e.id) || needs(o?.requires))) { flags.add(f); more = true; }
  }
  const ends = new Set([...C.endings.pair, ...C.endings.lives].filter((e) => needs(e.requires)).map((e) => e.id));
  const tracks = new Set(C.tracks.filter((t) => needs(t.requires)).map((t) => t.id)); // 拿练出来的本事吃饭的行当（跑场子）
  return { events, ends, tracks, flags, from };
}
