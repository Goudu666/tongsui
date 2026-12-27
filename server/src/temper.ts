// 没人管的时候照自己的脾气过日子（docs/PURSUITS.md 第 8 节，数在 content/pursuits/aims.yaml）：
// 性子是从小到大选出来的（nature.ts），还看不出来的时候照生来带的天赋。只管替自己过日子的那个，人点了什么就做什么。

interface PursuitContent {
  aims: {
    life: AimLife[];
    tempers: { [nature: string]: { stay: number; lines: { [line: string]: number } } };
    talents: { [flag: string]: { [line: string]: number } };
  };
}

/** 头两样性子，头一样算足，第二样算六成。自己拿的主意还不够多就先不算 */
function temperOf(c: Content, p: Person): { id: string; w: number }[] {
  if (!p.nature || !c.nature || p.nature.n < c.nature.least) return [];
  return natureRank(c, p).slice(0, 2).map(function (id, i) { return { id: id, w: i ? 0.6 : 1 }; });
}

/** 这条线合不合脾气：0 到 0.8 上下 */
function temperLike(c: Content, p: Person, line: string): number {
  var A = c.pursuits!.aims, v = 0;
  temperOf(c, p).forEach(function (t) { v += (A.tempers[t.id] ? A.tempers[t.id].lines[line] || 0 : 0) * t.w; });
  for (var f in A.talents) if (p.flags.indexOf(f) >= 0) v += (A.talents[f][line] || 0) * (v ? 0.5 : 1);
  return v;
}

/** 一样做几轮以后想换一换：沉得住气的坐一下午，胆子大的坐不住 */
function temperStay(c: Content, p: Person): number {
  var t = temperOf(c, p)[0], x = t && c.pursuits!.aims.tempers[t.id];
  return x ? x.stay : 8;
}
