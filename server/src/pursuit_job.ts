// 工作这条线过一轮（docs/WORK.md）：交代的活、考评、店里的生意、凭旁的本事过坎。没有这些事就照 content/pursuits/work.yaml 的 makes 走。

/** 交代的活交上去那一句：轮着来 */
var JOB_DONE = ["{人}来看了一圈，点了点头。", "天黑以前弄完的，{人}没再说第二句。", "{人}看完，把下一件也说了。", "弄完的时候，{人}正往这边走。", "{人}说，这么快。又看了一眼钟。", "{人}在本子上打了个勾，勾打得挺长。"];

var PURSUIT_JOB: PursuitHooks = {
  round: function (x) {
    var p = x.s.persons![x.role], j = careerJob(x.s, x.c, x.role), k = j && careerFind(x.c, j.id);
    if (!j || !k) return null;
    var till = careerShopRound(x.s, x.c, x.role, x.lv);
    if (x.id !== j.id) return till ? { made: till } : null; // 面馆里颠勺：练的是后厨，账还是店里的
    j.n++;
    var off = careerOff(x.s, x.c, x.role, k, j, x.lv);
    if (off) return { made: off };
    if (j.off) { // 退下来了：没有考评、大日子、对头，也没人派活；大活、难题、跟着学的照样来
      var more = careerKnown(x.s, x.role, k, j) || careerPupil(x.s, x.c, x.role, j, x.lv) || careerGreat(x.s, x.role, k, j, x.lv, x.way) || careerHard(x.s, x.role, k, j, x.lv, x.way) || careerAhead(x.s, x.c, x.role, k, x.lv, x.way) || till;
      return more ? { made: more } : null;
    }
    j.perf = Math.round((j.perf + (x.way.lv >= x.lv - 2 ? JOB_PERF.hard : JOB_PERF.easy)) * 10) / 10;
    var big = careerBig(x.s, x.role, k, j, x.lv, x.way);
    if (big) return { made: big };
    var seat = careerSeat(x.s, x.c, x.role, k, j, x.lv);
    if (seat) return { made: seat };
    if (!j.big || j.big.n > 1) careerFoe(x.s, x.c, x.role, k, j, x.lv); // 大日子早上那句别让对头盖过去
    if (k.ways.lead.indexOf(x.way.id) >= 0) careerNear(j, "mate", 0.05);

    // 坎：旁的本事够高的，直接过
    var next = x.lv + 1, e = pursuitOf(p, x.id), say: string | undefined;
    if (e && x.c.pursuits!.walls.at.indexOf(next) >= 0 && (e.over || 0) < next) {
      var kin = careerKin(x.c, p, k, j.shop && careerShop(x.c, j.shop.k));
      if (kin.lv >= next && kin.lv >= 4) {
        var free = pursuitCopy(e as any) as any as PursuitEntry;
        free.over = next;
        delete free.wall;
        pursuitPut(p, x.id, free);
        say = kin.name + "的底子用上了";
      }
    }

    if (j.n - j.rev >= JOB_REVIEW) return { made: careerReview(x.s, x.c, x.role, k, j, x.lv) };
    var known = careerKnown(x.s, x.role, k, j);
    if (known) return { made: known };
    var pupil = careerPupil(x.s, x.c, x.role, j, x.lv);
    if (pupil) return { made: pupil };
    var great = careerGreat(x.s, x.role, k, j, x.lv, x.way);
    if (great) return { made: great };
    var fork = careerCrew(x.s, x.role, k, j) || careerHard(x.s, x.role, k, j, x.lv, x.way);
    if (fork) return { made: careerForkCall(k, x.lv, fork) };
    var ahead = careerAhead(x.s, x.c, x.role, k, x.lv, x.way);
    if (ahead) return { made: careerForkCall(k, x.lv, ahead) };
    var t = j.task;
    if (t && t.way === x.way.id && t.n < t.need) {
      t.n++;
      if (t.n >= t.need) {
        j.perf += JOB_PERF.task;
        careerNear(j, "boss", 0.5);
        return { made: { head: "交差了", title: x.way.name, text: careerCall(k, x.lv, JOB_DONE[j.n % JOB_DONE.length].replace("{人}", k.people.boss)), keep: false, xp: 2, money: Math.round((0.6 + x.lv * 0.25) * 10) / 10 } };
      }
      return { say: say || "还差 " + (t.need - t.n) + " 轮就交差" };
    }
    if (till) return { made: till };
    return say ? { say: say } : null;
  },
};
