extends RefCounted
## 关键时刻的表演：事情来了、挑好了、考上了、落榜了、对上眼了、错过了、送别。人像（portrait_stage.gd）和街上（actor.gd 的 play_emote）都演这几出。
## 一出戏是一串「拍子」（beat），不是一个表情摆到底：
##   先愣住（freeze，眼睛先睁大，身上一动不动，等那句话进到心里）→ 预备（吸一口气）→ 反应 → 停住 → 收住（擦一把、硬撑着笑一下、低头看自己的手）
## 心里转过弯来，身子才动（docs/MOTION.md「关键时刻」）。小满往里收，阿蘅往外放；姿势都从本人的站姿上长出来（acting3d 的 _from），五个岁数各不一样。
## 坐标、镜像和 acting3d.gd 一样：按脸朝右写，朝右那边是对话的卡片，朝左（look 的 x 负数）是镜头

## rows 时间表，名字前头带 % 的是这里的姿势；loop 演完以后在这两个时刻之间来回（两头得是同一个姿势），没有就停在最后一个姿势上；
## who 只有这个人这么演
const SHOW := {
	# 事情来了：抬眼、凑过去看、琢磨
	"hear": {"rows": [[0.10, 0.16, "%notice", "snap"], [0.80, 0.45, "%lean", "ease"], [2.60, 0.55, "%mull", "back"], [6.60, 0.60, "%mull_up", "ease"], [9.40, 0.50, "%lean", "ease"], [12.0, 0.55, "%mull", "ease"]], "loop": [3.6, 13.4]},
	# 不是好事：肩膀先提起来，手找个地方抓着，眼睛躲开又回来
	"worry": {"rows": [[0.10, 0.14, "%notice", "snap"], [0.70, 0.40, "%guard", "ease"], [3.60, 0.60, "%guard_off", "ease"], [6.40, 0.45, "%guard", "ease"]], "loop": [1.6, 7.9]},
	# 小孩攥着衣角：两只手揪在肚子前头，头埋下去，隔一会儿抬起眼睛看看
	"clutch": {"rows": [[0.0, 0.0, "%clutch", "ease"], [2.20, 0.35, "%clutch_up", "ease"], [4.40, 0.50, "%clutch", "ease"]], "loop": [0.6, 6.4]},
	# 好事：眼睛一亮
	"glad": {"rows": [[0.08, 0.14, "%notice", "snap"], [0.55, 0.30, "%bright", "back"], [4.20, 0.50, "%lean_glad", "ease"], [7.60, 0.40, "%bright", "ease"]], "loop": [1.5, 9.0]},
	# 挑好了：吸口气，点一下头，定住
	"pick": {"rows": [[0.0, 0.22, "%breathe", "ease"], [0.26, 0.14, "%nod", "snap"], [0.50, 0.35, "%firm", "back"]]},
	# 考上了、成了：愣住，不敢信，再炸开；最后自己抹一把
	"win": {"rows": [[0.0, 0.10, "%stun", "snap"], [0.80, 0.16, "%win_in", "in"], [0.98, 0.18, "%win", "back"], [3.10, 0.50, "%wipe", "ease"], [4.90, 0.50, "%beam", "ease"]]},
	# 平常事成了：攥一下拳头就乐
	"yes": {"rows": [[0.0, 0.08, "%stun", "snap"], [0.32, 0.14, "%win_in", "in"], [0.46, 0.18, "%win", "back"], [2.10, 0.50, "%beam", "ease"]]},
	# 分数正往上数：气提着，手攥着，眼睛不敢离开
	"await": {"rows": [[0.0, 0.30, "%tense", "ease"], [2.4, 0.40, "%tense_shut", "ease"], [3.4, 0.25, "%tense", "snap"]], "loop": [0.6, 4.4]},
	# 压着线过的：先是一口长气，整个人松下来，才笑
	"relief": {"rows": [[0.0, 0.10, "%stun", "snap"], [0.90, 0.85, "%exhale", "ease"], [2.90, 0.45, "%beam", "back"]]},
	# 平常的好事
	"good": {"rows": [[0.0, 0.20, "%light", "ease"], [0.35, 0.35, "%soft", "back"]]},
	# 说不上好坏：眼睛落下去想一想，轻轻点一下头
	"so": {"rows": [[0.0, 0.35, "%down", "ease"], [1.10, 0.30, "%soft_small", "ease"]]},
	# 不顺：抽一下、叹口气、把脸别开
	"bad": {"rows": [[0.0, 0.12, "%wince", "snap"], [0.45, 0.40, "%sigh", "ease"], [0.95, 0.60, "%aside", "ease"], [4.80, 0.60, "%aside_up", "ease"]]},
	# 落榜、没成的大事：愣住，一寸一寸塌下去，捂一下眼睛，再抬起头硬撑着笑
	"fail": {"rows": [[0.0, 0.10, "%stun", "snap"], [0.95, 1.10, "%sink", "ease"], [2.90, 0.50, "%cover", "ease"], [5.60, 0.70, "%brave", "ease"], [9.20, 0.80, "%sink", "ease"], [12.4, 0.70, "%brave", "ease"]], "loop": [6.6, 13.4]},
	# 想到一块儿去了：先是一惊，扭头去看那个人，笑就漫上来
	"warm": {"rows": [[0.0, 0.12, "%notice", "snap"], [0.50, 0.32, "%turn", "ease"], [1.10, 0.45, "%warm", "back"]]},
	# 没对上：看过去，对不上，眼睛先落下来，手也不知道往哪放
	"miss": {"rows": [[0.0, 0.12, "%notice", "snap"], [0.50, 0.32, "%turn", "ease"], [1.40, 0.55, "%apart", "ease"], [5.0, 0.55, "%apart_peek", "ease"], [6.2, 0.50, "%apart", "ease"]], "loop": [2.4, 7.4]},
	# 走的那个人回头招招手，手收回来按在心口，笑着
	"farewell": {"rows": [[0.30, 0.50, "%bye", "back"], [3.80, 0.80, "%thanks", "ease"], [8.0, 0.60, "%bye", "ease"]], "loop": [1.4, 9.0]},
	# 送别：站着不动，慢慢低下头，手按在胸口上；抬头看远处，把那口气咽下去
	"grief": {"rows": [[0.0, 0.40, "%hush", "ease"], [1.60, 1.20, "%grief", "ease"], [6.0, 1.0, "%grief_up", "ease"], [10.0, 1.0, "%grief", "ease"]], "loop": [3.2, 11.6]},
}
## 掉眼泪的那几出：第几秒开始眼眶湿、湿到几分
const TEARS := {"farewell": [3.2, 0.45], "win": [3.0, 0.55], "fail": [1.9, 1.0], "grief": [2.4, 1.0]}

var a: RefCounted
var f: Node3D


func _init(actor: RefCounted) -> void:
	a = actor
	f = a.f


static func has(what: String) -> bool:
	return SHOW.has(what)


## 演到第 t 秒
func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	var s: Dictionary = SHOW[what]
	var u := t
	if s.has("loop") and u > s.loop[1]:
		u = float(s.loop[0]) + fmod(u - float(s.loop[0]), float(s.loop[1]) - float(s.loop[0]))
	var rows: Array = [[0.0, 0.0, a.deck.base(), "ease"]]
	rows.append_array(s.rows)
	a.perform(p, rows, u, dir)
	if TEARS.has(what):
		p.tear = TEARS[what][1] * smoothstep(0.0, 1.2, t - float(TEARS[what][0]))
	call("_do_" + what if has_method("_do_" + what) else "_do_any", p, u, t, dir)


func key(name: String) -> Dictionary:
	var own := "_%s_%s" % [f.role, name]
	return call(own if has_method(own) else "_" + name)


func _of(change: Dictionary) -> Dictionary:
	return a._from(a.deck.home(), change)


func _on(name: String, change: Dictionary) -> Dictionary:
	return a._from("%" + name, change)


func _girl() -> bool:
	return f.role == "mei"


func _arm(on: String, at: Vector3, fd: Vector3, pn: Vector3, pl: Vector3, point := "palm", grip := "relax") -> Dictionary:
	return {"on": on, "at": at, "fd": fd, "pn": pn, "pl": pl, "point": point, "grip": grip}


# ======================================================================
# 手放的几个地方
# ======================================================================

## 捂着嘴（两只手叠着，指尖朝上）
func _to_mouth(out := 0.10, y := -1.00) -> Dictionary:
	return _arm("head", Vector3(out, y, 1.46), Vector3(-0.62, 0.78, 0.0), Vector3(-0.15, 0.1, -1.0), Vector3(0.75, -1.0, 0.1), "palm", "drape")


## 摸着下巴
func _to_chin() -> Dictionary:
	return _arm("head", Vector3(0.16, -1.24, 1.12), Vector3(-0.52, 0.84, 0.05), Vector3(-0.35, 0.1, -0.95), Vector3(0.65, -1.0, 0.1), "tips", "cup")


## 按着眼睛（手掌根抵着额头，指头盖住两只眼）
func _to_eyes() -> Dictionary:
	return _arm("head", Vector3(0.36, 0.06, 1.26), Vector3(-0.80, 0.58, -0.05), Vector3(-0.10, 0.0, -1.0), Vector3(0.85, -0.85, 0.15), "palm", "drape")


## 手背、指节抹眼角
func _to_lid() -> Dictionary:
	return _arm("head", Vector3(0.42, -0.02, 1.16), Vector3(-0.45, 0.88, -0.05), Vector3(-0.35, 0.0, -0.95), Vector3(0.75, -1.0, 0.1), "tips", "cup")


## 手按在心口
func _to_heart() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _arm("chest", Vector3(hip * 0.22, float(f._spec.torso) * 0.20, hip * 0.98), Vector3(-0.82, 0.55, 0.0), Vector3(-0.05, -0.05, -1.0), Vector3(1.0, -0.85, 0.1), "palm", "drape")


## 攥着另一条胳膊的胳膊肘上头
func _to_arm() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _arm("chest", Vector3(-hip * 1.02, -float(f._spec.torso) * 0.06, hip * 0.72), Vector3(-0.95, 0.12, -0.30), Vector3(-0.25, 0.0, -1.0), Vector3(1.0, -0.75, 0.1), "palm", "drape")


## 搓后脖颈
func _to_nape() -> Dictionary:
	return _arm("head", Vector3(0.40, -0.55, -0.92), Vector3(-0.70, 0.40, -0.35), Vector3(-0.1, 0.0, 1.0), Vector3(1.0, 0.35, 0.35), "palm", "drape")


## 攥着拳头收在胸前
func _to_fist(up := 0.0, out := 1.0) -> Dictionary:
	var hip: float = f._spec.hip_half
	return _arm("chest", Vector3(hip * 1.02 * out, float(f._spec.torso) * (0.06 + up), hip * 1.70), Vector3(-0.20, 0.96, 0.12), Vector3(-0.75, 0.1, -0.60), Vector3(0.75, -1.0, -0.2), "grip", "fist")


## 手松松地垂着
func _loose() -> Dictionary:
	return {"sh": Vector3(-0.02, 0.10, 0.08), "el": Vector3(-0.16, 0, 0), "hand": Vector3(-0.05, -0.25, 0), "grip": "relax"}


# ======================================================================
# 事情来了
# ======================================================================

## 抬眼：下巴一抬，眉毛和眼睛先开，身上还没动
func _notice() -> Dictionary:
	return _of({"spine": Vector3(-0.08, 0.02, 0.04), "chest": Vector3(0.00, 0.06, 0.04), "neck": Vector3(-0.05, 0.02, 0.0), "head": Vector3(-0.07, 0.03, -0.02), "cl_l": Vector3(0, 0, 0.12), "cl_r": Vector3(0, 0, 0.12),
		"face": {"brow_up": 0.95, "wide": 0.65, "open": 0.10, "smile": 0.05}, "look": Vector2(0.42, 0.08)})


## 凑过去看：从胯上往前探，头歪一点，眼睛钉在那几行字上
func _lean() -> Dictionary:
	return _of({"hips": Vector3(0.08, 0.10, -0.06), "spine": Vector3(0.08, 0.06, 0.04), "chest": Vector3(0.10, 0.10, 0.04), "neck": Vector3(-0.07, 0.02, 0.0), "head": Vector3(-0.05, 0.02, 0.09),
		"face": {"brow_up": 0.25, "brow_knit": 0.12, "smile": 0.05, "squint": 0.12}, "look": Vector2(0.55, -0.14)})


func _lean_glad() -> Dictionary:
	return _on("lean", {"head": Vector3(-0.07, 0.02, 0.12), "face": {"brow_up": 0.55, "smile": 0.75, "happy": 0.15}, "look": Vector2(0.50, -0.08)})


## 琢磨：手摸着下巴，另一条胳膊横在肚子前托着
func _mull() -> Dictionary:
	var hip: float = f._spec.hip_half
	var under := _arm("chest", Vector3(-hip * 0.55, -float(f._spec.torso) * 0.22, hip * 1.10), Vector3(-0.95, 0.10, 0.0), Vector3(0.0, 0.3, -0.95), Vector3(1.0, -0.8, 0.1), "palm", "drape")
	return _of({"chest": Vector3(0.10, 0.00, 0.06), "neck": Vector3(0.04, 0.02, 0.0), "head": Vector3(0.04, 0.02, 0.12), "cl_r": Vector3(0, -0.06, 0.10), "arm_r": _to_chin(), "arm_l": under,
		"face": {"brow_up": 0.15, "brow_knit": 0.28, "smile": -0.08, "squint": 0.10}, "look": Vector2(0.40, -0.22)})


func _mull_up() -> Dictionary:
	return _on("mull", {"neck": Vector3(-0.02, -0.06, 0.0), "head": Vector3(-0.06, -0.08, -0.08), "face": {"brow_up": 0.55, "round": 0.25, "smile": 0.0}, "look": Vector2(-0.30, 0.42)})


## 小满琢磨不托胳膊：一只手还插着兜
func _qing_mull() -> Dictionary:
	return _of({"chest": Vector3(0.14, -0.02, 0.08), "neck": Vector3(0.05, 0.00, 0.0), "head": Vector3(0.05, 0.02, 0.10), "cl_r": Vector3(0, -0.06, 0.12), "arm_r": _to_chin(),
		"face": {"brow_up": 0.05, "brow_knit": 0.35, "smile": -0.05, "squint": 0.22}, "look": Vector2(0.42, -0.20)})


## 护着自己：肩膀缩起来，手找个地方抓着
func _guard() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.0, -0.04), "spine": Vector3(-0.02, -0.04, 0.03), "chest": Vector3(0.12, -0.06, 0.02), "neck": Vector3(0.02, 0.10, 0.0), "head": Vector3(0.04, 0.10, 0.04), "cl_l": Vector3(0, -0.14, 0.22), "cl_r": Vector3(0, -0.14, 0.22), "arm_r": _to_heart(),
		"face": {"brow_up": 0.75, "brow_knit": 0.35, "smile": -0.40, "wide": 0.18, "ache": 0.6}, "look": Vector2(0.46, -0.10)})


func _guard_off() -> Dictionary:
	return _on("guard", {"neck": Vector3(0.06, -0.06, 0.0), "head": Vector3(0.08, -0.10, 0.12), "face": {"brow_up": 0.70, "brow_knit": 0.25, "smile": -0.50, "blink": 0.12}, "look": Vector2(-0.30, -0.42)})


func _qing_guard() -> Dictionary:
	return _of({"spine": Vector3(-0.04, -0.04, 0.05), "chest": Vector3(0.18, -0.04, 0.06), "neck": Vector3(0.04, 0.06, 0.0), "head": Vector3(0.05, 0.06, 0.06), "cl_l": Vector3(0, -0.10, 0.18), "cl_r": Vector3(0, -0.02, 0.24), "arm_r": _to_nape(),
		"face": {"brow_knit": 0.60, "brow_up": 0.20, "smile": -0.35, "squint": 0.18}, "look": Vector2(0.44, -0.12)})


## 攥着衣角：两只拳头并在衣摆那儿，肩膀往里收，两只脚尖对着
func _clutch() -> Dictionary:
	var hip: float = f._spec.hip_half
	var fist := _arm("hips", Vector3(hip * 0.30, 0.045 * f.height, hip * 1.62), Vector3(-0.55, -0.80, 0.15), Vector3(-0.15, 0.1, -1.0), Vector3(1.0, -0.5, -0.5), "grip", "fist")
	return _of({"hips": Vector3(0.02, 0.0, 0.0), "spine": Vector3(0.04, 0.0, 0.0), "chest": Vector3(0.14, 0.0, 0.0), "neck": Vector3(0.08, 0.02, 0.0), "head": Vector3(0.10, 0.02, 0.05), "cl_l": Vector3(0, -0.16, 0.14), "cl_r": Vector3(0, -0.16, 0.14), "arm_l": fist, "arm_r": fist.duplicate(),
		"ft_r": [0.30, 0.0, 0.0, 0.0, -0.10], "ft_l": [0.30, 0.0, 0.0, 0.0, -0.10],
		"face": {"brow_up": 0.70, "brow_knit": 0.10, "smile": -0.20, "ache": 0.35}, "look": Vector2(0.10, -0.40)})


func _clutch_up() -> Dictionary:
	return _on("clutch", {"neck": Vector3(-0.02, 0.04, 0.0), "head": Vector3(-0.08, 0.06, 0.08), "face": {"brow_up": 0.90, "wide": 0.35, "smile": -0.10}, "look": Vector2(0.20, 0.35)})


## 眼睛一亮
func _bright() -> Dictionary:
	return _of({"spine": Vector3(-0.09, 0.0, 0.05), "chest": Vector3(-0.03, 0.02, 0.06), "neck": Vector3(-0.02, 0.02, 0.0), "head": Vector3(-0.06, 0.02, -0.10),
		"face": {"brow_up": 0.75, "smile": 0.70, "smirk": 0.2, "open": 0.12, "wide": 0.20}, "look": Vector2(0.25, 0.06)})


func _mei_bright() -> Dictionary:
	var h: Dictionary = a._chin_fist()
	return _of({"spine": Vector3(-0.08, -0.02, 0.10), "chest": Vector3(-0.04, -0.04, 0.10), "neck": Vector3(-0.02, 0.0, -0.03), "head": Vector3(-0.06, 0.0, -0.13), "cl_l": Vector3(0, -0.06, 0.16), "cl_r": Vector3(0, -0.06, 0.16), "arm_l": h, "arm_r": h.duplicate(),
		"face": {"brow_up": 0.85, "smile": 0.95, "open": 0.35, "wide": 0.25}, "look": Vector2(0.22, 0.06)})


## 等分数：两只手攥在胸口，肩膀提着
func _tense() -> Dictionary:
	var h: Dictionary = a._chin_fist()
	return _of({"spine": Vector3(-0.03, 0.0, 0.03), "chest": Vector3(0.10, 0.0, 0.03), "neck": Vector3(0.0, 0.02, 0.0), "head": Vector3(0.02, 0.02, 0.03), "cl_l": Vector3(0, -0.08, 0.26), "cl_r": Vector3(0, -0.08, 0.26), "arm_l": h, "arm_r": h.duplicate(),
		"face": {"brow_up": 0.55, "ache": 0.55, "wide": 0.35, "smile": -0.15}, "look": Vector2(0.42, 0.0)})


func _tense_shut() -> Dictionary:
	return _on("tense", {"chest": Vector3(0.15, 0.0, 0.03), "neck": Vector3(0.05, 0.0, 0.0), "head": Vector3(0.08, 0.0, 0.04), "face": {"blink": 1.0, "ache": 0.6, "brow_knit": 0.2, "smile": -0.25}, "look": Vector2(0.1, -0.1)})


## 小满只攥一只拳头，咬着牙
func _qing_tense() -> Dictionary:
	return _of({"spine": Vector3(-0.04, 0.0, 0.04), "chest": Vector3(0.12, 0.0, 0.05), "neck": Vector3(0.0, 0.02, 0.0), "head": Vector3(0.01, 0.02, 0.04), "cl_l": Vector3(0, -0.06, 0.20), "cl_r": Vector3(0, -0.06, 0.22), "arm_r": _to_fist(0.12, 0.85),
		"face": {"brow_knit": 0.35, "brow_up": 0.30, "wide": 0.30, "smile": -0.25}, "look": Vector2(0.42, 0.0)})


# ======================================================================
# 挑好了
# ======================================================================

func _breathe() -> Dictionary:
	return _of({"spine": Vector3(-0.10, 0, 0.04), "chest": Vector3(-0.05, 0.02, 0.04), "neck": Vector3(-0.02, 0, 0), "head": Vector3(-0.04, 0.0, -0.02), "cl_l": Vector3(0, 0, 0.18), "cl_r": Vector3(0, 0, 0.18), "face": {"brow_up": 0.3, "blink": 0.7, "smile": 0.0}, "look": Vector2(0.10, 0.0)})


func _nod() -> Dictionary:
	return _of({"drop": 0.012, "spine": Vector3(0.0, 0, 0.03), "chest": Vector3(0.08, 0.02, 0.03), "neck": Vector3(0.08, 0, 0), "head": Vector3(0.12, 0.0, 0.0), "face": {"brow_knit": 0.30, "blink": 0.35, "smile": 0.05}, "look": Vector2(0.15, -0.10)})


func _firm() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.04, -0.05), "spine": Vector3(-0.08, 0, 0.03), "chest": Vector3(0.00, 0.02, 0.03), "neck": Vector3(-0.02, 0.0, 0.0), "head": Vector3(-0.03, -0.02, -0.03), "cl_l": Vector3(0, 0.06, -0.02), "cl_r": Vector3(0, 0.06, -0.02), "arm_r": _to_fist(-0.10, 1.15),
		"face": {"brow_knit": 0.38, "brow_up": 0.10, "smile": 0.30, "smirk": 0.2, "squint": 0.12}, "look": Vector2(-0.10, 0.04)})


# ======================================================================
# 成了
# ======================================================================

## 愣住：只有眼睛开了，嘴松开一点，气停在胸口
func _stun() -> Dictionary:
	return _of({"spine": Vector3(-0.09, 0.0, 0.03), "chest": Vector3(-0.04, 0.02, 0.03), "neck": Vector3(-0.05, 0.0, 0.0), "head": Vector3(-0.05, 0.0, 0.0), "cl_l": Vector3(0, 0, 0.14), "cl_r": Vector3(0, 0, 0.14),
		"face": {"brow_up": 1.0, "wide": 1.0, "open": 0.16, "smile": 0.0, "round": 0.2}, "look": Vector2(0.42, 0.02)})


func _win_in() -> Dictionary:
	return _of({"drop": 0.05, "spine": Vector3(0.04, 0.04, 0.02), "chest": Vector3(0.14, 0.06, 0.02), "neck": Vector3(0.04, -0.02, 0.0), "head": Vector3(0.10, -0.04, 0.0), "arm_r": _to_fist(0.16), "face": {"blink": 0.9, "brow_up": 0.4, "smile": 0.5}, "look": Vector2(0.0, 0.0)})


## 小满：拳头攥在胸前往下一顿，头仰起来，咧开嘴
func _win() -> Dictionary:
	return _of({"drop": 0.02, "hips": Vector3(-0.05, 0.12, -0.10), "spine": Vector3(-0.08, -0.04, 0.10), "chest": Vector3(-0.02, -0.14, 0.12), "neck": Vector3(-0.05, -0.02, -0.02), "head": Vector3(-0.12, -0.04, -0.10), "cl_l": Vector3(0, 0, 0.10), "cl_r": Vector3(0, 0.02, 0.18), "arm_r": _to_fist(0.06, 1.10),
		"face": {"smile": 1.0, "open": 0.75, "happy": 0.85, "brow_up": 0.75}, "look": Vector2(-0.22, 0.10)})


## 阿蘅先捂住嘴，不敢信
func _mei_win_in() -> Dictionary:
	var h := _to_mouth()
	return _of({"drop": 0.04, "spine": Vector3(0.02, 0.0, 0.04), "chest": Vector3(0.08, 0.0, 0.04), "neck": Vector3(0.02, 0, 0), "head": Vector3(0.02, 0.0, 0.04), "cl_l": Vector3(0, -0.06, 0.22), "cl_r": Vector3(0, -0.06, 0.22), "arm_l": h, "arm_r": h.duplicate(),
		"face": {"brow_up": 1.0, "wide": 0.9, "smile": 0.4}, "look": Vector2(0.30, 0.04)})


func _mei_win() -> Dictionary:
	var h: Dictionary = a._chin_fist()
	return _of({"hips": Vector3(-0.02, 0.10, -0.12), "spine": Vector3(-0.08, -0.04, 0.12), "chest": Vector3(-0.05, -0.12, 0.12), "neck": Vector3(-0.03, -0.06, -0.04), "head": Vector3(-0.10, -0.08, -0.16), "cl_l": Vector3(0, 0, 0.24), "cl_r": Vector3(0, 0, 0.24), "arm_l": h, "arm_r": h.duplicate(),
		"ft_r": [0.50, 0.0, -0.010, 0.42, 0.06], "ft_l": [0.55, 0.0, 0.020, 0.40, 0.06], "face": {"smile": 1.0, "open": 0.85, "happy": 0.95, "brow_up": 0.7}, "look": Vector2(-0.24, 0.06)})


## 自己抹一把：小满拿手背蹭鼻子底下，阿蘅拿指节抹眼角
func _wipe() -> Dictionary:
	return _of({"chest": Vector3(0.12, -0.04, 0.08), "neck": Vector3(0.05, 0.02, 0.0), "head": Vector3(0.06, 0.04, 0.08), "cl_r": Vector3(0, -0.06, 0.16),
		"arm_r": _arm("head", Vector3(0.34, -0.66, 1.20), Vector3(-0.95, 0.25, 0.0), Vector3(0.0, -0.3, 0.95), Vector3(0.85, -0.55, 0.3), "wrist", "fist"),
		"face": {"smile": 0.80, "happy": 0.75, "brow_up": 0.75, "flush": 0.45}, "look": Vector2(0.20, -0.20)})


func _mei_wipe() -> Dictionary:
	return _of({"chest": Vector3(0.04, -0.04, 0.10), "neck": Vector3(0.02, -0.02, 0.0), "head": Vector3(0.00, -0.02, 0.10), "cl_r": Vector3(0, -0.06, 0.18), "arm_r": _to_lid(),
		"face": {"smile": 0.85, "happy": 0.90, "brow_up": 0.85, "flush": 0.55}, "look": Vector2(-0.10, -0.05)})


## 收住：人松下来，笑还挂着
func _beam() -> Dictionary:
	return _of({"spine": Vector3(-0.08, -0.02, 0.09), "chest": Vector3(0.04, -0.10, 0.09), "neck": Vector3(0.0, -0.08, -0.03), "head": Vector3(-0.03, -0.10, -0.12), "face": {"smile": 0.90, "open": 0.18, "happy": 0.20, "brow_up": 0.45, "flush": 0.35}, "look": Vector2(-0.24, 0.05)})


## 一口长气：闭着眼，肩膀一寸一寸往下落，手按着心口
func _exhale() -> Dictionary:
	return _of({"drop": 0.018, "spine": Vector3(0.00, 0, 0.05), "chest": Vector3(0.18, -0.02, 0.05), "neck": Vector3(0.02, 0, 0), "head": Vector3(-0.02, -0.02, 0.08), "cl_l": Vector3(0, -0.10, -0.12), "cl_r": Vector3(0, -0.10, -0.08), "arm_r": _to_heart(),
		"face": {"blink": 1.0, "brow_up": 0.75, "open": 0.22, "round": 0.55, "smile": 0.10}, "look": Vector2(0.0, -0.10)})


func _qing_beam() -> Dictionary:
	return _of({"spine": Vector3(-0.08, -0.02, 0.09), "chest": Vector3(0.05, -0.10, 0.09), "neck": Vector3(0.0, -0.08, -0.03), "head": Vector3(-0.03, -0.10, -0.12), "face": {"smile": 0.95, "open": 0.22, "happy": 0.72, "brow_up": 0.70, "flush": 0.35}, "look": Vector2(-0.24, 0.05)})


func _light() -> Dictionary:
	return _of({"head": Vector3(-0.05, -0.02, -0.02), "neck": Vector3(-0.02, 0, 0), "face": {"brow_up": 0.80, "wide": 0.25, "smile": 0.20}, "look": Vector2(0.20, 0.05)})


func _soft() -> Dictionary:
	return _of({"spine": Vector3(-0.08, -0.02, 0.08), "chest": Vector3(0.05, -0.08, 0.08), "neck": Vector3(0.0, -0.06, -0.02), "head": Vector3(-0.02, -0.08, -0.13), "face": {"smile": 0.80, "brow_up": 0.40, "happy": 0.12, "smirk": 0.1, "flush": 0.15}, "look": Vector2(-0.24, 0.05)})


func _down() -> Dictionary:
	return _of({"chest": Vector3(0.10, 0.0, 0.05), "neck": Vector3(0.06, 0.0, 0.0), "head": Vector3(0.08, 0.0, 0.05), "face": {"brow_up": 0.25, "smile": 0.0, "blink": 0.15}, "look": Vector2(0.10, -0.45)})


func _soft_small() -> Dictionary:
	return _of({"chest": Vector3(0.08, -0.04, 0.06), "neck": Vector3(0.02, -0.04, 0.0), "head": Vector3(0.00, -0.04, -0.05), "face": {"smile": 0.32, "brow_up": 0.28}, "look": Vector2(-0.10, -0.06)})


# ======================================================================
# 没成
# ======================================================================

func _wince() -> Dictionary:
	return _of({"spine": Vector3(-0.06, -0.04, 0.03), "chest": Vector3(0.02, -0.08, 0.02), "neck": Vector3(-0.03, -0.06, 0.03), "head": Vector3(0.02, -0.12, 0.10), "cl_l": Vector3(0, 0, 0.24), "cl_r": Vector3(0, 0, 0.24),
		"face": {"blink": 0.92, "ache": 0.55, "brow_knit": 0.35, "smile": -0.55, "open": 0.10}, "look": Vector2(0.0, -0.10)})


func _sigh() -> Dictionary:
	return _of({"spine": Vector3(-0.08, 0, 0.05), "chest": Vector3(0.00, -0.02, 0.05), "neck": Vector3(-0.02, 0, 0), "head": Vector3(-0.05, 0.0, 0.0), "cl_l": Vector3(0, 0, 0.20), "cl_r": Vector3(0, 0, 0.20), "face": {"brow_up": 0.6, "brow_knit": 0.2, "round": 0.4, "open": 0.18, "smile": -0.25}, "look": Vector2(0.05, 0.20)})


## 把脸别开：小满搓后脖颈，阿蘅攥着自己的胳膊
func _aside() -> Dictionary:
	return _of({"spine": Vector3(-0.02, 0.02, 0.05), "chest": Vector3(0.20, 0.02, 0.06), "neck": Vector3(0.06, 0.08, 0.02), "head": Vector3(0.08, 0.16, 0.08), "cl_l": Vector3(0, -0.14, -0.06), "cl_r": Vector3(0, -0.02, 0.14), "arm_r": _to_nape(),
		"face": {"smile": -0.50, "brow_up": 0.45, "brow_knit": 0.30, "blink": 0.08, "ache": 0.6}, "look": Vector2(0.30, -0.45)})


func _mei_aside() -> Dictionary:
	return _of({"hips": Vector3(0.02, 0.04, -0.08), "spine": Vector3(0.0, 0.02, 0.06), "chest": Vector3(0.12, 0.04, 0.06), "neck": Vector3(0.05, 0.08, 0.03), "head": Vector3(0.05, 0.14, 0.12), "cl_l": Vector3(0, -0.16, 0.02), "cl_r": Vector3(0, -0.16, 0.04), "arm_l": _loose(), "arm_r": _to_arm(),
		"face": {"smile": -0.60, "brow_up": 0.75, "brow_knit": 0.15, "blink": 0.08, "ache": 0.6}, "look": Vector2(0.28, -0.45)})


func _aside_up() -> Dictionary:
	return _on("aside", {"neck": Vector3(0.02, -0.02, 0.0), "head": Vector3(0.02, -0.04, 0.10), "face": {"smile": 0.12, "brow_up": 0.70, "brow_knit": 0.15, "ache": 0.6}, "look": Vector2(-0.24, -0.04)})


## 塌下去：先是肩膀，再是背，头最后垂下来；手松开，什么都没攥着
func _sink() -> Dictionary:
	return _of({"drop": 0.030, "hips": Vector3(-0.02, 0.02, -0.05), "spine": Vector3(0.05, 0.0, 0.05), "chest": Vector3(0.30, 0.02, 0.05), "neck": Vector3(0.10, 0.02, 0.03), "head": Vector3(0.10, 0.02, 0.09), "z": 0.035, "cl_l": Vector3(0, -0.24, -0.14), "cl_r": Vector3(0, -0.24, -0.12), "arm_l": _loose(), "arm_r": _loose(),
		"face": {"smile": -0.85, "brow_up": 0.95, "brow_knit": 0.25, "blink": 0.18, "ache": 0.9}, "look": Vector2(0.14, -0.65)})


## 捂住眼睛
func _cover() -> Dictionary:
	return _on("sink", {"neck": Vector3(0.08, 0.0, 0.02), "head": Vector3(0.10, 0.02, 0.06), "cl_r": Vector3(0, -0.14, 0.16), "arm_r": _to_eyes(), "face": {"smile": -0.95, "brow_up": 1.0, "brow_knit": 0.35, "blink": 1.0, "open": 0.10}, "look": Vector2(0.0, -0.3)})


## 硬撑：抬起头来笑一下，眉头还皱着，肩膀没起来
func _brave() -> Dictionary:
	return _of({"drop": 0.012, "spine": Vector3(-0.02, 0, 0.06), "chest": Vector3(0.14, -0.04, 0.06), "neck": Vector3(0.0, -0.06, 0.0), "head": Vector3(-0.03, -0.08, 0.12), "cl_l": Vector3(0, -0.16, -0.04), "cl_r": Vector3(0, -0.16, -0.02), "arm_l": _loose(), "arm_r": _loose() if not _girl() else _to_arm(),
		"face": {"smile": 0.38, "brow_up": 0.6, "ache": 1.0, "squint": 0.12, "flush": 0.25}, "look": Vector2(-0.24, 0.02)})


# ======================================================================
# 两个人
# ======================================================================

## 扭头去看那个人（那个人在卡片另一头）
func _turn() -> Dictionary:
	return _of({"spine": Vector3(-0.06, 0.06, 0.04), "chest": Vector3(0.02, 0.10, 0.04), "neck": Vector3(-0.02, 0.05, 0.0), "head": Vector3(-0.04, 0.05, 0.02), "face": {"brow_up": 0.60, "wide": 0.30, "open": 0.10, "smile": 0.15}, "look": Vector2(0.55, 0.02)})


func _warm() -> Dictionary:
	return _of({"spine": Vector3(-0.06, 0.04, 0.07), "chest": Vector3(0.04, 0.10, 0.08), "neck": Vector3(0.0, 0.03, -0.02), "head": Vector3(-0.02, 0.03, -0.14), "face": {"smile": 0.90, "brow_up": 0.45, "happy": 0.20, "flush": 0.80}, "look": Vector2(0.48, 0.02)})


func _mei_warm() -> Dictionary:
	return _of({"spine": Vector3(-0.05, 0.04, 0.10), "chest": Vector3(0.00, 0.10, 0.10), "neck": Vector3(0.0, 0.03, -0.02), "head": Vector3(-0.04, 0.03, -0.16), "cl_r": Vector3(0, -0.06, 0.12), "arm_r": _to_heart(), "face": {"smile": 0.95, "brow_up": 0.55, "happy": 0.45, "flush": 0.90}, "look": Vector2(0.46, 0.02)})


func _apart() -> Dictionary:
	return _of({"spine": Vector3(-0.03, -0.02, 0.05), "chest": Vector3(0.16, -0.08, 0.05), "neck": Vector3(0.06, -0.08, 0.02), "head": Vector3(0.08, -0.14, 0.09), "cl_l": Vector3(0, -0.14, 0.04), "cl_r": Vector3(0, -0.14, 0.06), "arm_r": _to_arm() if _girl() else _to_nape(), "arm_l": _loose() if _girl() else a._key(a.deck.home()).get("arm_l", _loose()),
		"face": {"smile": -0.20, "brow_up": 0.70, "brow_knit": 0.10, "blink": 0.08, "ache": 0.6}, "look": Vector2(-0.10, -0.48)})


func _apart_peek() -> Dictionary:
	return _on("apart", {"neck": Vector3(0.04, 0.04, 0.02), "head": Vector3(0.02, 0.02, 0.09), "face": {"smile": -0.05, "brow_up": 0.85, "ache": 0.6}, "look": Vector2(0.55, -0.05)})


# ======================================================================
# 送别
# ======================================================================

## 招手：手抬到脸旁边，不高，慢慢地摆
func _bye() -> Dictionary:
	return _of({"spine": Vector3(-0.04, -0.02, 0.05), "chest": Vector3(0.02, -0.06, 0.05), "neck": Vector3(-0.02, -0.06, 0.0), "head": Vector3(-0.04, -0.08, -0.12), "cl_r": Vector3(0, 0, 0.12),
		"arm_r": _arm("head", Vector3(1.75, -0.30, 1.00), Vector3(0.10, 0.99, 0.08), Vector3(-0.30, 0.0, 1.0), Vector3(0.8, -1.0, 0.0), "palm", "cup"),
		"face": {"smile": 0.90, "happy": 0.25, "brow_up": 0.65, "ache": 0.35, "open": 0.12}, "look": Vector2(-0.24, 0.05)})


func _thanks() -> Dictionary:
	return _of({"spine": Vector3(-0.02, 0.0, 0.05), "chest": Vector3(0.12, -0.04, 0.05), "neck": Vector3(0.04, -0.04, 0.0), "head": Vector3(0.05, -0.06, 0.08), "arm_r": _to_heart(),
		"face": {"smile": 0.75, "happy": 0.70, "brow_up": 0.70, "ache": 0.45, "flush": 0.2}, "look": Vector2(-0.18, -0.05)})


func _hush() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.02, -0.02), "spine": Vector3(-0.05, 0, 0.02), "chest": Vector3(0.06, 0.0, 0.02), "neck": Vector3(0.02, 0.0, 0.0), "head": Vector3(0.02, 0.02, 0.02), "arm_l": _loose(), "arm_r": _loose(), "face": {"brow_up": 0.50, "smile": -0.20}, "look": Vector2(0.25, -0.15)})


func _grief() -> Dictionary:
	return _on("hush", {"drop": 0.015, "chest": Vector3(0.20, 0.0, 0.03), "neck": Vector3(0.10, 0.0, 0.02), "head": Vector3(0.12, 0.02, 0.05), "cl_l": Vector3(0, -0.18, -0.08), "cl_r": Vector3(0, -0.12, 0.04), "arm_r": _to_heart(), "face": {"smile": -0.60, "brow_up": 1.0, "brow_knit": 0.20, "blink": 0.95, "ache": 0.9}, "look": Vector2(0.0, -0.4)})


func _grief_up() -> Dictionary:
	return _on("grief", {"spine": Vector3(-0.06, 0, 0.02), "chest": Vector3(0.05, 0.0, 0.02), "neck": Vector3(-0.03, 0.04, 0.0), "head": Vector3(-0.08, 0.06, 0.02), "face": {"smile": -0.10, "brow_up": 0.95, "brow_knit": 0.10, "blink": 0.05, "ache": 0.9}, "look": Vector2(0.35, 0.35)})


# ======================================================================
# 停住时还在动的那一层。u 是这一轮的第几秒，t 是从头算的第几秒
# ======================================================================

func _do_any(_p: Dictionary, _u: float, _t: float, _dir: int) -> void:
	pass


## 看字：眼睛一行一行扫，到头跳回来
func _do_hear(p: Dictionary, u: float, _t: float, dir: int) -> void:
	_read(p, u, dir, smoothstep(1.1, 1.3, u) * (1.0 - smoothstep(6.5, 6.6, u)) + smoothstep(9.8, 9.9, u))


func _read(p: Dictionary, u: float, dir: int, on: float) -> void:
	var line := fmod(u, 1.6) / 1.6
	var hop := floorf(line * 5.0) / 5.0           # 一行分五跳，不是匀着滑
	p.look = (p.look as Vector2) + Vector2(dir * (hop - 0.4) * 0.34, -0.05 * fmod(floorf(u / 1.6), 3.0)) * clampf(on, 0.0, 1.0)


func _do_worry(p: Dictionary, u: float, _t: float, dir: int) -> void:
	_read(p, u, dir, smoothstep(1.2, 1.4, u) * (1.0 - smoothstep(3.5, 3.6, u)))
	_breath(p, u, 3.4, 0.5)


## 笑得直抖，越抖越轻
func _do_win(p: Dictionary, u: float, _t: float, _dir: int) -> void:
	a._shake(p, u, smoothstep(1.15, 1.3, u) * (1.0 - smoothstep(1.9, 3.0, u)))
	_gulp(p, u, 3.6)
	if _girl() and u > 1.15 and u < 2.9:
		f._dip(p, 0.020 * f.height * pow(absf(sin((u - 1.15) * 7.5)), 2.0) * (1.0 - smoothstep(2.2, 2.9, u)))   # 踮着脚颠


func _do_yes(p: Dictionary, u: float, _t: float, _dir: int) -> void:
	a._shake(p, u, 0.8 * smoothstep(0.65, 0.8, u) * (1.0 - smoothstep(1.3, 2.1, u)))


## 憋着的那口气，抖着
func _do_await(p: Dictionary, u: float, _t: float, _dir: int) -> void:
	_breath(p, u, 5.2, 0.55)
	f._add(p, "head", Vector3(0.006 * sin(u * 23.0), 0.006 * sin(u * 19.0), 0))


func _do_farewell(p: Dictionary, u: float, _t: float, dir: int) -> void:
	var n: String = a._side("r", dir)
	var sg := 1.0 if n == "l" else -1.0
	var on := smoothstep(0.7, 1.0, u) * (1.0 - smoothstep(3.4, 3.9, u)) + smoothstep(8.4, 8.8, u)
	if p.has("ik_fd_" + n):
		var s := sin(u * 5.4) * on
		p["ik_fd_" + n] = ((p["ik_fd_" + n] as Vector3) + Vector3(sg * 0.26 * s, 0, 0)).normalized()
		p["ik_at_" + n] += Vector3(sg * 0.014 * f.height * s, 0, 0)


func _do_relief(p: Dictionary, u: float, _t: float, _dir: int) -> void:
	a._shake(p, u, 0.35 * smoothstep(3.2, 3.4, u) * (1.0 - smoothstep(3.8, 4.6, u)))


## 憋着哭：一抽一抽的，肩膀先跳，气断成几截
func _do_fail(p: Dictionary, u: float, t: float, _dir: int) -> void:
	_sob(p, u, smoothstep(2.6, 3.4, u) * (1.0 - smoothstep(5.2, 5.8, u)))
	if t < 12.0:
		_gulp(p, u, 6.1)
	var lip := smoothstep(6.0, 6.4, u) * (1.0 - smoothstep(8.8, 9.2, u))      # 笑着，嘴角在抖
	p.smile = float(p.smile) + 0.10 * lip * sin(u * 21.0)


func _do_grief(p: Dictionary, u: float, _t: float, _dir: int) -> void:
	_breath(p, u, 1.5, 0.9)
	_sob(p, u, 0.45 * smoothstep(3.6, 4.2, u) * (1.0 - smoothstep(5.4, 5.9, u)))
	_gulp(p, u, 7.2)


func _breath(p: Dictionary, u: float, rate: float, k: float) -> void:
	var s := sin(u * rate)
	f._add(p, "chest", Vector3(-0.020 * k * s, 0, 0))
	f._add(p, "cl_l", Vector3(0, 0, 0.045 * k * s))
	f._add(p, "cl_r", Vector3(0, 0, -0.045 * k * s))


## 抽噎：不是匀着抖，两下紧、一下松
func _sob(p: Dictionary, u: float, k: float) -> void:
	if k <= 0.0:
		return
	var c := fmod(u, 1.15)
	var hit := exp(-pow((c - 0.10) / 0.06, 2.0)) + 0.7 * exp(-pow((c - 0.34) / 0.06, 2.0))
	f._add(p, "chest", Vector3(-0.055 * k * hit, 0, 0))
	f._add(p, "neck", Vector3(-0.030 * k * hit, 0, 0))
	f._add(p, "cl_l", Vector3(0, 0, 0.13 * k * hit))
	f._add(p, "cl_r", Vector3(0, 0, -0.13 * k * hit))


## 咽一下
func _gulp(p: Dictionary, u: float, at: float) -> void:
	var g := exp(-pow((u - at) / 0.13, 2.0))
	f._add(p, "neck", Vector3(-0.05 * g, 0, 0))
	f._add(p, "head", Vector3(0.05 * g, 0, 0))
