extends RefCounted
## 一世头一天，牌子一样一样露面（progressive disclosure，docs/FOCUS.md 第 8 节）：用到哪样才摆哪样，不在头一秒把分数、钱、需求全贴到脸上。
##   HIDE  头一回见面还没演：什么都不摆，只有街和人
##   MEET  认识了，心思还没定：几岁几点、TA 的牌
##   ALL   定了心思（或者先不定）：日子开始过了，全摆出来
## 只看 main 手里已经有的东西，不记状态：重连、换设备都一样。

const HIDE := 0
const MEET := 1
const ALL := 2


## met：头一回那件事过没过；due：正等着定心思；asked：那张卡已经递过、合上了
static func step(turn: int, met: bool, due: bool, asked: bool) -> int:
	if turn > 0:
		return ALL
	if not met:
		return HIDE
	return MEET if due and not asked else ALL


static func of(m: Node) -> int:
	if m.offline_preview or m.life.is_empty():
		return ALL
	if m.last_world.is_empty():  # 头一份 WORLD 还没到：头一天宁可先空着
		return HIDE if int(m.life.get("turn", 0)) == 0 else ALL
	var st: Variant = m.last_world.get("story")
	var next: Variant = st.get("next") if st is Dictionary else null
	return step(int(m.life.get("turn", 0)), not next is Dictionary or next.get(m.my_role) == null, m.focus.due(), m.focus.asked())


## 照着露到哪一步，把 HUD 上那几样收起来（_refresh_hud 摆好以后叫）
static func dress(m: Node) -> void:
	var n := of(m)
	m.hud.bare = n == HIDE
	if n == ALL:
		return
	m.hud.needs = {}
	m.hud.money = -1.0
	m.hud.story = {}
	m.hud.note = ""
	m.promises.tag.visible = false
	m.stat_strip.visible = false
	m.goal_panel.visible = false
