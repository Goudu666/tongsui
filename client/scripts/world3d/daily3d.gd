extends RefCounted
## 各处的日常：同是「望着」「活动」的四十来件事，挑看得出在干什么的单独演（2D 的精灵图只有二十一套，那边不变）。
## 晨跑原地颠着步、太极云手、广场舞、滑冰、挖沙、套圈、喂鸡、喝豆浆、吃棉花糖、照相摆姿势、看戏拍巴掌、拉二胡。
## stage3d 按正在做的那件事（content 里的行动 id）告诉小人演哪一出；摆好的椅子、桌子照旧归 contacts3d.gd

const Pursuit := preload("res://scripts/world3d/pursuit3d.gd")
const Steps := preload("res://scripts/world3d/steps3d.gd")
const Swim := preload("res://scripts/world3d/swim3d.gd")
const LIVE := {
	"learn_swim": "swim", "swim_class": "swim", "sea_swim": "swim",
	"laps": "laps", "river_run": "laps", "learn_run": "laps", "run_dawn": "laps", "kid_run": "laps",
	# 一直做一件事（pursuit3d.gd）
	"picture_book": "pore", "read": "pore", "read_store": "pore", "borrow_book": "pore", "lib_read": "pore", "paper_read": "pore", "hm_books": "pore",
	"english_corner": "pore", "learn_english": "pore", "kid_class": "pore",
	"piano": "keys", "learn_music": "keys", "side_music": "strum", "sketch": "draw", "ball": "juggle", "club_sport": "juggle", "pingpong": "rally", "badminton": "birdie",
	"learn_taiji": "taiji", "square_dance": "dance", "dance_pad": "dance", "skate": "skate",
	"sand_castle": "dig", "tide_dig": "dig", "ring_toss": "toss", "feed_chicken": "feed",
	"soy_milk": "drink", "bath_tea": "drink", "hm_milk": "drink", "soda_share": "drink", "cotton_candy": "candy", "photo_take": "photo",
	"vl_dance": "dance", "vl_elephant": "feed", "vl_sweets": "candy", "vl_treat": "drink", "vl_sparks": "cheer", "vl_night": "cheer", "vl_ride": "cheer",
	"opera_watch": "cheer", "stage_crawl": "cheer", "wedding_watch": "cheer", "rink_watch": "cheer", "huqin": "huqin",
	"choir": "sing", "perform": "sing", "study": "pen",
	"cook": "wok", "learn_cook": "wok", "pair_cook": "wok", "side_feast": "wok", "flowers": "garden",
	"stall_sell": "till", "side_books": "books", "learn_abacus": "books",
	"chess": "board", "teach_chess": "board",
	"work": "filing", "side_fix": "filing", "learn_craft": "filing", "side_overhaul": "filing",
}
## 爱好（docs/PURSUITS.md）里哪种做法演哪一套：先认做法，再认爱好；都没写就照它借的那件行动（LIVE）
const WAYS := {
	"guitar": "strum", "piano": "keys", "organ": "keys", "keyboard": "keys", "paint": "draw", "sketch": "draw", "read": "pore",
	"run": "laps", "running": "laps", "football": "juggle", "soccer": "juggle", "basketball": "dribble", "pingpong": "rally", "badminton": "birdie",
	"swim": "swim", "swimming": "swim", "sing": "sing", "huqin": "huqin", "mu_sg_choir": "lead", "mu_pn_choir": "lead",
	"mu_gt_write": "score", "mu_gt_set": "score", "mu_sg_words": "score", "mu_pn_print": "score",
	"gr_tree": "dig", "gr_roof": "dig",
	# 念书、画画那两路（study3d.gd）
	"st_home": "pen", "st_wrong": "pen", "st_paper": "pen", "st_hard": "pen", "st_zikao": "pen", "st_write": "pen", "st_book": "pen",
	"st_recite": "recite", "st_teach": "chalk", "st_field": "chalk", "st_mentor": "chalk", "st_project": "lab",
	"rd_copy": "pen", "rd_write": "pen", "rd_talk": "tell", "rd_teach": "tell", "pt_wall": "mural", "pt_big": "mural",
	# 做饭、养花（chores3d.gd）；开店当厨子、画海报、教书也用得上
	"ck_noodle": "dough", "ck_soup": "soup", "ck_jar": "soup", "chef": "wok", "ck_shop": "wok",
	"grow": "garden", "gr_water": "garden", "gr_two": "garden", "gr_teach": "garden", "gr_prune": "prune", "gr_pot": "repot", "gr_split": "repot", "gr_sprout": "garden", "gr_seed": "garden",
	"teach": "chalk", "art": "mural", "office": "pen",
	# 写字借坐在桌前拿笔写的那套，水写在地上、写大字照借来的行动；跳舞照年纪挑（_dance），厨房里慢慢晃的走云手
	"ink": "pen", "ik_water": "", "ik_big": "", "ik_shop": "mural", "ik_teach": "chalk", "ik_one": "score",
	"dance": "dance", "dn_make": "score", "dn_slow": "taiji", "dn_stage": "dance",
	# 干活（trades3d.gd）
	"wk_bd_wall": "mason", "wk_bd_corner": "mason", "wk_bd_tower": "mason", "wk_sh_wall": "mason",
	"wk_fa_hand": "filing", "wk_fa_lathe": "filing", "wk_fa_contest": "filing", "wk_fa_fix": "filing", "wk_fa_tool": "filing", "wk_fa_line": "filing",
	"wk_cr_file": "filing", "wk_cr_small": "filing", "wk_cr_order": "filing", "wk_cr_hard": "filing", "wk_cr_named": "filing", "wk_cr_new": "filing", "wk_hl_own": "filing",
	"wk_sh_mind": "till", "wk_sh_pair": "till", "wk_sh_shelf": "till", "wk_sh_credit": "books", "wk_of_books": "books",
	# 消遣（leisure3d.gd）
	"ch_self": "board", "ch_puzzle": "board", "ch_mail": "pen",
	"ph_snap": "lens", "ph_light": "lens", "ph_place": "lens", "ph_ta": "lens", "ph_street": "lens", "ph_series": "lens", "ph_studio": "lens", "ph_teach": "lens", "ph_dark": "tray", "ph_mend": "pen",
	"wk_md_round": "ward", "wk_md_night": "ward", "wk_md_cut": "ward", "wk_md_first": "ward", "wk_md_heir": "ward",
}
## 有自己专门动作的做法，先查这张、再查 WAYS（live_for）：书法（ink3d.gd）、两个人搂着跳（ballroom3d.gd；TA 不在跟前就自己跳自己的）、跳舞毯（pad3d.gd）、上台跳完谢幕（curtain3d.gd）。
## 单放一张，是因为 WAYS 那几行好几条线都在加，同一个键写两遍脚本就读不进来
const WAYS_OWN := {
	"ink": "ink", "ik_water": "water", "ik_big": "water", "ik_shop": "mural", "ik_teach": "chalk", "ik_one": "ink",
	"dance": "dance", "dn_two": "waltz", "dn_hall": "waltz", "dn_slow": "sway", "dn_make": "score", "dn_pad": "pad", "dn_stage": "show",
}
const ALL := ["jog", "taiji", "dance", "skate", "dig", "toss", "feed", "drink", "candy", "photo", "cheer", "huqin", "pore", "strum", "keys", "draw", "laps", "juggle", "dribble", "rally", "birdie", "sing", "lead", "score", "recite", "chalk", "tell", "lab", "pen", "mural", "wok", "dough", "soup", "garden", "prune", "repot", "mason", "filing", "till", "books", "ward", "board", "lens", "tray", "swim", "waltz", "sway", "ink", "water", "pad", "show"]

## 这种做法演哪一套：先认做法，再认爱好，都没有就照平常那件事的
static func live_for(way: String, hobby: String, base: String) -> String:
	for k: String in [way, hobby]:
		if k != "" and (WAYS_OWN.has(k) or WAYS.has(k)):
			return str(WAYS_OWN.get(k, WAYS.get(k, "")))
	return base


var f: Node3D
var pursuit: Pursuit
var swim: Swim = null         ## 游泳（swim3d.gd），头一回下水才读进来
var _steps: Steps = null      ## 真人跳的舞，头一回跳才读进来


func _init(figure: Node3D) -> void:
	f = figure
	pursuit = Pursuit.new(figure)


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	if what in Pursuit.ALL:
		pursuit.play(p, what, t, dir)
		return
	call("_" + what, p, t, dir)


func pool() -> Swim:
	if swim == null:
		swim = Swim.new(f)
	return swim


func _swim(p: Dictionary, t: float, dir: int) -> void:
	pool().play(p, t, dir)


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _girl() -> bool:
	return f.role == "mei" or bool(f.look.get("girl", false))


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


## 站着，两只脚分开 wide 个胯宽，再往下沉 drop（腿长的几分之几）
func _feet(p: Dictionary, wide: float, drop: float, heel_l := 0.0, heel_r := 0.0) -> void:
	var hh: float = f._spec.hip_half
	f._plant(p, [[1.0, Vector3(hh * wide, 0, 0.012 * f.height), heel_l, 0.16], [-1.0, Vector3(-hh * wide, 0, -0.012 * f.height), heel_r, 0.16]], 0.99, drop * float(f._spec.thigh + f._spec.shin))


# ======================================================================
# 晨跑：原地颠着步
# ======================================================================

func _jog(p: Dictionary, t: float, dir: int) -> void:
	var was: Array = [f.speed, f._runs, f.phase, f.heading]
	f.speed = 0.55          # 只要跑的架子，步子收着
	f._runs = true
	f.phase = fmod(t * (1.35 if f.stage != "childhood" else 1.6), 1.0)
	f._pose_run(p, dir)
	f.speed = was[0]
	f._runs = was[1]
	f.phase = was[2]
	p.yaw = dir * deg_to_rad(46.0)
	# 跑一阵喘一口大气，抬头看看前头
	var puff := _beat(fmod(t, 6.0), 3.6, 4.0, 5.0, 5.5)
	p.open = maxf(float(p.get("open", 0.0)), 0.35 * puff)
	_add(p, "head", Vector3(-0.06 * puff, 0, 0))


# ======================================================================
# 太极：云手
# ======================================================================

## 重心从左腿挪到右腿，两只手一上一下画圆，手到哪眼到哪
func _taiji(p: Dictionary, t: float, _dir: int) -> void:
	var H: float = f.height
	var q := t * 0.95
	var w := sin(q)
	p.x = w * 0.060 * H
	p.hips = Vector3(0, 0.32 * w, 0)
	var skirt: bool = f.hem != null and float(f.hem.thick) > 0.0
	_feet(p, 1.5 if skirt else 2.3, 0.07 if skirt else 0.13)
	f._bend(p, -0.06, 0.26 * w, 0.0, 0.3)
	for sg: float in [1.0, -1.0]:
		# 左手的圆和右手错开半圈：一只在脸前头往外带，一只在肚子前头往回抄
		var a := q + (0.0 if sg > 0.0 else PI)
		var up := 0.5 + 0.5 * sin(a)
		var at: Vector3 = f._on_chest(Vector3(sg * 0.035 * H - 0.110 * H * cos(a), lerpf(-0.150, 0.095, up) * H, (0.150 + 0.045 * up) * H))
		f._hand(p, sg, at, Vector3(-sg * lerpf(0.90, 0.35, up), lerpf(0.05, 0.85, up), 0.35), Vector3(sg * lerpf(0.0, 0.35, up), lerpf(0.85, -0.1, up), lerpf(-0.45, 0.85, up)), Vector3(sg, -0.9, 0.0), "palm", "soft")
	_add(p, "neck", Vector3(0, 0.18 * w, 0))
	p.look = Vector2(0.45 * w, 0.0)
	p.smile = 0.20
	p.blink = 0.18


# ======================================================================
# 广场舞、跳舞毯：四拍一组，踏、点、踏、拍手；年轻的、小的跳扭扭舞、查尔斯顿（steps3d.gd，真人的动作）
# ======================================================================

func _dance(p: Dictionary, t: float, dir: int) -> void:
	if f.stage in ["childhood", "teen", "young"]:
		if _steps == null:
			_steps = Steps.new(f)
		_steps.play(p, f.duo_t if f.duo_t >= 0.0 else t)
		p.yaw = dir * deg_to_rad(20.0)
		var pep := sin(t * 1.3)
		p.smile = 0.80
		p.happy = 0.45 if _girl() else 0.25
		p.open = 0.22 + 0.14 * pep
		p.brow_up = 0.35
		p.look = Vector2(-dir * 0.12, 0.05)
		return
	var H: float = f.height
	var young: bool = f.stage in ["childhood", "teen", "young"]
	var bps := 2.1 if young else 1.55
	var clock: float = f.duo_t if f.duo_t >= 0.0 else t      # 两个人一块儿跳就踩一个点
	var b := clock * bps
	var i := int(floor(b)) % 8
	var u: float = b - floor(b)
	var hit := smoothstep(0.0, 0.62, u) if f.look.get("street", false) else 1.0 - pow(1.0 - u, 3.0)      # 街上跟前看，起手慢一点，不然一拍一抽
	var side := [1.0, 1.0, -1.0, -1.0, 1.0, -1.0, 1.0, -1.0][i] as float
	var last := [-1.0, 1.0, 1.0, -1.0, -1.0, 1.0, -1.0, 1.0][i] as float
	var w := lerpf(last, side, hit)
	var dip := 1.0 - absf(sin(b * PI))             # 正拍往下沉，后半拍弹起来
	p.yaw = dir * deg_to_rad(16.0)
	p.x = 0.052 * H * w
	p.hips = Vector3(0, 0.18 * w, -0.13 * w)
	var step := sin(PI * clampf(u / 0.55, 0.0, 1.0))
	_feet(p, 1.20 if f.look.get("street", false) else 1.05 + 0.20 * absf(w), 0.03 + 0.05 * dip, 0.55 * step if side < 0.0 else 0.0, 0.55 * step if side > 0.0 else 0.0)
	_add(p, "spine", Vector3(-0.03, -0.10 * w, 0.10 * w))
	_add(p, "chest", Vector3(-0.02, -0.14 * w, 0.07 * w))
	_add(p, "neck", Vector3(0.04 * dip, 0.06 * w, -0.05 * w))
	_add(p, "head", Vector3(0.03 * dip, 0, 0.09 * w))
	var kind := i / 2
	var flip := hit if i == 2 else (1.0 - hit if i == 4 else float(kind == 1))      # 第二个八拍的头两拍换边举手，跟着拍子换过去，不一下子闪到对边
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var up := 0.5 + 0.5 * w * sg
		up = lerpf(up, 1.0 - up, flip)
		p["sh_" + n] = Vector3(-0.25, 0.15, sg * lerpf(0.42, 2.15, up))
		p["el_" + n] = Vector3(-lerpf(0.95, 0.40, up), 0, sg * 0.1)
		p["hand_" + n] = Vector3(-0.10 + 0.30 * sin(b * PI), sg * 0.8 * up, sg * 0.20 * cos(b * PI))
		p["grip_" + n] = "open" if young else "soft"
		if kind == 3:
			# 拍手：左上、右上。两拍里头一拍收过去，末一拍再放开，中间不断
			var at: Vector3 = f._on_chest(Vector3((0.10 * w + sg * (0.008 + 0.092 * (1.0 - hit))) * H, 0.10 * H, 0.15 * H))
			f._hand(p, sg, at, Vector3(-sg * 0.15, 0.95, 0.25), Vector3(-sg, 0, 0), Vector3(sg, -0.8, 0), "palm", "flat", smoothstep(0.0, 0.42, u) if i == 6 else 1.0 - smoothstep(0.58, 1.0, u))
	p.smile = 0.85
	p.happy = 0.45 if _girl() else 0.25
	p.open = 0.20 + 0.15 * dip
	p.brow_up = 0.4
	p.look = Vector2(0.25 * w, 0.05)


# ======================================================================
# 滑冰：一腿蹬出去，身子压在另一条腿上滑，胳膊往后甩
# ======================================================================

func _skate(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var hh: float = f._spec.hip_half
	var q := t * 2.7
	var w := sin(q)
	var hold := signf(w) * pow(absf(w), 0.55)         # 滑出去那段停得久，换腿那下快
	p.yaw = dir * deg_to_rad(50.0)
	p.x = 0.050 * H * hold
	p.hips = Vector3(0.18, 0.14 * hold, -0.05 * hold)
	var push := maxf(0.0, absf(hold) - 0.25) / 0.75
	var l_out := hold < 0.0
	var free := Vector3(hh * (1.0 + 2.3 * push), 0.040 * H * push, -0.115 * H * push)
	var feet := [[1.0, free if l_out else Vector3(hh * 0.7, 0, 0.02 * H), 0.35 * push if l_out else 0.0, 0.30], [-1.0, Vector3(-free.x, free.y, free.z) if not l_out else Vector3(-hh * 0.7, 0, 0.02 * H), 0.35 * push if not l_out else 0.0, 0.30]]
	f._plant(p, feet, 0.985, (0.08 + 0.10 * push) * float(f._spec.thigh + f._spec.shin))
	f._bend(p, 0.34, -0.22 * hold, 0.06 * hold, -0.7)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var sw := hold * sg          # 蹬左腿，左胳膊往前
		p["sh_" + n] = Vector3(0.65 * sw + 0.05, -sg * 0.35 * maxf(0.0, -sw), sg * 0.28)
		p["el_" + n] = Vector3(-0.55 - 0.55 * maxf(0.0, -sw), 0, 0)
		p["hand_" + n] = Vector3(-0.1, -sg * 0.3, sg * 0.1)
		p["grip_" + n] = "soft"
	var wob := _beat(fmod(t, 8.0), 5.6, 5.8, 6.6, 7.2)
	_add(p, "chest", Vector3(0, 0, 0.10 * sin(t * 13.0) * wob))      # 隔一阵打一个晃
	for n: String in ["l", "r"]:
		_add(p, "sh_" + n, Vector3(0, 0, (0.7 if n == "l" else -0.7) * wob))
	p.wide = 0.6 * wob
	p.open = 0.15 + 0.35 * wob
	p.smile = 0.75
	p.brow_up = 0.35 + 0.4 * wob
	p.look = Vector2(0.2 * dir, 0.0)


# ======================================================================
# 挖沙：蹲着，一铲一铲往边上堆，拿铲子背拍实
# ======================================================================

func _dig(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	f._crouch(p, 1.0, f.stage == "old")
	p.yaw = dir * deg_to_rad(38.0)
	var sg := -1.0 if dir > 0 else 1.0        # 靠镜头那只手拿铲子
	var u: float = fmod(t, 5.6) * (1.0 - f.chat)     # 说话的时候铲子停在土里
	var pat := smoothstep(4.0, 4.3, u) * (1.0 - smoothstep(5.2, 5.6, u))
	var c := fmod(u, 1.33) / 1.33 if u < 4.0 else 0.0
	var down := _beat(c, 0.05, 0.28, 0.36, 0.55)
	var over := _beat(c, 0.50, 0.72, 0.80, 0.98)
	f._bend(p, 0.42 + 0.14 * down - 0.22 * f.chat, sg * -0.12 * over, 0.0, 0.1)
	var at := Vector3(sg * (0.060 + 0.090 * over) * H, (0.135 - 0.050 * down + 0.060 * over) * H, (0.285 - 0.02 * over) * H)
	at = at.lerp(Vector3(sg * 0.075 * H, (0.150 - 0.030 * absf(sin(t * 9.0))) * H, 0.290 * H), pat)
	if f.stage != "childhood":
		at += Vector3(0, 0.030, -0.055) * H        # 大人蹲得高，胳膊伸不到那么远
	if _girl():
		at.x += sg * 0.045 * H * (1.0 - over)      # 裙摆铺开了，铲子从裙边外头下去
	f._hand(p, sg, at, Vector3(-sg * 0.10, -0.55, 0.80), Vector3(-sg * 0.8, -0.45, 0.0), Vector3(sg, 0.3, -0.5), "grip", "hold")
	f._hand(p, -sg, f._on_hips(Vector3(-sg * 0.070 * H, 0.080 * H, 0.215 * H)), Vector3(sg * 0.85, -0.05, 0.35), Vector3(0, -0.95, -0.2), Vector3(-sg, 0.2, 0.0), "palm", "drape")   # 闲着的手搭在膝盖上
	p.prop = "scoop"
	p.prop_at = at
	p.prop_rot = Vector3(0.95 - 0.55 * over + 0.3 * pat, 0, sg * 0.9 * over)
	p.look = Vector2(0.0, lerpf(-0.55, 0.12, f.chat))
	_add(p, "head", Vector3(-0.32 * f.chat, 0, 0))
	p.smile = 0.45 + 0.3 * pat
	p.brow_up = 0.35
	p.round = 0.35 * down


# ======================================================================
# 套圈：掂一掂、眯一只眼瞄、甩出去；套没套上，脸上看得出来
# ======================================================================

const TOSS := 4.8

func _toss(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var k := int(floor(t / TOSS))
	var u := fmod(t, TOSS)
	p.yaw = dir * deg_to_rad(52.0)
	var sg := -1.0 if dir > 0 else 1.0
	var aim := _beat(u, 0.2, 0.6, 1.5, 1.75)
	var back := _beat(u, 1.5, 1.85, 1.9, 2.02)
	var go := _beat(u, 1.95, 2.10, 2.5, 3.0)
	var won := k % 3 == 1
	var after := smoothstep(2.9, 3.1, u) * (1.0 - smoothstep(4.3, 4.7, u))
	var hh: float = f._spec.hip_half
	p.z = (0.03 - 0.04 * back + 0.05 * go) * H
	f._plant(p, [[sg, Vector3(sg * hh * 0.6, 0, -0.10 * H), 0.75 * go, 0.25], [-sg, Vector3(-sg * hh * 0.6, 0, 0.11 * H), 0.0, 0.10]], 0.99, (0.03 + 0.05 * back) * float(f._spec.thigh + f._spec.shin))
	f._bend(p, 0.10 + 0.10 * go - 0.04 * back, sg * (0.35 * back - 0.30 * go), 0.0, -0.4)
	var n := "l" if sg > 0.0 else "r"
	var hold: Vector3 = f._on_chest(Vector3(sg * 0.07 * H, (-0.04 + 0.02 * sin(t * 5.0) * aim) * H, 0.20 * H))
	var rear := Vector3(sg * 0.17 * H, float(f._hip_y) + 0.02 * H, -0.16 * H)
	var throw: Vector3 = f._on_chest(Vector3(sg * 0.03 * H, 0.10 * H, 0.36 * H))
	var at := hold.lerp(rear, back).lerp(throw, go)
	f._hand(p, sg, at, Vector3(0, lerpf(0.35, 0.6, go) - 0.9 * back, 0.9), Vector3(-sg * 0.7, -0.4 + 0.8 * go, 0.2), Vector3(sg, -0.8, -0.5), "grip", "pinch" if u < 2.02 else "open", 1.0 - after * 0.98)
	if after > 0.0:
		p["sh_" + n] = Vector3(-0.5, 0.1, sg * 2.2) if won else Vector3(-0.05, 0, sg * 0.12)
		p["el_" + n] = Vector3(-0.7, 0, 0) if won else Vector3(-0.2, 0, 0)
		p["grip_" + n] = "fist" if won else "relax"
	# 圈飞出去：抛物线，落地就没了
	if u < 2.04 or u > 4.5:
		p.prop = "ring"
		p.prop_at = at + Vector3(0, 0.0, 0.045 * H)
		p.prop_rot = Vector3(0.25, 0, 0)
	elif u < 2.75:
		var v := (u - 2.04) / 0.71
		p.prop = "ring"
		p.prop_at = throw + Vector3(0, (0.22 * v - 0.80 * v * v) * H, 1.15 * v * H)
		p.prop_rot = Vector3(0.1, v * 12.0, 0)
	p.squint = 0.55 * aim
	p.smirk = 0.4 * aim * dir
	p.look = Vector2(0.15 * dir, -0.15 - 0.2 * aim)
	p.wide = 0.6 * _beat(u, 2.1, 2.3, 2.8, 2.95)
	p.brow_up = 0.4 + 0.4 * after * (1.0 if won else 0.5)
	p.smile = lerpf(0.25, 1.0 if won else -0.55, after)
	p.open = 0.5 * after if won else 0.12 * after
	p.happy = 0.6 * after if won else 0.0
	_add(p, "chest", Vector3((-0.10 if won else 0.16) * after, 0, 0))
	_add(p, "head", Vector3((-0.08 if won else 0.10) * after, 0, 0.0 if won else 0.10 * after))


# ======================================================================
# 喂鸡：胳膊弯里搂着碗，抓一把往外一撒
# ======================================================================

func _feed(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	p.yaw = dir * deg_to_rad(34.0)
	var sg := -1.0 if dir > 0 else 1.0
	var u := fmod(t, 2.9) / 2.9
	var grab := _beat(u, 0.02, 0.16, 0.24, 0.34)
	var fling := _beat(u, 0.34, 0.50, 0.66, 0.92)
	f._stand(p, -float(dir) * 0.8, -float(dir))
	f._bend(p, 0.20 + 0.10 * fling, -sg * (0.16 * fling - 0.08 * grab), 0.0, 0.2)
	var bowl: Vector3 = f._on_chest(Vector3(-sg * 0.055 * H, -0.075 * H, 0.135 * H))
	f._hand(p, -sg, bowl + Vector3(-sg * 0.012 * H, -0.014 * H, 0), Vector3(sg * 0.55, 0.10, 0.80), Vector3(sg * 0.2, 1.0, -0.1), Vector3(-sg, -0.9, 0), "palm", "cup")
	var rest: Vector3 = f._on_chest(Vector3(sg * 0.10 * H, -0.07 * H, 0.18 * H))
	var out := Vector3(sg * 0.24 * H, float(f._hip_y) + 0.05 * H, 0.27 * H)
	var at := rest.lerp(bowl + Vector3(sg * 0.006, 0.045, 0) * H, grab).lerp(out, fling)
	f._hand(p, sg, at, Vector3(sg * 0.2 * fling - sg * 0.3 * grab, -0.7 * grab - 0.1, 0.8), Vector3(-sg * 0.3, -1.0 + 1.6 * fling, 0.1), Vector3(sg, -0.8, -0.3), "tips" if grab > 0.5 else "palm", "pinch" if fling < 0.35 else "open")
	p.prop = "bowl"
	p.prop_at = bowl
	p.prop_rot = Vector3.ZERO
	p.look = Vector2(0.15 * dir * fling, -0.50)
	p.smile = 0.60
	p.round = 0.7 * _beat(fmod(t, 5.8) / 5.8, 0.55, 0.60, 0.80, 0.86)       # 咕咕咕地唤
	p.brow_up = 0.35


# ======================================================================
# 喝豆浆、喝茶：两只手捧着吹一吹，抿一口，眯着眼哈一口气
# ======================================================================

func _drink(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	if f.place.has("seat"):
		f._pose_sit(p, false)
	else:
		f._stand(p, -float(dir) * 0.85, -float(dir))
	p.yaw = f._facing(dir * deg_to_rad(28.0))
	var u := fmod(t, 5.6)
	var blow := _beat(u, 0.3, 0.7, 1.7, 2.0)
	var sip := _beat(u, 1.9, 2.3, 3.0, 3.35)
	var ah := _beat(u, 3.3, 3.55, 4.6, 5.2)
	f._bend(p, 0.08 + 0.05 * blow - 0.06 * sip, 0.0, 0.0, 0.0)
	_add(p, "neck", Vector3(0.10 * blow - 0.02 * sip, 0, 0))
	_add(p, "head", Vector3(0.08 * blow - 0.12 * sip - 0.06 * ah, 0, 0.06 * dir * ah))
	var low: Vector3 = f._on_chest(Vector3(0, -0.010 * H, 0.155 * H))
	var lip: Vector3 = f._on_head(Vector3(0, -0.98 if f._fit.get("flat", false) else -0.86, 1.36))
	var at := low.lerp(lip + Vector3(0, -0.028 * H, 0.030 * H), 0.55 * blow).lerp(lip + Vector3(0, -0.020 * H, 0.012 * H), sip)
	for sg: float in [1.0, -1.0]:
		f._hand(p, sg, at + Vector3(sg * 0.034 * H, 0.004 * H, 0.0), Vector3(-sg * 0.45, 0.35, 0.80), Vector3(-sg * 0.95, 0.15, -0.1), Vector3(sg, -1.0, 0.0), "palm", "cup")
	p.prop = "cup"
	p.prop_at = at
	p.prop_rot = Vector3(-0.55 * sip, 0, 0)
	_add(p, "cl_l", Vector3(0, 0, 0.14 * ah))
	_add(p, "cl_r", Vector3(0, 0, -0.14 * ah))
	p.round = 0.9 * blow
	p.open = 0.18 * blow + 0.30 * _beat(u, 3.35, 3.5, 3.9, 4.2)
	p.blink = 0.9 * sip
	p.smile = 0.35 + 0.55 * ah
	p.happy = 0.95 * ah * (1.0 if _girl() or f.stage in ["childhood", "old"] else 0.4)
	p.brow_up = 0.35 * ah + 0.25 * blow
	p.look = Vector2(0, -0.45 * blow)


# ======================================================================
# 棉花糖：举着端详，歪头咬一口，嘴边一圈，舔一下
# ======================================================================

func _candy(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	f._stand(p, -float(dir) * 0.9, -float(dir))
	p.yaw = dir * deg_to_rad(26.0)
	var sg := -1.0 if dir > 0 else 1.0
	var u := fmod(t, 4.2)
	var bite := _beat(u, 1.1, 1.5, 1.9, 2.2)
	var yum := _beat(u, 2.1, 2.35, 3.4, 3.9)
	var far: Vector3 = f._on_chest(Vector3(sg * 0.215 * H, 0.040 * H, 0.165 * H))
	var near: Vector3 = f._on_head(Vector3(sg * 0.42, -1.85, 1.75))
	var at := far.lerp(near, bite)
	f._hand(p, sg, at, Vector3(-sg * 0.65, 0.40, 0.60), Vector3(-sg * 0.65, -0.1, -0.70), Vector3(sg, -1.0, -0.1), "grip", "hold")
	p.prop = "candy"
	p.prop_at = at
	p.prop_rot = Vector3(0.10 - 0.35 * bite, 0, sg * (-0.10 + 0.22 * bite))
	_add(p, "neck", Vector3(0.10 * bite, 0, 0))
	_add(p, "head", Vector3(0.04 * bite - 0.05 * yum, -0.10 * sg * 0.0, sg * (0.10 * bite - 0.10 * yum)))
	p.open = 0.65 * _beat(u, 1.2, 1.45, 1.6, 1.75) + 0.10 * absf(sin(t * 8.0)) * yum
	p.happy = yum
	p.smile = 0.55 + 0.45 * yum
	p.brow_up = 0.55
	p.wide = 0.3 * (1.0 - bite) * (1.0 - yum)
	p.look = Vector2(-sg * 0.30, 0.05).lerp(Vector2(-sg * 0.1, -0.2), bite)
	_add(p, "cl_l", Vector3(0, 0, 0.16 * yum))
	_add(p, "cl_r", Vector3(0, 0, -0.16 * yum))


# ======================================================================
# 照相：两秒一个姿势，换得脆、停得住；咔嚓那一下眼睛可别闭
# ======================================================================

func _photo(p: Dictionary, t: float, dir: int) -> void:
	var poses := _album()
	var i := int(floor(t / 2.2))
	var rows := [[0.0, 0.0, poses[posmod(i - 1, poses.size())], "ease"], [0.02, 0.22, poses[i % poses.size()], "back"]]
	f._crisp = true
	f._actor().perform(p, rows, fmod(t, 2.2) if i > 0 else 1.0, dir)
	p.yaw = dir * deg_to_rad(12.0)
	p.look = Vector2(-0.08 * dir, 0.03)
	p.blink = 0.0


## 两个人的册子错开着排：并排照相，同一刻不摆同一个姿势
func _album() -> Array:
	var girl: bool = f.role == "mei"
	match f.stage:
		"childhood":
			return ["ha", "@vee", "@spin_end", "@salute"] if girl else ["@vee", "@nape", "@salute", "yes_end"]
		"old":
			return ["pop", "@vee"] if girl else ["@vee", "slouch"]
		"middle":
			return ["pop", "@vee", "peek"] if girl else ["slouch", "@collar_end", "@vee"]
	return ["pop", "@vee", "@salute", "peek"] if girl else ["@vee", "slouch", "@nape" if f.stage == "young" else "fringe", "@salute"]


# ======================================================================
# 看戏、看热闹：伸着脖子看，看到好处使劲拍巴掌
# ======================================================================

func _cheer(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	f._pose_gaze(p, t, dir)
	var u := fmod(t, 7.0)
	var clap := _beat(u, 2.6, 3.0, 5.0, 5.5)
	var peer := _beat(u, 0.6, 1.0, 2.0, 2.5)
	if peer > 0.0 and not f.place.has("seat"):
		# 前头有人挡着：踮脚，左右找空子
		for n: String in ["l", "r"]:
			p["an_" + n] = (p.get("an_" + n, Vector3.ZERO) as Vector3) + Vector3(0.30 * peer, 0, 0)
			p["ft_" + n] = (p.get("ft_" + n, Vector3.ZERO) as Vector3) + Vector3(-0.30 * peer, 0, 0)
		p.y = float(p.y) + 0.014 * H * peer
		_add(p, "chest", Vector3(0, 0, 0.10 * sin(t * 2.4) * peer))
		_add(p, "neck", Vector3(-0.08 * peer, 0, 0))
	if clap > 0.0 and not f.place.has("rail"):
		var beat := absf(sin(t * 11.0))
		for sg: float in [1.0, -1.0]:
			var at: Vector3 = f._on_chest(Vector3(sg * (0.006 + 0.060 * beat) * H, 0.045 * H + (0.010 if sg > 0.0 else -0.004) * H, 0.165 * H))
			f._hand(p, sg, at, Vector3(-sg * 0.30, 0.80, 0.50), Vector3(-sg, 0.1 * sg, -0.05), Vector3(sg, -0.85, 0.0), "palm", "flat", clap)
		_add(p, "chest", Vector3(0.02 * beat * clap, 0, 0))
	p.smile = 0.35 + 0.60 * clap
	p.open = 0.45 * clap
	p.happy = 0.55 * clap
	p.brow_up = 0.3 + 0.5 * maxf(clap, peer)
