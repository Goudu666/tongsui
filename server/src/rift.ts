// 话赶话：两个人选得不一样，可其中一个说了那句收不回来的，就按那一句算（events 的 anyone）。
// 什么时候碰上由条件定（cue_day.ts、随机池），这儿只管结算。影子不替人选这样的项（sim.ts 的 lifeShadowChoose）。

/** 一个人选了就算数的结果：选得不一样、有一个人选了这几样之一，用它，不用 dissonance。排在前头的先算 */
interface RiftEnd { text: string; memory?: string; bond: Partial<Bond>; flags: string[] }
interface LifeEvent { anyone?: { [optionId: string]: RiftEnd } }

/** 选得不一样的两个人里，有没有谁选了一个人就算数的那样 */
function riftAnyone(ev: LifeEvent, picks: { [R in Role]?: string | null }): RiftEnd | null {
  for (var id in ev.anyone || {}) if (picks.qing === id || picks.mei === id) return ev.anyone![id];
  return null;
}
