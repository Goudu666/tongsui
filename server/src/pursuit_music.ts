// 音乐这条线自己的口子（docs/PURSUITS.md 第 3 节「round 口子」，docs/MUSIC.md）。做出什么照 content/pursuits/music.yaml 的 makes 走，这儿只管头上冒的话：
// 写过的歌会再响起来（弹给人听的时候底下有人点、自己练的时候又过一遍、弹的是 TA 写的），卡在坎上的时候说一句实话。
// 纯函数：掷骰子只用 freeRand(x.s)。

/** 弹给人听的那几种做法 */
var MUSIC_OUT = ["mu_gt_back", "mu_gt_busk", "mu_gt_stage", "mu_gt_band", "mu_pn_window", "mu_pn_hotel", "mu_pn_solo", "mu_sg_tea", "mu_sg_hallbig", "mu_sg_own", "mu_sg_choir", "mu_hq_bridge", "mu_hq_house", "mu_hq_troupe"];
/** 弹给 TA 一个人听的 */
var MUSIC_TA = ["mu_gt_ask", "mu_pn_four", "mu_sg_for"];
/** 手上正写着、录着新的，不去想旧的 */
var MUSIC_BUSY = ["mu_gt_write", "mu_gt_set", "mu_pn_write", "mu_pn_set", "mu_pn_print", "mu_sg_words", "mu_hq_write", "mu_hq_set"];
/** 写过歌的，几轮里有一轮提起它 */
var MUSIC_BACK = 0.22;

/** 按这会儿在哪儿、给谁弹，说到那首歌的话。# 是歌名 */
var MUSIC_SAYS = {
  out: ["有人点《#》", "《#》，底下会唱了", "末一个，《#》", "又是《#》"],
  mine: ["把《#》又过了一遍", "《#》改了个音", "弹着弹着，《#》"],
  ta: ["TA 要听《#》", "《#》，慢一点弹"],
  theirs: ["这首是 TA 写的，《#》", "弹 TA 那首《#》"],
  both: ["《#》，一人一段", "《#》，你起头"],
};
/** 练久了，上面几句听熟了，多半说这些：空当场填（pursuit_vary.ts 的 slotFill），一回一个样。填满了十八个字以内 */
var MUSIC_LONG = {
  out: ["{who}点《#》", "{who}会唱《#》了", "《#》，{place}那边也听见了", "{who}爱听《#》", "{when}也弹过《#》"],
  mine: ["《#》里有{place}的动静", "{who}在哼《#》", "《#》换成{when}的弹法", "《#》，像{thing}在响", "《#》是{when}写的"],
  ta: ["《#》，{when}也弹过", "《#》，弹成{when}的味"],
  theirs: ["{when}，弹 TA 的《#》", "TA 的《#》，像{place}", "TA {when}写的《#》"],
  both: ["《#》，{who}打拍子", "《#》，到{place}那句我接"],
};
/** 练久了，提起旧歌的回数也少些 */
var MUSIC_BACK_LONG = 0.14;
/** 三、六、九级往上是坎（熟练度要得多）：刚上去的那一阵，说一句实话 */
var MUSIC_STUCK = ["这一段老过不去", "昨天还会的", "先慢下来", "又回到老毛病上了", "差的那一点说不上来"];

var PURSUIT_MUSIC: PursuitHooks = {
  round: function (x) {
    var e = pursuitOf(x.s.persons![x.role], x.id), long = !!e && e.n >= ECHO_LONG;
    var dice = freeRand(x.s), song = MUSIC_BUSY.indexOf(x.way.id) < 0 && dice < (long ? MUSIC_BACK_LONG : MUSIC_BACK) ? musicSong(x) : null;
    if (song) {
      var key: keyof typeof MUSIC_SAYS = x.duo && song.with ? "both"
        : song.by !== x.role ? "theirs"
          : MUSIC_OUT.indexOf(x.way.id) >= 0 ? "out" : MUSIC_TA.indexOf(x.way.id) >= 0 ? "ta" : "mine";
      var list = (long && freeRand(x.s) < 0.8 ? MUSIC_LONG : MUSIC_SAYS)[key];
      return { say: slotFill(x.s, x.c, list[Math.floor(freeRand(x.s) * list.length)]).replace("#", song.title.replace(/[《》]/g, "")) }; // 当场起的歌名自己带着书名号
    }
    if (e && x.lv >= 3 && x.lv % 3 === 0 && dice > 0.94 && pursuitPct(x.c, e) < 50) return { say: MUSIC_STUCK[Math.floor(freeRand(x.s) * MUSIC_STUCK.length)] };
    return null;
  },
};

/** 挑一首写过的：自己的、一人一半的都算；和 TA 认识，TA 写的也弹 */
function musicSong(x: PursuitCtx): PursuitWork | null {
  var known = x.s.persons![x.role].flags.indexOf("p_known") >= 0 || !x.s.abode;
  var songs = (x.s.works || []).filter(function (w) { return w.tag === "song" && (w.by === x.role || w.with || known); });
  return songs.length ? songs[Math.floor(freeRand(x.s) * songs.length)] : null;
}
