extends RefCounted
## 事件和关口的那几张卡：一件事来了弹出来的选择框（各自的事、默契事、主线）、关口的选路卡和上面的尺子、
## 选完以后的「等 TA」、结果卡（各自的事、默契、检定、关口揭晓）、心愿卡。
## 卡里的小部件各有各的脚本：尺子 path_ruler.gd，揭晓 reveal.gd，接话 duet/duet_ui.gd，一二三 duet/tandem_ui.gd，小签 after_card.gd，心愿 wish_card.gd。
## 规则都在服务器（sim.ts、story.ts、duet.ts）：这里不结算，只把 EVENT 和 LOG 里给的东西画出来、把选的那一项发回去。
## 弹窗本身（_open_modal / _close_modal、modal_body）和「哪条日志弹哪张卡」的分派（_on_log_entries）还在 main.gd。
## 照 legacy_ui.gd 的老办法：EventCards.new(self)，碰 main 的东西写 m.xxx。
##
## main.gd 在这几处调进来：
##   net.event_started、_resume_event、_replay_held → on_event_started
##   _resume_event（重连回来，我已经选过了）          → pick_shown / option_text
##   _on_log_entries、_replay_held                  → show_result（里头再分：关口揭晓、镜像、检定、小签）/ show_wish
##   duet_ui.gd、tandem_ui.gd                       → option_text / check_verdict / head_when

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Near := preload("res://scripts/ui/near.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Resonance := preload("res://scripts/ui/resonance.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const DuoUI := preload("res://scripts/duet/duo_ui.gd")
const TandemUI := preload("res://scripts/duet/tandem_ui.gd")
const AfterCard := preload("res://scripts/ui/after_card.gd")
const WishCard := preload("res://scripts/ui/wish_card.gd")
const Juice := preload("res://scripts/ui/juice.gd")
const Tone := preload("res://scripts/ui/tone.gd")
const Cutin := preload("res://scripts/ui/cutin.gd")
const DramaUi := preload("res://scripts/ui/drama_ui.gd")
const REVEAL_W := 860.0      ## 两边站着人的揭晓卡多宽
const Reveal := preload("res://scripts/ui/reveal.gd")
const Pull := preload("res://scripts/duet/pull_text.gd")
const PathRuler := preload("res://scripts/ui/path_ruler.gd")
const Money := preload("res://scripts/ui/money.gd")

## 检定：有些选项成不成要看本事和运气（服务端 growth.ts 掷的，结果跟着日志过来）。
## 两个人在默契事件里选了同一项，就是搭把手：按本事大的那个算。
const STAT_TEXT := {"body": "体魄", "mind": "心智", "charm": "魅力", "luck": "运气"}

const TITLE_FS := 96  ## 事件、关口的大标题

var m: Node  ## main.gd
var _gate_seen := ""  ## 哪道关的选路卡在眼前摆过：没摆过就揭晓的，揭晓卡上补一句是什么事


func _init(main: Node) -> void:
	m = main


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 属性按百分制给人看（服务器里是 0~10，关口的线也是这么换的：sim.ts → lifePoints）
static func _points(v: Variant) -> int:
	return int(floor(float(v) * 10.0 + 0.001))


## 关口结果卡最底下那行「从今天起：念重点初中。」：这一关把我放到了哪条路上。
## 孩子的关口不写：过关的是孩子，results 里的 track 还是爹妈自己那条（原来孩子中考的卡上写着「从今天起：做买卖。」）
## 这一关没换路也不写（same：服务器 results 的 was 和 track 一样）：成家、安家的卡上原来照样写「从今天起：坐办公室 · 组长。」，读着像成了家才当的组长
static func gate_track_line(kid_gate: bool, track_label: String, same := false) -> String:
	return "" if kid_gate or same or track_label == "" else "从今天起：%s。" % track_label


## 卡上的正文。家里安排的那几件两个人各看各的（server/src/treat.ts）：头等人家的看 text（你打了一个电话），另一个看 textTa（TA 打了一个电话）
static func body_text(ev: Dictionary, flags: Variant) -> String:
	var rich: bool = (flags is Array or flags is Dictionary) and "born_villa" in flags
	return str(ev.get("text", "")) if rich or not ev.has("textTa") else str(ev.textTa)


const LOST_MS := 5000
var _dealt: Dictionary = {}   ## 眼前这张卡是照哪份摆的，服务器没认我选的那项时照它重摆
var _lost_at := 0         ## 从什么时候起屏上没有这张卡了（on_world）


## 服务器回了一句「不行」。卡上要是正写着「你选了……」，可它那边我还空着，就是没认我选的那项：把选项摆回来。
## 不摆回来就两头都等着，谁也动不了（一个人过没有影子替你定，会一直停在这儿）。等一秒：回话和这句「不行」前后脚到
func on_refused() -> void:
	var picked := str(m.modal.get_meta("chosen", ""))
	var id := str(m.modal.get_meta("waiting_event", ""))
	if not m.modal.visible or picked == "" or id == "" or str(_dict(_dealt.get("event")).get("eventId", "")) != id:
		return
	await m.get_tree().create_timer(1.0).timeout
	var now: Variant = m.last_world.get("event")
	if not m.modal.visible or str(m.modal.get_meta("chosen", "")) != picked or str(m.modal.get_meta("waiting_event", "")) != id:
		return
	if now is Dictionary and str(now.get("eventId", "")) == id and not bool(_dict(now.get("chosen")).get(m.my_role, false)):
		on_event_started(_dealt)


## 兜底：服务器说这件事还等着我，屏上却什么也没有（卡被别的顶掉了），过几秒把它再摆一回。
## 正常走不到这儿；走到了，也不能让两个人就这么卡在一天里
func on_world(ev: Variant) -> void:
	if not ev is Dictionary or not ev.roles.has(m.my_role) or bool(ev.chosen.get(m.my_role, false)) \
			or str(_dict(_dealt.get("event")).get("eventId", "")) != str(ev.eventId) \
			or m.modal.visible or m.screen.visible or not m._held_event.is_empty() or m.drama.on or m.keeps.busy() or m.knocks.busy() or m.sealed.mode != "":
		_lost_at = 0
		return
	var now := Time.get_ticks_msec()
	if _lost_at == 0:
		_lost_at = now
	elif now - _lost_at > LOST_MS:
		_lost_at = 0
		on_event_started(_dealt)


func on_event_started(data: Dictionary) -> void:
	var pe: Dictionary = data.event
	if not pe.roles.has(m.my_role):
		# 开着弹窗（日结卡、自己的事件）时不说：那时提示条只能贴到顶上，正好盖住纸带；对门卡上看得见 TA 在忙
		if not m.aside.offer(data) and not m.modal.visible:
			m._toast("TA 那边好像遇到了一件事……")
		return
	# 手上还看着一张（收工页、结果、挑习惯……）：先压着，关了卡再弹（main.gd → _replay_held），别把没看完的那张盖掉
	# 只剩一条路的关口也一样：TA 选完就揭晓了，我这张还摆着没按（揭晓在后头压着），新来的事得排在揭晓后面
	if m.reading() or m.keeps.busy() or (m.modal.visible and m.modal.has_meta("gate_only") and str(m.modal.get_meta("waiting_event", "")) != str(pe.eventId)):
		m._held_event = data
		return
	# 家里的车把两个人接过来的（server/src/treat.ts）：车先到，再摆卡
	if m.lifts.fetched(data, on_event_started):
		return
	# 重场戏先演几句，演完再回到这儿摆卡（ui/drama_ui.gd）
	var lines := DramaUi.lines_for(data, m.my_role)
	if not lines.is_empty():
		var rest := data.duplicate()
		rest.erase("drama")
		m.duo.close()  # 断线重连先照快照把双人戏的台子搭上了：先收了，演完这几句再搭
		m.drama.play(str(pe.eventId), "before", lines, pe.roles, on_event_started.bind(rest))
		return
	m.WorkWords.fill(m.events_by_id, str(pe.eventId), pe.get("work"))
	var ev: Dictionary = m.events_by_id.get(pe.eventId, {})
	var mirror: bool = pe.kind == "mirror"
	if (pe.kind == "milestone" or (mirror and ev.has("cue"))) and m.world != null and m.world.stage3d != null:
		m.world.stage3d.cine.beat()   # 关口、走过去碰上的两个人的事：卡后头的街和天慢慢压过来
	_dealt = data
	if pe.kind == "milestone":
		_show_milestone(pe, ev, _dict(data.get("locks", pe.get("locks"))), _dict(data.get("pulls", pe.get("pulls"))), _dict(data.get("costs", pe.get("costs"))), _dict(data.get("hooks", pe.get("hooks"))), bool(data.get("tell", pe.get("tell", false))))
		return
	# 要两个人同时动手的事：不摆选项，摆台子（一人一头，数到三）
	if TandemUI.handles(pe, ev):
		m.tandem.show(pe, ev)
		return
	# 商量着来、一人半句、猜拳定：两边都开着口，有自己的一张卡
	if m.talk.handles(pe):
		m.talk.show(pe, ev)
		return
	# 双人戏：满屏的一场，演完了再说选什么。这张要是压了一会儿才摆（前头那几句没看完），那边可能已经替我演完了：
	# 照最新的 WORLD 看，演完了就直接摆选项，不然台子上一直写着「等 TA 看完……」
	var live: Dictionary = _dict(m.last_world.get("event"))
	var played: bool = str(live.get("eventId", "")) == str(pe.eventId) and _dict(live.get("duo")).get("over") != null
	if DuoUI.handles(pe) and not played:
		var stage_pe := pe.duplicate()
		stage_pe.locks = data.get("locks", pe.get("locks"))
		m.duo.show(stage_pe, ev)
		return
	# 选项有门槛：家里给不了的那条不摆出来，积蓄不够的灰着写差多少（服务器在 locks 里说）
	var my_locks: Dictionary = _dict(_dict(data.get("locks", pe.get("locks"))).get(m.my_role))
	var opts: Array = story_options(ev, my_locks)
	m._open_modal(m._options_width(opts.size()))
	m.modal.set_meta("waiting_event", pe.eventId)
	# 人像站在旁边：自己的事一个人站左边，默契的事两个人一左一右；选项一级级往下错开
	var stand: float = m._stand([[m.my_role, Tone.arrive(ev)], [m._other(), "glad" if bool(ev.get("treat", false)) else "hear"]] if mirror else [[m.my_role, Tone.arrive(ev)]])
	var stairs := opts.size() <= 4
	if stairs:
		m.modal_card.custom_minimum_size.x = minf(1120.0, stand if stand > 0.0 else 1120.0)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	m.modal_body.add_child(head)
	if ev.has("chapter"):
		var ch: Dictionary = _list_at(_dict(m.content.get("story")).get("chapters", []), int(ev.chapter) - 1)
		Kit.chip(head, "%s · %s" % [Hud.story_text({"chapter": ev.chapter})[0], str(ch.get("title", ""))], P.INK)
	if mirror:
		Kit.chip(head, "默契时刻 · 不要商量", P.role_color(m.my_role))
	head_when(head)
	var said := body_text(ev, _dict(_dict(m.life.get("persons")).get(m.my_role)).get("flags"))
	# 说的是从前做的一件：那张画、那本书摆在正文边上（pursuit/keepsake.gd）
	if not mirror and pe.get("piece") is Dictionary:
		m.Keepsake.beside(m.modal_body, str(ev.get("title", "")), TITLE_FS, said, pe.piece, int(m.world.age) if m.world != null else 0)
	else:
		Kit.title(m.modal_body, str(ev.get("title", "")), TITLE_FS)
		m._label(m.modal_body, said, P.FS_BODY + 2, P.INK)
	m._gap(m.modal_body, 4)
	# 选项：四条以内一级级往下错开，再多就并排
	var grid: Container = m._option_stairs(m.modal_body) if stairs else m._options(m.modal_body, opts.size())
	var add: Callable = m._stair if stairs else m._option
	for o in opts:
		var oid: String = o.id
		var otext: String = o.text
		if my_locks.has(oid):
			var b: Button = add.call(grid, "%s\n%s" % [otext, str(my_locks[oid])], func(): pass)
			b.disabled = true
		else:
			add.call(grid, otext, pick.bind(oid, otext, mirror)).set_meta("oid", oid)
	m._gap(m.modal_body, 4)
	m.aside.on_mine(pe)  # TA 指过哪一项（断线重连）


## 摆出来的选项：带标记门槛、又走不了的（不是给这户人家留的）不摆；只是钱不够的摆着，灰的。
## 自己写了 lock 那句的（「你不会水」，content/events/skills.yaml）也摆着、灰的：让人知道有这条路，差的是一样学得来的本事
static func story_options(ev: Dictionary, locks: Dictionary) -> Array:
	var out: Array = []
	for o in ev.get("options", []):
		var rq: Dictionary = o.get("requires", {}) if o.get("requires") is Dictionary else {}
		var by_flag: bool = not (rq.get("flags", []) as Array).is_empty() or not (rq.get("notFlags", []) as Array).is_empty()
		if locks.has(str(o.id)) and by_flag and str(o.get("lock", "")) == "":
			continue
		out.append(o)
	return out


static func _list_at(list: Variant, i: int) -> Dictionary:
	if list is Array and i >= 0 and i < list.size() and list[i] is Dictionary:
		return list[i]
	return {}


## 关口上摆出来的路：写了 hide 的（升迁关上别的行当的路）标记不对就不摆，锁着的理由正是它的 lock 那句；
## 只是分数、积蓄不够的照旧灰着摆出来。没写 hide 的路（接班、托关系）照旧灰着给人看见
static func milestone_options(ev: Dictionary, locks: Dictionary) -> Array:
	var out: Array = []
	for o in ev.get("options", []):
		if o.get("hide", false) and str(locks.get(str(o.id), "")) == str(o.get("lock", "这条路不是给你留的")):
			continue
		out.append(o)
	return out


## 人生关口：够不着的路是灰的，写着差多少；够得着的路上写着对门走不走得了。
## 这是整个游戏里最重的一次选择：分数是平时一天天攒的，路是自己挑的，可以为了对门走低的那条。
## costs：每条路要掏多少钱（服务器 lifeMilestoneCosts，旧服务器没有）。走得了的路上写一行「要花 …」
func _show_milestone(pe: Dictionary, ev: Dictionary, locks: Dictionary, pulls: Dictionary = {}, costs: Dictionary = {}, hooks: Dictionary = {}, hush := false) -> void:
	m._flush_era()  # 同一天来的年代大事先弹，盖在关口上面：先知道线为什么挪了，再选路
	var both: bool = pe.roles.has(m._other())
	var opts: Array = milestone_options(ev, _dict(locks.get(m.my_role)))
	m._open_modal(m._options_width(opts.size()))
	m.modal.set_meta("waiting_event", pe.eventId)
	# 只有一条路可走的人，服务器已经替他定了（lifeStartEvent 的 forced）：关口照样整张摆出来，够不着的几条差多少看得见，
	# 剩下那条自己按下去。原来直接写「你选了 坐在台下拍巴掌」：头一回玩的人连有这么一道关都不知道，就过去了。
	# 自己选过了又重连回来的（路不止一条），还是直接等对门
	var fixed: Variant = _dict(pe.get("choices")).get(m.my_role, pe.get("mine"))
	var only: bool = fixed != null and opts.all(func(o): return str(o.id) == str(fixed) or _dict(locks.get(m.my_role)).has(str(o.id)))
	if fixed != null and not only:
		pick_shown(str(fixed), option_text(pe.eventId, fixed), both)
		return
	if only:
		m.modal.set_meta("gate_only", true)  # 没按之前揭晓先压着（main.gd → _on_log_entries）
	_gate_seen = str(pe.eventId)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	m.modal_body.add_child(head)
	Kit.chip(head, "人生关口", P.INK)
	var sub: Label = m._label(head, ("分数只有自己看得见" if hush else "各选各的，可以商量") if both else "这一关只有你过", P.FS_LABEL, P.INK_MID)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	head_when(head)
	Kit.title(m.modal_body, str(ev.get("title", "")), TITLE_FS)
	m._label(m.modal_body, str(ev.get("text", "")), P.FS_BODY + 2, P.INK)
	var luck := float(_dict(pe.get("swing")).get(m.my_role, 0.0))
	var swing := int(round(luck * 10.0))
	if swing != 0:
		m._label(m.modal_body, "今天发挥得%s，%s %d 分。" % ["不错" if swing > 0 else "不大好", "多了" if swing > 0 else "少了", absi(swing)], 30, P.INK_SOFT)
	# 默契托住的分：已经算在上面的数里了，这里只是告诉他是谁托的
	var steady := int(round(float(_dict(pe.get("steady")).get(m.my_role, 0.0)) * 10.0))
	if steady > 0:
		m._label(m.modal_body, "知道%s就在外头等着，心里踏实，少丢了 %d 分。" % [str(m.names.get(m._other(), "TA")), steady], 30, P.INK_SOFT)
	m._gap(m.modal_body, 4)
	var my_locks: Dictionary = _dict(locks.get(m.my_role))
	var their_locks: Dictionary = _dict(locks.get(m._other()))
	var my_pulls: Dictionary = _dict(pulls.get(m.my_role))
	var their_pulls: Dictionary = _dict(pulls.get(m._other()))
	var my_costs: Dictionary = _dict(costs.get(m.my_role))
	var my_hooks: Dictionary = _dict(hooks.get(m.my_role))
	var their_name := str(m.names.get(m._other(), "TA"))
	# 拉一把（server/src/pull.ts）：差几分的路，对门有富余就拉得过去，要两个人都走这条
	if not my_pulls.is_empty() or not their_pulls.is_empty():
		m._label(m.modal_body, Pull.headline(my_pulls, their_pulls, their_name), 30, P.role_color(m._other() if not my_pulls.is_empty() else m.my_role))
	# 头一世的头一道关：卡上带一句这张卡怎么看（原先是浮在卡片顶上的小纸条，卡片一高就压住页眉）
	var first_say: String = m.guide.gate_note(str(pe.eventId), both) if m.guide != null else ""
	if first_say != "":
		var first := HBoxContainer.new()
		first.add_theme_constant_override("separation", 14)
		m.modal_body.add_child(first)
		var chip: Label = Kit.chip(first, "头一回", P.role_color(m.my_role), P.FS_CAPTION)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var said: Label = m._label(first, first_say, P.FS_LABEL, P.INK_MID)
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 几条路并排摆着：够不着的是灰的，写着差多少；够得着的下面写对门走不走得了
	var grid: GridContainer = m._options(m.modal_body, opts.size())
	var goals: Dictionary = _dict(m.last_world.get("goals"))
	var my_goal: Dictionary = _dict(goals.get(m.my_role))
	var their_goal: Dictionary = _dict(goals.get(m._other()))
	for o in opts:
		var oid: String = o.id
		var otext: String = o.text
		var gated: bool = o.has("min") or o.has("cost")
		var b: Button
		if my_locks.has(oid) and my_pulls.has(oid):
			b = m._option(grid, "%s\n%s" % [otext, Pull.mine(_dict(my_pulls[oid]), their_name)], _pick_path.bind(oid, otext, both))
		elif my_locks.has(oid):
			b = m._option(grid, "%s\n%s" % [otext, str(my_locks[oid])], func(): pass)
			b.disabled = true
		else:
			var note := cost_line(float(my_costs.get(oid, 0.0))) + hook_line(str(my_hooks.get(oid, "")))
			if their_pulls.has(oid):
				note += "\n" + Pull.theirs(_dict(their_pulls[oid]), their_name)
			elif both and gated and not hush:  # 一会儿要亲口说的，TA 够不够得着先不告诉你
				note += ("\n%s 够不着这条" if their_locks.has(oid) else "\n%s 也走得了") % their_name
			b = m._option(grid, otext + note, _pick_only.bind(otext, both) if only else _pick_path.bind(oid, otext, both))
		_path_ruler(b, my_goal, their_goal, pe, oid, my_locks.has(oid), their_locks.has(oid), opts.size() > 6, hush)
	m._gap(m.modal_body, 4)


## 揭晓卡：自己走的那条路底下那句花了多少（对门花了多少不写，那是 TA 的存折）。late 里的等分数数完才露出来
func _paid_row(box: Container, res: Dictionary, role: String, late: Array) -> void:
	var said := paid_line(res) if role == m.my_role else ""
	if said == "":
		return
	var l: Label = m._label(box, said, P.FS_LABEL, P.INK_MID)
	if not late.is_empty():
		l.modulate.a = 0.0
		late.append(l)


## 路票上要花的钱那一行（走得了的路才写；锁着的路锁上那句自己带数）。不花钱是空的
static func cost_line(cost: float) -> String:
	return "\n要花 %s" % Money.text(cost) if cost >= 0.5 else ""


## 走这条路会破掉一个拉过的钩（服务器 promiseWarns）：提一句，不拦
static func hook_line(title: String) -> String:
	return "\n破了拉过的钩：%s" % title if title != "" else ""


## 揭晓卡上自己那条路底下：这一关掏了多少、掏完还剩多少。没花钱是空的；by_year 成年以后按年写（Money.grown）
static func paid_line(res: Dictionary, by_year := Money.grown) -> String:
	var paid := float(res.get("paid", 0.0))
	if paid < 0.5:
		return ""
	var left := float(res.get("left", -1.0))
	if left < 0.0:
		return "花了 %s。" % Money.text(paid, by_year)
	if left < 0.5:
		return "花了 %s，%s一分不剩。" % [Money.text(paid, by_year), "存折上" if by_year else "兜里"]
	return "花了 %s，%s还剩 %s。" % [Money.text(paid, by_year), "存折上" if by_year else "兜里", Money.text(left, by_year)]


## 弹窗头一行最右边：这是哪一天（「7 岁 · 立夏」），像日记本页眉
func head_when(head: HBoxContainer) -> void:
	var when := str(m.hud.time_label) if m.hud != null else ""
	var room := Control.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(room)
	if when != "":
		var l: Label = m._label(head, when, P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_RIGHT)
		l.size_flags_horizontal = Control.SIZE_SHRINK_END
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_OFF


## 路票底下垫一把小尺：这条路的线、我到哪了、对门到哪了（只有带分数线的路才有）。
## 尺上的点要和锁上那句话对得上：服务器锁路时用的是「本事 + 今天的发挥」（lifeOptionLock），
## lifeGoal 的 have 不带发挥，这里补上 swing；再以锁为准夹一下：锁着的点不过旗，没锁的点不落在旗前。
## compact：路多（超过 6 条）时票不另加高，尺子压进票底下一窄条，只给字让出这一条
func _path_ruler(b: Button, my_goal: Dictionary, their_goal: Dictionary, pe: Dictionary, option_id: String,
		locked: bool, their_locked: bool, compact: bool, hush := false) -> void:
	var event_id := str(pe.get("eventId", ""))
	if str(my_goal.get("id", "")) != event_id:
		return
	var line: Dictionary = {}
	for l in my_goal.get("lines", []):
		if l is Dictionary and str(l.get("id", "")) == option_id:
			line = l.duplicate()
	if line.is_empty() or float(line.get("need", 0)) <= 0.0 or str(line.get("unit", "分")) != "分":
		return
	var swing: Dictionary = _dict(pe.get("swing"))
	if str(line.get("by", "")).contains("亲近"):  # 看亲近原数的线不算发挥（sim.ts lifeScoreRaw）
		swing = {}
	line["have"] = path_have(float(line.get("have", 0)), float(swing.get(m.my_role, 0.0)), float(line.need), locked)
	var theirs := GoalPanel.their_have(their_goal if str(their_goal.get("id", "")) == event_id and not hush else null, option_id)
	if theirs >= 0.0:
		theirs = path_have(theirs, float(swing.get(m._other(), 0.0)), float(line.need), their_locked)
	var r := PathRuler.new(line, theirs, P.role_color(m.my_role), P.role_color(m._other()), b.disabled)
	r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	r.offset_left = 34
	r.offset_right = -30
	r.offset_top = -34 if compact else -46
	r.offset_bottom = -6 if compact else -14
	b.add_child(r)
	if not compact:
		b.custom_minimum_size.y = 168
	var lift := 12.0 if compact else 20.0
	for c in b.get_children():  # 甲乙丙那个圈和字都往上挪，别落在尺子上
		if c != r and c is Control:
			c.offset_bottom -= lift * 2.0
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		if sb != null:
			sb.content_margin_bottom = 34.0 if compact else 52.0


## 路票尺子上的点：本事加今天的发挥（swing 是属性单位，×10 是分），再以锁为准
## 锁着又不够线：是分数锁，最多画到旗前一格。锁着但分数够：锁的是标记、家底或花销，照实画在旗后，让锁上那句话去解释。
## 没锁：分数一定够，往上夹到线（差得多了说明 line 和锁算的不是一个数，报一声）。
static func path_have(have: float, swing: float, need: float, locked: bool) -> float:
	var v := have + swing * 10.0
	if locked:
		return v if v >= need else minf(v, need - 1.0)
	if v < need - 3.0:
		push_warning("路票尺子：没锁的路 %.1f 分，线是 %.1f 分，和锁对不上" % [v, need])
	return maxf(v, need)


## 关口上选路。waiting：对门也过这一关，选完要等 TA
func _pick_path(option_id: String, option_text: String, waiting: bool) -> void:
	m.modal.set_meta("chosen", option_id)  # 断线的时候选的，连回来再送一遍（main.gd → _resume_event）
	m.net.choose(option_id)
	pick_shown(option_id, option_text, waiting)


## 只剩一条路的那一下：服务器早记下了，不用再发。揭晓要是已经压在后头，合上卡就轮到它
func _pick_only(option_text: String, waiting: bool) -> void:
	m.modal.remove_meta("gate_only")
	if m._held_logs.is_empty():
		pick_shown("", option_text, waiting)
	else:
		m._close_modal()


func pick(option_id: String, option_text: String, mirror: bool) -> void:
	if m.knocks.by_hand(str(m.modal.get_meta("waiting_event", "")), option_id):
		m.knocks.hand_over(option_text, _send_pick.bind(option_id, option_text, mirror))
	else:
		_send_pick(option_id, option_text, mirror)


func _send_pick(option_id: String, option_text: String, mirror: bool) -> void:
	m.modal.set_meta("chosen", option_id)  # 断线的时候选的，连回来再送一遍（main.gd → _resume_event）
	m.net.choose(option_id)
	pick_shown(option_id, option_text, mirror)


func pick_shown(_option_id: String, option_text: String, mirror: bool) -> void:
	var vain := vain_line(str(m.modal.get_meta("waiting_event", ""))) != ""
	m._clear(m.modal_body)
	m.modal_card.custom_minimum_size.x = m.MODAL_WIDTH
	m.modal_who.react(m.my_role, "pick")      # 旁边那个人吸口气，点一下头
	m._label(m.modal_body, "你选了", 32, P.INK_SOFT)
	m._label(m.modal_body, option_text, 48, P.role_color(m.my_role))
	if vain:
		m.modal_center.offset_left = 0.0  # 卡回到正中，摆成两个人的样子：右边是 TA 一直站的地方，空着
	if mirror or vain:
		Kit.rule(m.modal_body, Color(P.INK, 0.25))
		var s: Label = m._status(m.modal_body)
		s.text = "TA 还在想……"


const VAIN_WAIT := 4.2    ## 「TA 还在想……」挂多久。平常影子两三秒就选完了，过了这个数就知道不对了
const VAIN_FADE := 1.4
const VAIN_SAY := 2.6

## TA 不在了，头一个早上：选完照旧等 TA 选，等不来，说这一句（content/drama.yaml 的 wait）。别的事是空的
func vain_line(event_id: String) -> String:
	return str(_dict(_dict(_dict(m.content.get("drama")).get("list")).get(event_id)).get("wait", ""))


## 自己这件事的结果到了，可卡上那句「TA 还在想……」还挂着：让它挂着，慢慢淡掉，再接着演。
## 只有眼前这张卡是我刚按过的才等；影子替我选的、断线回来的，直接看结果
func _wait_in_vain(e: Dictionary) -> bool:
	var id := str(_dict(e.get("events")).get(m.my_role, ""))
	var say := vain_line(id)
	if say == "" or not m.modal.visible or str(m.modal.get_meta("waiting_event", "")) != id or str(m.modal.get_meta("chosen", "")) == "":
		return false
	var s := m.modal_body.find_child("Status", true, false) as Label
	if s == null:
		return false
	m.settled()  # 从这会儿起来的事都排在后头
	var tw := s.create_tween()  # 卡要是换了，这一行没了，它也跟着停
	tw.tween_interval(VAIN_WAIT)
	tw.tween_property(s, "modulate:a", 0.0, VAIN_FADE)
	tw.tween_callback(func(): s.text = say)
	tw.tween_property(s, "modulate:a", 1.0, 0.8)
	tw.tween_interval(VAIN_SAY)
	tw.tween_callback(show_result.bind(e))
	return true


func option_text(event_id: Variant, option_id: Variant) -> String:
	if event_id == null or option_id == null:
		return ""
	var ev: Dictionary = m.events_by_id.get(event_id, {})
	for o in ev.get("options", []):
		if o.id == option_id:
			return str(o.text)
	return str(option_id)


## 一件事里上的课（长卷条目的 learn[role] = [{ l, n, t }]）说成一行：「练字 3/5 · 算报了名，剩下的自己去上」。没有就是空串
static func learn_note(notes: Variant) -> String:
	if not notes is Array:
		return ""
	var parts: Array[String] = []
	for it in notes:
		if it is Dictionary and str(it.get("l", "")) != "":
			parts.append("%s %s/%d" % [str(it.l), str(it.get("n", 0)).trim_suffix(".0"), int(it.get("t", 0))])
	if parts.is_empty():
		return ""
	return "　".join(parts) + " · 算报了名，剩下的自己去上"


## 一件事结了：镜像揭晓 / 关口揭晓 / 自己那件的检定结果，TA 的就一行字带过
func show_result(e: Dictionary) -> void:
	if _wait_in_vain(e):
		return
	if e.get("hush") == true:
		m.tells.begin(e)  # 结果还压着：先看自己的，再亲口去说（duet/tell_ui.gd）
		return
	# 重场戏：选完再演几句，演完才是结果卡
	var lines := DramaUi.lines_for(e, m.my_role)
	if not lines.is_empty() and e.events.get(m.my_role) != null:
		var rest := e.duplicate()
		rest.erase("drama")
		m.drama.play(str(e.events[m.my_role]), "after", lines, ["qing", "mei"].filter(func(r): return e.events.get(r) != null), show_result.bind(rest))
		return
	match str(e.kind):
		"wish":
			show_wish(e)
		"promise":
			m.promises.show_entry(e)
		"habit":
			m.habits.show_entry(e)
		"mirror":
			show_mirror_result(e)
		"milestone":
			_show_milestone_result(e)
		"solo":
			if e.events[m.my_role] != null:
				m._close_modal()
				var mine: Variant = e.get("checks", {}).get(m.my_role)
				# 学到的本事和日常变化共用一行，避免两条提示前后覆盖。
				var line := learn_note(_dict(e.get("learn")).get(m.my_role))
				if mine != null:
					_show_check_result(e, mine)
				elif str(e.get("text", "")) != "":
					_show_after(e)
				else:
					var changed := AfterCard.line(AfterCard.mine(e, m.my_role))
					if changed != "":
						line = changed if line == "" else line + "　" + changed
				if line != "":
					m._toast(line)
			elif not lines.is_empty():  # 我这头看见的那一句（content/drama.yaml 的 other）
				m._toast(str(lines[0].t))
			elif Near.known(m.life):  # 还不认识的人遇到了什么，不知道
				var other: String = m._other()
				var ev: Dictionary = m.events_by_id.get(e.events[other], {})
				# TA 的选项里写的「对门」「TA」说的是我
				var picked: String = str(option_text(e.events[other], e.choices[other])).replace("对门", "你").replace("TA", "你")
				m._toast("TA 遇到了「%s」，选了：%s" % [str(ev.get("title", "")), picked])


## 两个人的结果卡（关口揭晓、默契结算、一二三）：一左一右站着两个人，字在中间。返回往里添字的那一栏。
## outcome、knew 是那两个圆怎么停（duet/resonance.gd）；站不了人的（平面画面、扛不住 3D）：两个圆在左，字在右。
## small：站着人的时候两个圆缩到多大，摆在卡片顶上；0 是不摆（关口揭晓的字多，摆不下）
func open_pair(outcome: Variant, knew: Variant = null, pose := "idle", small := 0.5) -> VBoxContainer:
	var box: VBoxContainer = m.modal_body
	if Cutin.ok():
		m._open_modal(REVEAL_W)
		m._stand([[m.my_role, pose], [m._other(), pose]])
		m.snaps.pair()
		if small > 0.0:
			box.add_child(Resonance.new(outcome, knew, small))
	else:
		m._open_modal(m.MODAL_WIDE - 160.0)
		var cols: Array = m._columns(box, 0.62, 1.0, 56)
		(cols[0] as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		cols[0].add_child(Resonance.new(outcome, knew))
		box = cols[1]
		box.add_theme_constant_override("separation", 20)
	return box


## 还压着的那一条（只有我自己的结果），底下挑怎么跟 TA 说（duet/tell_ui.gd 叫）
func show_result_card(e: Dictionary) -> void:
	_show_milestone_result(e)


## 关口揭晓：每个人考了多少、走上了哪条路；两个人都过这一关时，同路是两个圆叠住，分开走是各在一边
func _show_milestone_result(e: Dictionary) -> void:
	var results: Dictionary = _dict(e.get("results"))
	if not results.has(m.my_role):
		var theirs: Dictionary = _dict(results.get(m._other()))
		if not theirs.is_empty():
			m._toast("%s 过了一关：%s" % [m._role_text(m._other()), option_text(e.events[m._other()], theirs.get("option"))])
		return
	var ev: Dictionary = m.events_by_id.get(e.events[m.my_role], {})
	var both := results.size() == 2
	var same: bool = e.get("resonance") == true  # 一个人过的关是 null
	var hush: bool = e.get("hush") == true
	var has_line := false
	for o in ev.get("options", []):
		if o.has("min") and e.get("told") == null:  # 亲口说过了的，分已经看过了，不再从头数一遍
			has_line = true
	# 只有一条路、也没有成绩可说的关（上小学、退休）：不弹卡，一行字带过
	if ev.get("options", []).size() <= 1:
		m._close_modal()
		m._toast("%s：%s" % [str(ev.get("title", "")), option_text(e.events[m.my_role], results[m.my_role].get("option"))])
		return
	var box: VBoxContainer = m.modal_body
	var stood := false
	if both:
		box = open_pair(same, null, "await" if has_line else Tone.pair("res" if same else "miss"), 0.0)
		stood = Cutin.ok()
	else:
		m._open_modal()
		stood = m._stand([[m.my_role, "await" if has_line else "pick"]]) > 0.0
	m._keep_result()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	# 两个人都只剩一条路的关，服务器不等人选，当场就揭晓；收工卡看久了，那张选路的卡也会被跳过去。没见过那张卡的，先说清是什么事
	if _gate_seen != str(ev.get("id", "")) and str(ev.get("text", "")) != "" and e.get("told") == null:
		m._label(box, str(ev.text), P.FS_LABEL, P.INK_MID)
	_gate_seen = ""
	var kid_gate := ev.has("kidAge")  # 孩子的关口（kid_gates.yaml）：分是孩子的，路是爹妈替孩子选的
	Kit.chip(head, "只有你看得见" if hush else ("同路" if same else "各走各的") if both else ("孩子的关口" if kid_gate else "人生关口"), P.OVERLAP if same else P.INK)
	var when: Label = m._label(head, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 揭晓：两个人的分同时往上数（ui/reveal.gd），数完了才露出各自走了哪条路、这一关的那句话
	var late: Array = []
	var reveals: Array = []
	var audio: Node = m.get_node_or_null("Audio")
	var width: float = REVEAL_W - 110.0 if both and Cutin.ok() else (740.0 if both else m.MODAL_WIDTH - 110.0)
	for r in [m.my_role, m._other()]:
		if not results.has(r):
			continue
		var res: Dictionary = results[r]
		var mark := "（影子）" if e.get("shadow", []).has(r) else ""
		var name := str(m.names.get(r, P.ROLE_NAME[r]))
		var pick_text := option_text(e.events[r], res.get("option")) + mark
		if has_line and bool(res.get("scored", true)):
			var rv := Reveal.new()
			rv.who = name
			if kid_gate:
				var kid_name := str(m._kid_of(r).get("name", ""))
				rv.who = "%s · %s" % [name, kid_name] if kid_name != "" else "%s 家的孩子" % name
			rv.color = P.role_color(r)
			rv.score = int(res.get("score", 0))
			rv.unit = str(res.get("unit", "分"))
			rv.line = int(res.get("line", -1)) if res.get("line") != null else -1
			rv.luck = int(res.get("luck", 0))
			rv.steady = int(res.get("steady", 0))
			var pulled: Dictionary = _dict(_dict(_dict(e.get("gate")).get("pull")).get(r))  # 对门拉了一把（pull.ts）
			if not pulled.is_empty() and str(pulled.get("unit", rv.unit)) == rv.unit:  # 尺子上只画同一个单位的（塞钱交学费的那种在 gate.pay，不画）
				var by := str(pulled.get("by", m._other()))
				rv.pull = int(pulled.get("gap", 0))
				rv.pull_color = P.role_color(by)
				rv.pull_who = str(m.names.get(by, "TA"))
			rv.grade = str(res.grade) if res.get("grade") != null else ""
			rv.rank = Juice.rank_of(m.events_by_id.get(e.events[r], ev), rv.grade)
			if rv.rank != "":
				rv.grade = ""  # 名次另砸横章，方印只写「过线」
			var miss: Dictionary = _dict(res.get("near"))  # 差一点：和结局页「差一点」、锁上那句同一个数（atlas.ts → atlasMilestoneNear）
			if not miss.is_empty():
				miss = miss.duplicate()
				miss["text"] = option_text(e.events[r], miss.get("option"))
				rv.miss = miss
			rv.delay = 0.45
			rv.custom_minimum_size.x = width
			if audio != null:
				rv.sound = audio.reveal_cue if r == m.my_role and audio.has_method("reveal_cue") else audio.cue
			if stood:  # 数的时候攥着手等；过了线乐一下（压着线过的先松一口气），有线没过就塌下去；没有线的路笑一笑
				var lined := rv.line >= 0
				var gap := rv.score - rv.line if lined and rv.unit == "分" else 99
				rv.finished.connect(func(ok: bool):
					if is_instance_valid(m.modal_who):
						m.modal_who.react(r, Tone.gate(ok, gap) if ok or lined else "good"))
			box.add_child(rv)
			reveals.append(rv)
			var pick: Label = m._label(box, "→ " + pick_text, 34, P.INK)
			pick.modulate.a = 0.0
			late.append(pick)
			_paid_row(box, res, r, late)
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 18)
			box.add_child(row)
			Kit.chip(row, name, P.role_color(r), 30)
			var pick: Label = m._label(row, pick_text, 38, P.INK)
			pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_paid_row(box, res, r, [])
			if stood and has_line:
				m.modal_who.react(r, "pick")
			# 走的是不看分的路，也说一声离哪条最近：平时攒的分差了多少，下一道关心里有数
			var short: Dictionary = _dict(res.get("near"))
			if r == m.my_role and not short.is_empty() and not str(short.get("option")).begins_with("grade:"):
				m._label(box, near_line(short, option_text(e.events[r], short.get("option"))), P.FS_LABEL, P.INK_MID)
	var track_label := ""
	for tr in m.content.get("tracks", []):
		if tr.id == results[m.my_role].get("track"):
			track_label = str(tr.label)
	if str(e.get("text", "")) != "":
		var rule := Kit.rule(box, Color(P.INK, 0.25))
		var said: Label = m._label(box, str(e.text), 38 if both else 44, P.OVERLAP if same else P.INK)
		if not reveals.is_empty():
			for c in [rule, said]:
				if c is CanvasItem:
					c.modulate.a = 0.0
					late.append(c)
	# 关口上两个人之间的那几句：谁拉了谁、没拉上、走散了又走到一块儿（pull.ts 的 entry.gate.lines）
	for gl in _dict(e.get("gate")).get("lines", []):
		if not gl is Dictionary:
			continue
		var who := str(gl.get("role", ""))
		var said2: Label = m._label(box, str(gl.get("text", "")), 34, P.role_color(who) if who != "" else P.OVERLAP)
		if not reveals.is_empty():
			said2.modulate.a = 0.0
			late.append(said2)
	var mine_res: Dictionary = _dict(results.get(m.my_role))
	var track_line := gate_track_line(kid_gate, track_label, mine_res.has("was") and str(mine_res.was) == str(mine_res.get("track", "")))
	if track_line != "":
		var from: Label = m._label(box, track_line, 30, P.INK_SOFT)
		if not reveals.is_empty():
			from.modulate.a = 0.0
			late.append(from)
	if hush:
		for c: CanvasItem in m.tells.ask_row(box):
			if not reveals.is_empty():
				c.modulate.a = 0.0
				late.append(c)
	else:
		m._pin(m._primary(box, "往下过", m._close_modal))
	m._gap(m.modal_body, 4)
	if reveals.is_empty():
		return
	var left := [reveals.size()]
	var any_pass := [false]
	for rv in reveals:
		rv.finished.connect(func(ok: bool):
			any_pass[0] = any_pass[0] or ok
			left[0] -= 1
			if left[0] > 0:
				return
			# 都数完了：卡片震一下（盖了印的话），露出走的路和那句话
			if any_pass[0]:
				_shake_card()
			var tw: Tween = m.create_tween()
			tw.tween_interval(0.35)
			for i in late.size():
				var c: CanvasItem = late[i]
				if is_instance_valid(c):
					tw.tween_property(c, "modulate:a", 1.0, 0.22)
		)


## 走了不看分的路，离得最近的那条差多少（服务器 results.near，和结局页「差一点」同一个数）
static func near_line(near: Dictionary, path: String) -> String:
	return "离「%s」就差 %s。" % [path, Money.amount(int(near.get("need", 0)) - int(near.get("have", 0)), str(near.get("unit", "分")))]


## 盖印的那一下：弹窗卡片跟着震一下
func _shake_card() -> void:
	var base: Vector2 = m.modal_card.position
	var tw: Tween = m.create_tween()
	for i in 5:
		var k := 1.0 - i / 5.0
		tw.tween_property(m.modal_card, "position", base + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 9.0 * k, 0.03)
	tw.tween_property(m.modal_card, "position", base, 0.04)


## 默契事件的结算卡：共鸣 / 搭上了 / 错位（画在 duet_ui.gd 里）
func show_mirror_result(e: Dictionary) -> void:
	# 要动手的事：台子上先演完那一下（东西起来 / 歪在那儿），再翻结算卡
	if e.get("tandem") is Dictionary:
		m.tandem.finish(e, m.tandem.show_result.bind(e))
		return
	if e.get("duo") is Dictionary and not e.duo.has("line"):
		m.duo.finish(e, m.duo.show_result.bind(e))
		return
	if e.get("talk") is Dictionary:
		m.talk.show_result(e)
		return
	m.duet.show_result(e)


func check_verdict(c: Dictionary) -> String:
	var how := "没成"
	if bool(c.get("ok", false)):
		how = "搭把手，成了" if bool(c.get("help", false)) else "成了"
	return "%s · %s" % [str(STAT_TEXT.get(str(c.get("stat", "")), "")), how]


## 各自的事里挂着检定的选项：选完弹一张小卡，说成没成
func _show_check_result(e: Dictionary, c: Dictionary) -> void:
	m._open_modal()
	m._stand([[m.my_role, "yes" if bool(c.get("ok", false)) else "bad"]])
	m._keep_result()
	var ev: Dictionary = m.events_by_id.get(e.events[m.my_role], {})
	var ok := bool(c.get("ok", false))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	m.modal_body.add_child(head)
	Kit.chip(head, check_verdict(c), P.role_color(m.my_role) if ok else P.INK_SOFT)
	var when: Label = m._label(head, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.rule(m.modal_body, Color(P.INK, 0.25))
	m._label(m.modal_body, str(c.get("text", "")), 44, P.INK)
	AfterCard.add_tags(m.modal_body, AfterCard.mine(e, m.my_role), m.my_role)
	m._gap(m.modal_body, 4)
	m._primary(m.modal_body, "嗯", m._close_modal)
	m.modal.set_meta("turns", true)  # 照着心思过的时候，看够了自己翻（ui/focus_ui.gd）


## 各自的事选完：选了什么、发生了什么、身上变了什么（ui/after_card.gd）
## 心愿的卡：六十岁那天早上发的那几桩，或者了了一桩（wish_card.gd）
func show_wish(e: Dictionary) -> void:
	m._open_modal()
	m._stand([[m.my_role, "yes" if WishCard.is_done(e) else "so"]])
	m._keep_result()
	WishCard.build(m.modal_body, e, m.my_role, str(m.names.get(m._other(), "TA")))
	m._gap(m.modal_body, 4)
	m._primary(m.modal_body, "嗯", m._close_modal)


func _show_after(e: Dictionary) -> void:
	m._open_modal()
	m._stand([[m.my_role, Tone.after(AfterCard.mine(e, m.my_role), str(e.get("text", "")))]])
	m._keep_result()
	var ev: Dictionary = m.events_by_id.get(e.events[m.my_role], {})
	AfterCard.build(m.modal_body, e, m.my_role, str(ev.get("title", "")), option_text(e.events[m.my_role], e.choices[m.my_role]), m.natures.of_choice(ev, e.choices[m.my_role]), str(m.names.get(m.my_role, "")))
	m._gap(m.modal_body, 4)
	m._primary(m.modal_body, "嗯", m._close_modal)
	m.modal.set_meta("turns", true)  # 照着心思过的时候，看够了自己翻（ui/focus_ui.gd）
