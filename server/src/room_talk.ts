// 商量着来在房间里的那一半（规则在 talk.ts）：谁的安装包认得、事情一摆出来开不开、变了就把各自看得见的那一份发给各自。

interface LifelineMatch {
  /** 说过「我认得 TALK」的安装包 */
  talkReady?: { [R in Role]?: boolean };
  /** 上回各自看见的是什么样子：变了才再发 */
  talkTold?: { [R in Role]?: string };
}

/** 事情刚摆出来：两个座位都会商量才开（真人看安装包认不认；电脑和不在场的影子都会）。没有真人在就不开，照旧由影子各选各的 */
function talkBegin(s: LifelineMatch, pe: PendingEvent) {
  var ready = s.talkReady || {}, any = false;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (!s.presences[r]) continue;
    if (!ready[r]) return;
    any = true;
  }
  if (any) talkOpen(s.record.life!, CONTENT, pe);
}

function talkHear(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null) {
  if (body.ready === true) {
    (s.talkReady || (s.talkReady = {}))[role] = true;
    if (s.talkTold) delete s.talkTold[role]; // 重连回来的：整份再给一回
    return;
  }
  var got = talkInput(s.record.life!, CONTENT, role, body);
  if (got.error) {
    sendError(d, sender, got.error);
    // 手快的那一下，自己屏幕上已经盖了印：把真的那份再给他一回。不给的话，两个人都点了走不了的那项，就都以为在等对方
    if (s.talkTold) delete s.talkTold[role];
  }
  if (got.entry) broadcastLog(d, s, dramaEntries(s.record.life!, CONTENT, [got.entry]));
}

/** 每一跳的末尾：商量到哪一步变了，就告诉各自 */
function talkTell(d: nkruntime.MatchDispatcher, s: LifelineMatch) {
  var life = s.record.life!, pe = life.world && life.world.event;
  if (!pe || !pe.talk) { if (s.talkTold) delete s.talkTold; return; }
  var told = s.talkTold || (s.talkTold = {});
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], p = s.presences[r];
    if (!p || !s.talkReady || !s.talkReady[r]) continue;
    var view = talkView(life, CONTENT, pe, r), key = JSON.stringify(view);
    if (told[r] === key) continue;
    told[r] = key;
    send(d, OP.TALK, view, [p]);
  }
}
