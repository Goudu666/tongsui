// 「拼一片天」（docs/SIDE.md，样机）：两台手机挨着放，拼成一整片夜空。这里只管一件事：把一边的话原样转给另一边。
//
// 没有输赢、不改日子、不进存档，所以没有规则要服务器判。流星几时扔的、线连上没有，都是两台机器照共同的钟自己算
// （client/scripts/duet/side_table.gd）。服务器自己要说的话只有四句，都带 srv：
//   wait 收到了，等 TA 也点开 / none TA 不在 / busy 眼前有事，先办事 / call TA 在楼顶等你（发给还没点开的那一边）、off 不等了
//
// 两个人都躺在楼顶上的时候日子停着（sideRuns），谁走开、断线，就接着走。

/** 谁点开了；这一跳各自说了几句 */
interface SideState { on: { [R in Role]?: boolean }; tick: number; said: { [R in Role]?: number } }
interface LifelineMatch { side?: SideState }

/** 一句最长多少个字符；一跳（十分之一秒）最多转几句。客户端手指动着的时候一秒二十句上下 */
var SIDE_LONG = 600;
var SIDE_RATE = 10;

function sideHear(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any): void {
  var me = s.presences[role], other = lifeOther(role), ta = s.presences[other];
  if (!me) return;
  var st = s.side || (s.side = { on: {}, tick: s.tick, said: {} });
  if (st.tick !== s.tick) { st.tick = s.tick; st.said = {}; }
  st.said[role] = (st.said[role] || 0) + 1;
  if (st.said[role]! > SIDE_RATE || JSON.stringify(body).length > SIDE_LONG) return; // 丢一句不要紧：钟和手指的位置都是接着报的
  if (body.bye !== undefined) { sideLeave(d, s, role); return; }
  if (!st.on[role]) {
    if (body.hi === undefined) return;
    var life = s.record.life;
    if (!ta || s.record.solo) { send(d, OP.SIDE, { srv: "none" }, [me]); return; }
    if (life && life.world && life.world.event) { send(d, OP.SIDE, { srv: "busy" }, [me]); return; }
    st.on[role] = true;
    send(d, OP.SIDE, { srv: "wait" }, [me]);
    if (!st.on[other]) send(d, OP.SIDE, { srv: "call" }, [ta]);
  }
  if (!st.on[other] || !ta) return;
  delete body.srv; // 这一栏只有服务器能说
  send(d, OP.SIDE, body, [ta]);
}

/** 走开、断线、重连：另一边在的话知会一声 */
function sideLeave(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role): void {
  if (!s.side || !s.side.on[role]) return;
  delete s.side.on[role];
  var other = lifeOther(role), ta = s.presences[other];
  if (ta) send(d, OP.SIDE, s.side.on[other] ? { bye: 1 } : { srv: "off" }, [ta]);
}

/** 两个人都在楼顶上：日子停着 */
function sideStill(s: LifelineMatch): boolean {
  return !!s.side && !!s.side.on.qing && !!s.side.on.mei && !!s.presences.qing && !!s.presences.mei;
}
