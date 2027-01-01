// 能走的城里能做的事（docs/TOWN_DEEDS.md）。清单在 content/town.yaml，城图上的地点在 content/town.places.json。
// 位置一律是城图的米（actors[谁].c，city.ts）；没报过 c 的是横版，照老地图的 zone 认。

interface TownPlace { id: string; name: string; x: number; y: number; r: number; at: "out" | "in" | "top" }
interface TownGives { body?: number; mind?: number; charm?: number; mood?: number; hunger?: number; energy?: number; money?: number; close?: number; xp?: { [id: string]: number }; flags?: string[] }
interface TownDeed {
  id: string; act: string; like: string; sec: number;
  whose?: "mine" | "theirs"; when?: [number, number]; seasons?: string[]; requires?: CueNeed; need?: CueNeed; lack?: string;
  again?: "once" | { rest?: number; age?: boolean };
  says: string[]; gives: TownGives;
  best?: { need: CueNeed; says: string[]; gives: TownGives }[];
  nth?: { n: number; says: string; gives: TownGives }[];
  two?: { says: string; close?: number };
  mark?: string;
}
interface TownThing {
  id: string; name: string; place: string; at: [number, number]; h: number; seat?: [number, number, number, number];
  spots: string[]; does: string[]; work: string[]; hires: string[]; acts: string[]; home?: string[]; deeds: TownDeed[];
}
interface TownContent { places: TownPlace[]; things: TownThing[]; folk: { [scene: string]: [number, string][] } }
interface Content { town?: TownContent }

/** 楼顶这几处，脚底下得有这么高才算在上头 */
var TOWN_TOP = 3;

/** 城图上这一点在哪个地点：圈套着圈的认小的；站在楼顶上的认楼顶。哪儿都不挨着返回 null */
function townAt(c: Content, x: number, y: number, h?: number): string | null {
  var list = c.town ? c.town.places : [], best: TownPlace | null = null, up = (h || 0) >= TOWN_TOP;
  for (var i = 0; i < list.length; i++) {
    var p = list[i], dx = p.x - x, dy = p.y - y;
    if (dx * dx + dy * dy > p.r * p.r || (p.at === "top" && !up)) continue;
    if (!best || (up && p.at === "top" && best.at !== "top") || (p.r < best.r && !(up && best.at === "top" && p.at !== "top"))) best = p;
  }
  return best ? best.id : null;
}
