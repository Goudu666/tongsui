// 五处住处都在的内容（docs/BIRTH.md）：还没画的那几张从老楼抄一张（点位、出口换个名字），内容和引擎就能先测着。
// 图画出来进了 content/maps/ 以后这里自动不补，全画完了可以删。
export function allHomes(real) {
  const J = (x) => JSON.parse(JSON.stringify(x));
  const c = J(real);
  const base = c.map.scenes.find((s) => s.id === "building");
  let top = Math.max(...c.map.scenes.map((s) => s.index));
  for (const t of c.birth.tiers) {
    if (c.map.scenes.some((s) => s.id === t.home)) continue;
    top += 1;
    const dy = top * c.map.stride - base.top;
    c.map.scenes.push({ ...J(base), id: t.home, name: t.place, index: top, top: base.top + dy, floors: base.floors.map((y) => y + dy), home: true });
    for (const z of real.map.zones.filter((x) => x.scene === "building")) c.map.zones.push({ ...J(z), id: `${t.home}_${z.id}`, scene: t.home, rect: [z.rect[0], z.rect[1] + dy, z.rect[2], z.rect[3]] });
    for (const sp of real.map.spots.filter((x) => x.scene === "building")) c.map.spots.push({ ...J(sp), id: `${t.home}_${sp.id}`, zone: `${t.home}_${sp.zone}`, scene: t.home, at: [sp.at[0], sp.at[1] + dy] });
    const down = real.map.exits.find((e) => e.scene === "building" && e.to === "street");
    c.map.exits.push({ ...J(down), id: `${t.home}.to_street`, scene: t.home, at: [down.at[0], down.at[1] + dy] });
    const up = real.map.exits.find((e) => e.scene === "street" && e.to === "building");
    c.map.exits.push({ ...J(up), id: `street.to_${t.home}`, to: t.home, arrive: [up.arrive[0], up.arrive[1] + dy] });
  }
  return c;
}
