// 章：一辈子分七段，只管岁数、章名和章首那一句（content/story.yaml）。
// 章里没有非演不可的事。从前的主线（到了日子就得去、不去就硬塞）2027-01 拿掉了：两个人的事都是「由头」，
// 条件对上了、人又正好走到那儿，就碰上；不去也没人催（cue_day.ts，docs/CUES.md）。

interface StoryChapter {
  id: string;
  title: string;
  /** [起始岁, 结束岁]，章和章首尾相接 */
  ages: number[];
  /** 这一章新开的地图 */
  opens: string[];
  /** 章首那一句 */
  intro: string;
  /** 两个人不住一处时章首卡上换成的字（客户端 ui/near.gd） */
  apart?: { title?: string; intro?: string };
  /** 这一章走到哪道关口（落在这一章里，或下一章的头一天） */
  closes: string[];
}

interface StoryContent { chapters: StoryChapter[] }
interface Content { story: StoryContent }

/** 这个岁数在第几章（从 1 起；没有就是 0） */
function storyChapterAt(c: Content, age: number): number {
  var chs = c.story ? c.story.chapters : [];
  for (var i = 0; i < chs.length; i++) if (age >= chs[i].ages[0] && age <= chs[i].ages[1]) return i + 1;
  return 0;
}

/** 发给客户端的章名。next 只在头一回见面还没过的时候有（手机上先什么牌子都不摆，ui/unveil.gd）；force 是老安装包认的，一律是空的 */
function storyView(s: LifeState, c: Content): { chapter: number; title: string; intro: string; next: { [R in Role]?: string | null }; force: boolean } | null {
  if (!s.world || !c.story) return null;
  var n = storyChapterAt(c, lifeAgeAt(s.turn));
  if (n === 0) return null;
  var ch = c.story.chapters[n - 1];
  var own = (!birthNextDoor(s) && ch.apart) || {};
  var first = worldOpeningEvent(s, c), hi = first ? first.title : null;
  return { chapter: n, title: own.title || ch.title, intro: own.intro || ch.intro, next: { qing: hi, mei: hi }, force: false };
}
