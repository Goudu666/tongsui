// 没告诉 TA 的事（content/secrets.yaml，说明见 docs/WANTS.md 第三节）。纯函数，不依赖 Nakama。
//
// 各自的事（solo）结算完，两边都收得到那条日志，TA 那边会看见「TA 遇到了什么，选了什么」。有些事不能这么说穿：
// 替人交了住院费、替人接了个电话没转告。登记在 secrets.yaml 里的那几件，发给 TA 的只剩一句「有件事没跟你说」（kind: hush）；
// TA 后来在自己的日子里碰上了（knew 那个标记），那一条就不遮了。一辈子走完，两个人一起看：当年是谁、TA 知不知道。
//
// 只在发出去的时候遮（room.ts 的 broadcastLog、room_view.ts 的 snapshot），存档里的长卷一个字不少，也不往局面里添东西。

interface Secret {
  id: string;
  /** 哪几件事 */
  events: string[];
  /** 选了哪几项才算瞒着 */
  options: string[];
  /** 走完以后写的那句。{name} 是瞒着的人，{ta} 是被瞒的那个 */
  line: string;
  /** 被瞒的那个人身上有了这个标记，就是自己碰上了。knew、told 都没写的，到走也没说 */
  knew?: string;
  /** 瞒着的那个人身上有了这个标记，就是自己说了 */
  told?: string;
}
interface Content { secrets?: Secret[] }

/** 走完以后给两边看的一条 */
interface SecretView {
  role: Role;
  /** 那年几岁 */
  age: number;
  text: string;
  knew: boolean;
  /** TA 几岁知道的。知道了、可是翻不着是哪天的，没有这一项 */
  knewAge?: number;
  /** 是瞒着的那个人自己说的 */
  told?: boolean;
}

/** 这条日志是 role 的哪一件瞒着的事 */
function secretOf(c: Content, e: LogEntry, role: Role): Secret | null {
  var list = c.secrets || [];
  var id = e.events[role], pick = e.choices[role];
  if (e.kind !== "solo" || !id || !pick) return null;
  for (var i = 0; i < list.length; i++) if (list[i].events.indexOf(id) >= 0 && list[i].options.indexOf(pick) >= 0) return list[i];
  return null;
}

/** role 瞒着的这一件，TA 知不知道了：自己碰上的，或者 role 说的 */
function secretOut(s: LifeState, x: Secret, role: Role): boolean {
  return (!!x.knew && lifeHasFlag(s.persons![lifeOther(role)], x.knew)) || (!!x.told && lifeHasFlag(s.persons![role], x.told));
}

/** 从长卷第 from 条往后找，role 哪年选了会打上 flag 的那一项 */
function secretAge(s: LifeState, c: Content, role: Role, flag: string, from: number): number | null {
  for (var j = from; j < s.log.length; j++) {
    var id = s.log[j].events[role], pick = s.log[j].choices[role];
    var o = id && pick && lifeHasEvent(c, id) ? lifeFindOption(lifeFindEvent(c, id), pick) : null;
    if (o && o.effects.flags.indexOf(flag) >= 0) return s.log[j].age;
  }
  return null;
}

/** 发给 viewer 看的那一份：TA 瞒着、viewer 还不知道的，遮成一句 */
function secretMask(s: LifeState, c: Content, viewer: Role, e: LogEntry): LogEntry {
  if (s.phase === "ended") return e;
  var hid = secretOf(c, e, lifeOther(viewer));
  if (!hid || !s.persons || secretOut(s, hid, lifeOther(viewer))) return e;
  return {
    turn: e.turn, age: e.age, label: e.label, kind: "hush", minute: e.minute,
    events: { qing: null, mei: null }, choices: { qing: null, mei: null }, shadow: [], resonance: null, text: "",
  };
}

/** 有没有要遮的：没有的话两边收的是同一份，照旧发一遍 */
function secretAny(s: LifeState, c: Content, entries: LogEntry[]): boolean {
  return entries.some(function (e) { return ROLES.some(function (r) { return secretMask(s, c, r, e) !== e; }); });
}

/** 一辈子走完：两个人各瞒过什么，TA 后来知不知道。按先后排 */
function secretList(s: LifeState, c: Content): SecretView[] {
  var out: SecretView[] = [];
  if (!s.persons) return out;
  for (var i = 0; i < s.log.length; i++) {
    for (var r = 0; r < ROLES.length; r++) {
      var role = ROLES[r], ta = lifeOther(role);
      var hid = secretOf(c, s.log[i], role);
      if (!hid) continue;
      var text = nameIn(hid.line, s.persons[role].name).split("{ta}").join(s.persons[ta].name);
      var v: SecretView = { role: role, age: s.log[i].age, text: text, knew: secretOut(s, hid, role) };
      if (v.knew) {
        var at = hid.knew ? secretAge(s, c, ta, hid.knew, i) : null, said = hid.told ? secretAge(s, c, role, hid.told, i) : null;
        if (said !== null && (at === null || said < at)) { at = said; v.told = true; }
        if (at !== null) v.knewAge = at;
      }
      out.push(v);
    }
  }
  return out;
}
