extends RefCounted
## 音乐那一路里手上没琴、或者琴不一样的几样：站着唱歌、带人合唱、伏在本子上写歌、拉二胡。弹琴、弹吉他在 pursuit3d.gd。
## 花样也在 pursuit3d.gd 的 DECK 里发牌，这里只管怎么摆（docs/MOTION.md「一直做一件事」）
const ALL := ["sing", "lead", "score", "huqin"]
const LINE := 8.0        ## 一句八拍
## 一句里手怎么走：叠在身前、按着胸口、往外递、两手摊开、抬手够高的、跟着拍子轻轻点
const WAYS := ["clasp", "heart", "offer", "both", "offer", "high", "beat"]

var f: Node3D
var pursuit: RefCounted      ## pursuit3d.gd，发牌的在那边


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	call("_" + what, p, t, dir)


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


func _girl() -> bool:
	return pursuit._girl()


# ======================================================================
# 站着唱：一句一口气。先吸（肩不耸，胸口打开、眉毛抬起来），再一个字一个字往外送，句尾拖长了收
# ======================================================================

func _sing(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("sing", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var old: bool = f.stage == "old"
	var free := smoothstep(0.15, 0.70, f.skill)       # 放得开几分：生手手没处搁，老盯着词
	var bps := lerpf(1.25, 1.45, f.skill) * (0.84 if old else 1.0)
	var b := t * bps
	var line := int(floorf(b / LINE))
	var q := fposmod(b, LINE) / LINE                  # 这一句唱到哪儿，前一成半是吸气
	var draw := _beat(q, 0.0, 0.09, 0.11, 0.19)
	var voice := _beat(q, 0.13, 0.20, 0.93, 0.99)
	var hold := _beat(q, 0.66, 0.74, 0.90, 0.98)       # 长音
	var peak := sin(PI * smoothstep(0.12, 1.0, q))
	var quiet := e if what in ["crack", "learn", "bow"] else 0.0
	var side := 1.0 if line % 2 == 0 else -1.0
	var was := -side
	var lean := lerpf(was, side, smoothstep(0.0, 0.30, q))
	f._stand(p, lean * lerpf(0.35, 0.75, free), -fd, 1.10)
	p.yaw = f._facing(dir * deg_to_rad(20.0))
	var pulse := cos(b * TAU)
	f._bend(p, -0.045 - 0.075 * draw - 0.055 * hold * free + 0.012 * pulse, 0.07 * lean * free, 0.030 * lean * free, 0.4)
	_add(p, "cl_l", Vector3(0, 0, 0.03 * draw + 0.10 * draw * (1.0 - free)))
	_add(p, "cl_r", Vector3(0, 0, -0.03 * draw - 0.10 * draw * (1.0 - free)))
	_add(p, "neck", Vector3(-0.05 * draw - 0.11 * hold * free + 0.020 * pulse * voice, -fd * 0.05 + 0.10 * lean * free, 0.07 * lean * free))
	# 手：生手拿着歌词本；熟手空着手，一句换一种
	var sheet := 1.0 if f.skill < 0.35 else 0.0
	if sheet > 0.5:
		_sheet(p, t, 0.0)
	else:
		_arms(p, _way(line - 1), 1.0, 1.0, near(line - 1), t, b)
		_arms(p, _way(line), smoothstep(0.0, 0.26, q), peak, near(line), t, b)
	# 嘴：一拍两个字，张合有大有小；长音拖着，圆一阵扁一阵
	var word := b * 2.0
	var k := int(floorf(word))
	var tall := 0.45 + 0.35 * absf(sin(k * 2.63 + 0.7)) if k % 7 != 6 else 0.12
	var bite := sin(PI * clampf((word - k) / 0.86, 0.0, 1.0))
	p.open = maxf(0.28 * draw, voice * lerpf(tall * bite, 0.72 + 0.05 * sin(t * 34.0), hold))
	p.round = voice * lerpf(0.7 * maxf(0.0, sin(k * 1.9)), 0.45, hold) + 0.25 * draw
	p.blink = 0.95 * hold * smoothstep(0.35, 0.8, f.skill) * (1.0 if line % 3 != 1 else 0.15)
	p.brow_up = 0.45 * draw + (0.20 + 0.45 * hold) * free
	p.brow_knit = 0.30 * hold * free + 0.25 * (1.0 - free) * voice
	p.smile = lerpf(0.10, 0.34, free) + 0.30 * _beat(q, 0.94, 0.98, 1.0, 1.01)
	if sheet > 0.5:
		var up := _beat(fmod(t, 7.4), 5.0, 5.5, 6.4, 6.9)      # 隔一阵抬头看一眼
		_add(p, "neck", Vector3(0.20 - 0.20 * up, 0, 0))
		p.look = Vector2(0.22 - 0.44 * q, -0.55).lerp(Vector2(-fd * 0.15, 0.05), up)
	else:
		p.look = Vector2(-fd * 0.10 + 0.22 * lean, 0.06 + 0.10 * hold)
	match what:
		"crack":
			# 唱劈了：猛地一缩，捂着嗓子咳两下，不好意思地笑
			var ouch := _beat(u, 0.05, 0.20, 0.7, 1.1)
			var hem := _beat(u, 0.9, 1.3, 2.4, 2.9)
			var cough := hem * maxf(0.0, sin(u * 13.0))
			pursuit._to(p, -1.0, hem, f._on_head(Vector3(-0.10, -1.42, 0.98)), Vector3(0.62, 0.62, -0.25), Vector3(0.10, 0.20, -1.0), Vector3(-0.8, -1.0, 0.2), "palm", "cup")
			f._bend(p, 0.13 * ouch + 0.05 * cough, 0, 0, 0.3)
			_add(p, "neck", Vector3(0.14 * hem + 0.05 * cough, fd * 0.22 * hem, 0.10 * ouch))
			p.open = lerpf(float(p.open), 0.30 * cough, e)
			p.blink = maxf(0.9 * ouch, 0.5 * cough)
			p.squint = 0.7 * ouch
			p.brow_knit = 0.5 * maxf(ouch, cough)
			p.smile = lerpf(-0.15, 0.75, smoothstep(2.3, 2.9, u))
			p.flush = 0.7 * e
		"high":
			# 顶上去的高音：吸足一口，身子往后仰，胳膊一路举上去，到头攥住了收
			var up := smoothstep(0.6, 1.8, u) * (1.0 - smoothstep(4.3, 4.9, u))
			var shut := smoothstep(3.95, 4.15, u)
			pursuit._to(p, -fd, up * e, f._on_chest(Vector3(-fd * 0.200, 0.215 - 0.060 * shut, 0.140) * H), Vector3(-fd * 0.35, 0.90, 0.25), Vector3(fd * 0.55, 0.35, 0.70), Vector3(-fd, -0.6, -0.1), "palm", "fist" if shut > 0.5 else "open")
			pursuit._to(p, fd, up * e, f._on_chest(Vector3(fd * 0.018, -0.010, 0.100) * H), Vector3(-fd * 0.85, 0.35, -0.10), Vector3(0, 0, -1), Vector3(fd, -0.8, -0.1), "palm", "drape")
			f._bend(p, -0.14 * up, 0.0, -fd * 0.05 * up, 0.5)
			var out := _beat(u, 0.75, 1.0, 4.05, 4.2)
			p.open = lerpf(float(p.open), maxf(0.25 * _beat(u, 0.2, 0.4, 0.55, 0.7), 0.86 * out), e)
			p.round = lerpf(float(p.round), 0.30, e)
			p.blink = 0.95 * out
			p.brow_up = lerpf(float(p.brow_up), 0.85, e)
			p.brow_knit = 0.55 * out
			p.smile = lerpf(float(p.smile), 0.70, smoothstep(4.2, 4.6, u))
		"ear":
			# 捂着一只耳朵听自己准不准，另一只手一高一低比着音
			var step := floorf(u * 1.6)
			var tone := lerpf(sin((step - 1.0) * 1.9), sin(step * 1.9), smoothstep(0.0, 0.25, u * 1.6 - step))
			pursuit._to(p, fd, e, f._on_head(Vector3(fd * 1.02, -0.18, 0.10)), Vector3(fd * 0.10, 0.88, -0.35), Vector3(-fd * 1.0, 0.0, 0.1), Vector3(fd * 1.0, -0.6, 0.35), "palm", "cup")
			if sheet < 0.5:
				pursuit._to(p, -fd, e, f._on_chest(Vector3(-fd * 0.090, -0.045 + 0.060 * tone, 0.190) * H), Vector3(fd * 0.45, 0.10, 0.88), Vector3(0, -1.0, 0.1), Vector3(-fd, -0.8, 0.0), "palm", "flat")
			_add(p, "neck", Vector3(0.04 * e, 0.0, -fd * 0.14 * e))
			p.blink = 0.85 * _beat(u, 0.8, 1.1, 3.6, 4.1)
			p.brow_knit = 0.35 * e
			p.brow_up = 0.30 * maxf(0.0, tone) * e
		"learn":
			# 忘词了：眼睛往上翻着想，手指头转两圈，想起来了
			var think := _beat(u, 0.3, 0.7, 2.4, 2.8)
			if sheet < 0.5:
				pursuit._to(p, -fd, e, f._on_head(Vector3(-fd * (0.86 + 0.10 * sin(u * 7.0)), 0.42 + 0.10 * cos(u * 7.0), 0.92)), Vector3(fd * 0.20, 0.92, -0.10), Vector3(fd * 0.8, 0.0, -0.5), Vector3(-fd, -0.8, 0.2), "tips", "point")
			_add(p, "neck", Vector3(-0.12 * think, -fd * 0.18 * think, fd * 0.12 * think))
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.45, 0.50), think)
			p.open = lerpf(float(p.open), 0.10 + 0.35 * _beat(u, 2.6, 2.8, 3.1, 3.4), e)
			p.round = lerpf(float(p.round), 0.5 * think, e)
			p.press = 0.5 * _beat(u, 0.5, 0.8, 1.6, 2.0)
			p.brow_up = lerpf(float(p.brow_up), 0.7, e)
			p.smile = lerpf(0.05, 0.75, smoothstep(2.6, 3.0, u))
		"bow":
			# 唱完一段鞠一躬，直起身来笑
			var down := _beat(u, 0.5, 1.2, 1.7, 2.5)
			for sg: float in [1.0, -1.0]:
				_to_clasp(p, sg, e)
			f._bend(p, 0.62 * down, 0, 0, 0.35)
			p.open = lerpf(float(p.open), 0.0, e)
			p.blink = maxf(float(p.blink) * (1.0 - e), 0.6 * down)
			p.smile = lerpf(float(p.smile), 0.85, e)
			p.happy = 0.65 * _beat(u, 2.2, 2.6, 3.4, 3.8)
			p.look = (p.look as Vector2).lerp(Vector2(0, -0.1), e)


## 第几句用哪种手势；同一种不连着来
func _way(line: int) -> String:
	var n := WAYS.size()
	var one := posmod(line * 3 + (2 if _girl() else 0), n)
	return WAYS[one]


## 这一句用哪只手
func near(line: int) -> float:
	return -1.0 if posmod(line, 4) < 2 else 1.0


func _to_clasp(p: Dictionary, sg: float, e: float) -> void:
	var H: float = f.height
	pursuit._to(p, sg, e, f._on_chest(Vector3(sg * 0.010, -0.150 + 0.008 * sg, 0.128 + 0.014 * maxf(sg, 0.0)) * H), Vector3(-sg * 0.88, -0.10, 0.30), Vector3(0, -0.15, -1.0), Vector3(sg, -0.7, -0.1), "palm", "drape")


## 一种手势摆 e 分。g 是这一句使到几分劲；sg 出哪只手
func _arms(p: Dictionary, way: String, e: float, g: float, sg: float, t: float, b: float) -> void:
	var H: float = f.height
	var give := f._on_chest(Vector3(sg * (0.120 + 0.105 * g), -0.075 + 0.105 * g, 0.165 + 0.060 * g) * H) as Vector3
	var out := [Vector3(sg * lerpf(0.05, 0.45, g), 0.12 + 0.18 * g, 0.88), Vector3(-sg * 0.20, 1.0, 0.10), Vector3(sg, -1.0, -0.2)]
	match way:
		"clasp":
			for s: float in [1.0, -1.0]:
				_to_clasp(p, s, e)
		"heart":
			pursuit._to(p, sg, e, f._on_chest(Vector3(sg * 0.014, 0.004, 0.100) * H), Vector3(-sg * 0.85, 0.35, -0.10), Vector3(0, 0, -1), Vector3(sg, -0.8, -0.1), "palm", "drape")
			pursuit._to(p, -sg, e, f._on_hips(Vector3(-sg * 0.120, -0.055, 0.060) * H), Vector3(-sg * 0.12, -0.95, 0.20), Vector3(sg * 0.9, 0.0, 0.1), Vector3(-sg * 0.6, 0.0, -0.8), "palm", "soft")
		"offer":
			pursuit._to(p, sg, e, give, out[0], out[1], out[2], "palm", "soft")
			pursuit._to(p, -sg, e, f._on_chest(Vector3(-sg * 0.030, -0.135, 0.125) * H), Vector3(sg * 0.85, 0.05, 0.40), Vector3(0, 0.1, -1.0), Vector3(-sg, -0.8, -0.1), "palm", "drape")
		"both":
			for s: float in [1.0, -1.0]:
				pursuit._to(p, s, e, f._on_chest(Vector3(s * (0.075 + 0.150 * g), -0.100 + 0.090 * g, 0.185 + 0.020 * g) * H), Vector3(s * lerpf(-0.25, 0.50, g), 0.15 + 0.15 * g, 0.85), Vector3(-s * 0.25, 1.0, 0.10), Vector3(s, -1.0, -0.2), "palm", "soft")
		"high":
			pursuit._to(p, sg, e, f._on_chest(Vector3(sg * (0.150 + 0.045 * g), -0.040 + 0.215 * g, 0.175) * H), Vector3(sg * 0.25, 0.30 + 0.60 * g, 0.75 - 0.50 * g), Vector3(-sg * 0.65, 0.60, 0.40), Vector3(sg, -0.9, -0.1), "palm", "open")
			pursuit._to(p, -sg, e, f._on_chest(Vector3(-sg * 0.016, -0.020, 0.100) * H), Vector3(sg * 0.85, 0.35, -0.10), Vector3(0, 0, -1), Vector3(-sg, -0.8, -0.1), "palm", "drape")
		"beat":
			var tap := exp(-3.0 * fposmod(b, 1.0))
			pursuit._to(p, sg, e, f._on_chest(Vector3(sg * 0.115, -0.085 - 0.020 * tap, 0.185) * H), Vector3(-sg * 0.10, 0.25 - 0.35 * tap, 0.92), Vector3(-sg * 0.55, -0.75, 0.1), Vector3(sg, -1.0, -0.1), "palm", "soft")
			pursuit._to(p, -sg, e, f._on_hips(Vector3(-sg * 0.120, -0.055, 0.060) * H), Vector3(-sg * 0.12, -0.95, 0.20), Vector3(sg * 0.9, 0.0, 0.1), Vector3(-sg * 0.6, 0.0, -0.8), "palm", "soft")


## 两手捧着歌词本
func _sheet(p: Dictionary, t: float, low: float) -> void:
	var H: float = f.height
	var at: Vector3 = f._on_chest(Vector3(0, -0.055 - 0.04 * low, 0.200) * H)
	var wd: float = float(f._spec.hr) * 0.78
	for sg: float in [1.0, -1.0]:
		f._hand(p, sg, at + Vector3(sg * wd, -0.028 * H, 0.0), Vector3(-sg * 0.45, 0.55, 0.70), Vector3(-sg * 0.35, 0.80, -0.50), Vector3(sg * 0.8, -1.0, -0.1), "palm", "cup")
	p.leaf = -1.0
	p.prop = "book"
	p.prop_at = at
	p.prop_rot = Vector3(0.72 + 0.02 * sin(t), 0, 0)


# ======================================================================
# 带人合唱：右手打四拍（下、里、外、上），点子落在一条平线上再弹起来；左手不跟着打，管进来、大声、收住
# ======================================================================

const FOUR := [Vector2(0.115, 0.165), Vector2(0.060, 0.055), Vector2(0.205, 0.060), Vector2(0.120, 0.215)]      ## 每一拍弹起来到哪儿（靠外多少，多高）
const FLOOR := [Vector2(0.115, -0.035), Vector2(0.050, -0.025), Vector2(0.215, -0.025), Vector2(0.135, -0.015)]   ## 每一拍点在哪儿

func _lead(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("lead", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var b := t * (1.30 if f.stage != "old" else 1.12)
	var line := int(floorf(b / 16.0))
	var big := 0.62 + 0.38 * sin(PI * fposmod(b, 16.0) / 16.0)      # 一段四小节，越唱越开，再收回来
	if what == "hush":
		big *= 1.0 - 0.55 * e
	elif what == "swell":
		big += 0.35 * e
	f._stand(p, 0.35 * sin(b * PI * 0.25), -fd, 1.15)
	p.yaw = f._facing(dir * deg_to_rad(30.0))
	var k := int(floorf(fposmod(b, 4.0)))
	var v := fposmod(b, 1.0)
	var from: Vector2 = FOUR[k]
	var to: Vector2 = FLOOR[(k + 1) % 4]
	var here: Vector2 = FLOOR[k]
	# 点下去弹起来快，悬一下，再落下去越落越快
	var at := here.lerp(from, 1.0 - pow(1.0 - v / 0.42, 2.2)) if v < 0.42 else from.lerp(to, pow((v - 0.42) / 0.58, 2.1))
	var mid := Vector2(0.125, 0.060)
	at = mid + (at - mid) * big
	var hit := exp(-6.0 * v)
	f._bend(p, 0.02 + 0.030 * hit, 0.05 * sin(b * PI * 0.5), 0.02 * sin(b * PI * 0.25), 0.4)
	_add(p, "neck", Vector3(0.05 * hit, 0.12 * sin(b * PI * 0.125), 0))
	var grip: Vector3 = f._on_chest(Vector3(-at.x, at.y, 0.205) * H)
	f._hand(p, -1.0, grip, Vector3(0.10, 0.30 - 0.35 * hit, 0.90), Vector3(0.20, -0.95, 0.10), Vector3(-1.0, -0.7, 0.0), "pinch", "pinch")
	p.tool = "baton"
	p.stick_at = grip
	p.stick_tip = grip + Vector3(0.10, 0.42 - 0.30 * hit, 0.80) * 0.2 * H
	# 左手：平常搁在腰前头等着，一段里头托一把、点一个声部进来
	var part := fposmod(b, 16.0)
	var cue := _beat(part, 3.0, 3.8, 4.4, 5.6)
	var lift := _beat(part, 7.0, 9.0, 12.5, 14.0)
	f._hand(p, 1.0, f._on_chest(Vector3(0.060, -0.120, 0.135) * H), Vector3(-0.75, 0.10, 0.55), Vector3(-0.1, -0.6, -0.8), Vector3(1.0, -0.8, -0.1), "palm", "soft")
	pursuit._to(p, 1.0, cue, f._on_chest(Vector3(0.155, 0.075, 0.250) * H), Vector3(0.10, 0.10, 0.95), Vector3(-0.4, -0.6, 0.3), Vector3(1.0, -0.8, -0.1), "palm", "point" if line % 2 == 0 else "open")
	pursuit._to(p, 1.0, lift, f._on_chest(Vector3(0.165, lerpf(-0.08, 0.130, smoothstep(7.5, 12.0, part)), 0.205) * H), Vector3(-0.10, 0.30, 0.90), Vector3(-0.15, 1.0, 0.0), Vector3(1.0, -0.9, -0.1), "palm", "cup")
	# 嘴里跟着唱，眼睛扫着一排排的人
	p.open = 0.18 + 0.34 * absf(sin(b * PI)) * big
	p.round = 0.35 * maxf(0.0, sin(b * 1.3))
	p.brow_up = 0.25 + 0.45 * maxf(cue, lift)
	p.smile = 0.42
	p.look = Vector2(0.45 * sin(b * PI * 0.125) + 0.3 * cue, 0.05)
	match what:
		"hush":
			# 轻一点：左手手心朝下往下压，猫着腰，手指头挡在嘴边
			var sh := _beat(u, 1.4, 1.8, 2.9, 3.4)
			pursuit._to(p, 1.0, e, f._on_chest(Vector3(0.140, 0.030 - 0.090 * smoothstep(0.3, 1.3, u), 0.215) * H), Vector3(-0.10, 0.15, 0.95), Vector3(0, -1, 0.1), Vector3(1.0, -0.6, 0.0), "palm", "flat")
			pursuit._to(p, 1.0, sh, f._on_head(Vector3(0.06, -0.86, 1.30)), Vector3(-0.20, 0.95, -0.05), Vector3(-0.9, 0.0, -0.2), Vector3(0.8, -1.0, 0.1), "tips", "point")
			f._bend(p, 0.16 * e, 0, 0, -0.3)
			p.round = maxf(float(p.round), 0.75 * sh)
			p.open = lerpf(float(p.open), 0.12, e)
			p.brow_up = 0.8 * e
		"swell":
			# 都起来：两只胳膊往外往上推开，挺着胸
			pursuit._to(p, 1.0, e, f._on_chest(Vector3(0.200, 0.020 + 0.130 * smoothstep(0.4, 2.0, u), 0.170) * H), Vector3(0.20, 0.65, 0.65), Vector3(-0.30, 0.85, 0.30), Vector3(1.0, -0.8, -0.1), "palm", "open")
			f._bend(p, -0.11 * e, 0, 0, 0.5)
			p.open = lerpf(float(p.open), 0.70, e)
			p.brow_up = 0.8 * e
			p.happy = 0.5 * e
		"cutoff":
			# 收：两只手画个小圈，一捏，全场没声了；屏一口气，松下来笑
			var ring := clampf((u - 0.5) / 0.7, 0.0, 1.0) * TAU
			var shut := smoothstep(1.15, 1.25, u)
			var c := Vector3(0.150 + 0.045 * sin(ring), 0.075 + 0.045 * cos(ring), 0.205)
			for sg: float in [1.0, -1.0]:
				pursuit._to(p, sg, e, f._on_chest(Vector3(sg * c.x, c.y - 0.13 * smoothstep(2.0, 2.8, u), c.z) * H), Vector3(-sg * 0.15, 0.40, 0.88), Vector3(-sg * 0.45, -0.75, 0.1), Vector3(sg, -0.8, -0.1), "pinch", "pinch" if shut > 0.5 or sg < 0.0 else "soft")
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + Vector3(0.10, 0.42, 0.80) * 0.2 * H
			p.open = lerpf(float(p.open), 0.45 * (1.0 - shut), e)
			p.press = 0.4 * _beat(u, 1.2, 1.4, 1.9, 2.3)
			p.smile = lerpf(0.2, 0.90, smoothstep(2.0, 2.6, u))
			p.happy = 0.7 * _beat(u, 2.1, 2.5, 3.1, 3.6)


# ======================================================================
# 写歌：伏在本子上写一句，抬头哼一遍，手在腿边敲着拍子；不对，划掉；对了，赶紧记下来
# ======================================================================

func _score(p: Dictionary, t: float, dir: int) -> void:
	if f.vs != null and is_instance_valid(f.vs) and f.vs.live == "score":
		_score_two(p, dir)
		return
	var fd := float(dir)
	var H: float = f.height
	var now: Dictionary = pursuit._now("score", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	f._pose_write(p, t if what == "" else t - fmod(t + 2.0, 11.0), dir)       # 演花样的时候别又去想
	var pad: Vector3 = p.prop_at
	var way := Basis.from_euler(p.prop_rot)
	# 嘴里老哼着，脚尖点着拍子
	var b := t * 1.5
	var hum := _beat(fmod(t, 6.0), 0.6, 1.0, 3.6, 4.2)
	_add(p, "neck", Vector3(0.035 * cos(b * TAU) * hum, 0, 0.05 * sin(b * PI) * hum))
	p.press = 0.35 * hum
	p.brow_up = 0.25 * hum
	if f.place.has("seat"):
		_add(p, "ft_r", Vector3(-0.30 * absf(sin(b * PI)) * hum, 0, 0))
	var lap: Vector3 = pad + way * (Vector3(-0.050, 0.030, -0.040) * H)
	match what:
		"hum":
			# 哼一遍：闭着眼，头跟着旋律走，空着的手在半空一高一低地比
			var step := floorf(u * 2.0)
			var tone := lerpf(sin((step - 1.0) * 2.3), sin(step * 2.3), smoothstep(0.0, 0.22, u * 2.0 - step))
			pursuit._to(p, 1.0, e, f._on_chest(Vector3(0.115 + 0.018 * sin(u * 1.4), 0.010 + 0.055 * tone, 0.190) * H), Vector3(-0.25, 0.15, 0.92), Vector3(0, -1.0, 0.1), Vector3(1.0, -0.8, 0.0), "palm", "soft")
			f._bend(p, -0.17 * e, 0.05 * e * sin(u * 1.5), 0.04 * e * sin(u * 1.5), 0.6)
			_add(p, "neck", Vector3(-0.20 * e, 0.08 * e * sin(u * 1.5), 0.10 * e * sin(u * 1.5)))
			p.blink = 0.95 * _beat(u, 0.7, 1.1, 4.2, 4.8)
			p.open = e * (0.10 + 0.20 * absf(sin(u * TAU)))
			p.round = 0.5 * e
			p.press = 0.0
			p.brow_up = 0.35 * e + 0.25 * maxf(0.0, tone) * e
			p.smile = 0.35 * e
			p.look = (p.look as Vector2).lerp(Vector2(0, 0.05), e)
		"strike":
			# 不对：皱着眉一道一道划掉，笔一撂，揉揉眉心，再来
			var cut := _beat(u, 0.3, 0.6, 1.7, 2.0)
			var slash := sin(u * 17.0)
			var rub := _beat(u, 2.0, 2.5, 3.5, 4.0)
			pursuit._to(p, -1.0, cut, lap + way * (Vector3(0.028 * slash, 0.0, 0.0) * H), Vector3(0.55, -0.40, 0.68), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
			pursuit._to(p, -1.0, rub, f._on_head(Vector3(-0.05, 0.02 + 0.05 * sin(u * 9.0), 1.20)), Vector3(0.30, 0.85, -0.10), Vector3(0.4, 0.0, -0.9), Vector3(-0.8, -1.0, 0.2), "pinch", "pinch")
			p.pen_at = p.ik_at_r
			_add(p, "neck", Vector3(0.10 * rub, 0.10 * slash * cut * 0.4, 0))
			p.brow_knit = 0.75 * e
			p.smile = lerpf(0.0, -0.30, e)
			p.blink = 0.9 * rub
			p.press = 0.5 * cut
		"count":
			# 数拍子：笔杆在纸边上敲，一二三四，眼睛望着别处
			var tap := absf(sin(u * 1.5 * PI))
			pursuit._to(p, -1.0, e, lap + Vector3(-0.010, 0.016 + 0.030 * tap, -0.015) * H, Vector3(0.50, -0.20 + 0.25 * tap, 0.80), Vector3(0.70, -0.65, -0.1), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
			p.pen_at = p.ik_at_r
			_add(p, "neck", Vector3(-0.17 * e + 0.05 * (1.0 - tap) * e, -fd * 0.22 * e, 0.0))
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.40, 0.10), e)
			p.open = 0.16 * e * (1.0 - tap)
			p.smile = 0.12
		"aha":
			# 来了：眼睛一亮，赶紧低头记，记完举起来看看，笑
			var hit := _beat(u, 0.1, 0.3, 0.8, 1.2)
			var fast := _beat(u, 0.9, 1.2, 3.0, 3.3)
			var line := fposmod(u * 1.1, 1.0)
			pursuit._to(p, -1.0, fast, lap + way * (Vector3(0.045 - 0.075 * line + 0.005 * sin(u * 31.0), 0.004 * sin(u * 37.0), 0.0) * H), Vector3(0.55, -0.40, 0.68), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
			p.pen_at = p.ik_at_r
			f._bend(p, -0.16 * hit + 0.06 * fast, 0, 0, 0.8)
			var see := _beat(u, 3.2, 3.6, 4.4, 4.9)
			_add(p, "neck", Vector3(-0.10 * see, 0, 0.12 * see))
			p.wide = 0.8 * hit
			p.open = 0.40 * hit
			p.brow_up = 0.9 * hit + 0.3 * fast
			p.smile = lerpf(0.2, 0.90, maxf(hit * 0.6, see))
			p.happy = 0.7 * see


## 两个人凑一首：肩挨着肩坐着，本子垫在腿上，照一个钟走（vs_t），一轮 SONG 秒，一轮换一个人挑头。
## 各写各的 → 挑头的歪过身子点着 TA 的本子说这句，TA 顺着看 → 一起哼一遍，一边晃一边对着拍子 → TA 赶紧记，挑头的看着笑 → 肩膀轻轻撞一下
const SONG := 26.0
func _score_two(p: Dictionary, dir: int) -> void:
	var fd := float(dir)                            # TA 在哪一边
	var H: float = f.height
	var T: float = f.vs_t
	var u := fmod(T, SONG)
	var lead := (int(floorf(T / SONG)) % 2 == 0) == (dir > 0)
	var ask := _beat(u, 6.6, 7.6, 11.4, 12.2)
	var hum := _beat(u, 11.8, 12.8, 17.4, 18.2)
	var note := _beat(u, 17.8, 18.4, 22.0, 22.6)
	var bump := _beat(u, 22.6, 23.0, 23.2, 23.8)
	var glad := _beat(u, 22.8, 23.4, 25.2, 25.9)
	var had: Dictionary = f.place
	if not had.has("seat"):
		f.place = {"seat": (float(f._spec.shin) + float(f._spec.ankle)) * f.scale.x, "own": true}
	var own: float = 0.6 if dir > 0 else 4.1        # 写到哪儿、什么时候咬笔杆，两个人错开
	f._pose_write(p, (fmod(T, 5.6) if ask + hum + note > 0.01 else fmod(T + own, 5.6)), dir)
	f.place = had
	p.yaw = f._facing(fd * deg_to_rad(17.0))
	var pad: Vector3 = p.prop_at
	var way := Basis.from_euler(p.prop_rot)
	var lap: Vector3 = pad + way * (Vector3(-0.050, 0.030, -0.040) * H)
	var beat := T * 1.5
	var sway := sin(beat * PI * 0.5) * hum
	# 他那边的本子在哪儿：TA 上一帧摆的，换到我这边的坐标
	var his := pad + Vector3(fd * 0.32 * H, 0, 0)
	if f.vs._pose.has("prop_at") and f.is_inside_tree():
		his = (f.j.root as Node3D).global_transform.affine_inverse() * ((f.vs.j.root as Node3D).global_transform * (f.vs._pose.prop_at as Vector3))
	# 身子：说这句的时候挑头的探过去，听的往回让一点、头凑过来；一起哼的时候一个方向晃；最后撞一下肩膀
	var near := ask * (0.16 if lead else 0.05) + bump * (0.15 if lead else -0.04) + note * (0.09 if lead else 0.0) + hum * 0.04
	if f.stage == "old":
		near *= 0.7                                 # 老了背弯，头本来就往前，再凑这么近就碰上了
	f._bend(p, 0.05 * ask * float(lead) - 0.16 * hum, fd * 0.16 * ask * float(lead), -fd * near + 0.055 * sway, 0.45)
	var turn := ask * (0.30 if lead else 0.10) + note * (0.34 if lead else 0.0) + glad * 0.42 + hum * 0.22 * _beat(u, 14.6, 15.2, 16.6, 17.2)
	_add(p, "neck", Vector3(0.10 * ask * float(lead) - 0.10 * hum - 0.10 * glad + 0.04 * hum * cos(beat * TAU), fd * turn, -fd * 0.08 * (ask + note * float(lead)) + 0.07 * sway))
	_add(p, "ft_r", Vector3(-0.28 * absf(sin(beat * PI)) * hum, 0, 0))
	if lead:
		# 靠 TA 那边的手伸过去，在 TA 的本子上一下一下点着那一句
		var tap := 0.5 + 0.5 * sin(u * 7.0)
		var at := his + Vector3(-fd * 0.030, 0.030 + 0.012 * tap, 0.010) * H
		pursuit._to(p, fd, ask, at, Vector3(fd * 0.62, -0.46, 0.62), Vector3(-0.2 * fd, -0.85, 0.2), Vector3(fd, -0.7, -0.1), "pinch" if fd < 0.0 else "tips", "pinch" if fd < 0.0 else "point")
	else:
		# 听进去了：点头；记的时候笔走得飞快
		_add(p, "neck", Vector3(0.09 * ask * maxf(0.0, sin(u * 5.2)), 0, 0))
		var line := fposmod(u * 1.1, 1.0)
		pursuit._to(p, -1.0, note, lap + way * (Vector3(0.045 - 0.075 * line + 0.005 * sin(u * 31.0), 0.004 * sin(u * 37.0), 0.0) * H), Vector3(0.55, -0.40, 0.68), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
	# 一起哼：不靠着 TA 的那只手一高一低比着调子
	var step := floorf(u * 1.5)
	var tone := lerpf(sin((step - 1.0) * 2.3), sin(step * 2.3), smoothstep(0.0, 0.3, u * 1.5 - step))
	pursuit._to(p, -fd, hum, f._on_chest(Vector3(-fd * 0.125, 0.0 + 0.045 * tone, 0.185) * H), Vector3(fd * 0.25, 0.15, 0.92), Vector3(0, -1.0, 0.1), Vector3(-fd, -0.8, 0.0), "pinch" if fd > 0.0 else "palm", "pinch" if fd > 0.0 else "soft")
	p.pen_at = p.ik_at_r
	p.open = maxf(hum * (0.10 + 0.20 * absf(sin(beat * TAU * 0.5))), ask * float(lead) * 0.26 * absf(sin(u * 9.0)))
	p.round = 0.45 * hum
	p.brow_up = 0.45 * ask * float(lead) + 0.30 * hum + 0.4 * glad
	p.brow_knit = lerpf(float(p.brow_knit), 0.0, maxf(maxf(ask, hum), maxf(note * float(lead), glad)))
	p.smile = lerpf(0.10, 0.85, maxf(glad, maxf(note * float(lead) * 0.6, hum * 0.4)))
	p.happy = 0.8 * glad
	p.blink = 0.9 * hum * _beat(u, 13.0, 13.4, 14.2, 14.6)
	var see := Vector2(fd * 0.55, -0.55)             # 看 TA 的本子
	p.look = (p.look as Vector2).lerp(see, maxf(ask * float(lead), note * float(lead) * 0.8)).lerp(Vector2(fd * 0.15, 0.10), hum * 0.8).lerp(Vector2(fd * 0.70, 0.10), glad)


# ======================================================================
# 拉二胡：坐着，琴筒搁在左腿根，一只手按弦上下换把，一只手推弓拉弓。生手肩膀耸着、弓一顿一顿、头扎在琴上；老手身子跟着弓走
# ======================================================================

func _huqin(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var now: Dictionary = pursuit._now("huqin", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var well := smoothstep(0.15, 0.80, f.skill)
	f._pose_sit(p, false)
	p.yaw = f._facing(dir * deg_to_rad(20.0))
	var q := t * lerpf(1.55, 2.0, well)
	var bow := sin(q + 0.5 * sin(t * 0.7) * well)
	bow = lerpf(clampf(bow * 1.25, -1.0, 1.0) * 0.55 + 0.05 * signf(sin(q * 7.0)) * absf(cos(q)), bow, well)       # 生手只用当中那半截弓，走着走着打个顿
	if what == "train":
		bow = lerpf(bow, 0.35 * sin(u * lerpf(9.0, 30.0, smoothstep(0.4, 3.2, u))) - 0.2, e)
	elif what == "flub":
		bow *= 1.0 - _beat(u, 0.1, 0.25, 1.9, 2.5)
	var lap := Vector3(0.050 * H, float(p.y) + float(f._hip_y) + float(f._spec.leg_r) * 1.05, 0.155 * H)
	f._bend(p, lerpf(0.20, 0.10, well) + 0.03 * bow * well, -0.07 * bow * well, 0.03 * bow * well - 0.05 * (1.0 - well), 0.0)
	_add(p, "cl_l", Vector3(0, 0, 0.17 * (1.0 - well)))
	_add(p, "cl_r", Vector3(0, 0, -0.09 * (1.0 - well)))
	_add(p, "head", Vector3(lerpf(0.20, 0.08, well), 0.05 * bow * well + 0.12 * (1.0 - well), 0.10 * well + 0.05 * sin(q * 0.5) * well))
	p.prop = "huqin"
	p.prop_at = lap
	p.prop_rot = Vector3(-0.10, 0, -0.06)
	var neck := Basis.from_euler(p.prop_rot) * Vector3.UP
	# 按弦的手：在琴杆上换把，揉弦时腕子抖。生手就在一个把位上，换把一步一停
	var slide := 0.5 + 0.5 * sin(t * 0.9)
	slide = lerpf(0.75 + 0.25 * signf(sin(t * 0.6)) * smoothstep(0.0, 0.25, absf(sin(t * 0.6))), slide, well)
	if what == "deep":
		slide = lerpf(slide, 0.10 + 0.10 * sin(u * 1.1), e)
	var vib := 0.004 * H * sin(t * 30.0) * _beat(fmod(t, 3.0), 1.2, 1.5, 2.4, 2.8) * well
	f._hand(p, 1.0, lap + neck * ((0.235 + 0.060 * slide) * H + vib) + Vector3(0.010, 0, -0.010) * H, Vector3(-0.75, 0.25, 0.50), Vector3(-0.35, 0.0, -0.75), Vector3(1.0, -1.0, 0.0), "grip", "cup")
	# 弓：横着在琴筒上头，手在右边推来拉去；生手的弓走不直，一头翘一头沉
	var frog := lap + Vector3((-0.135 - 0.095 * (0.5 + 0.5 * bow)) * H, (0.050 + 0.012 * sin(q) * (1.0 - well)) * H, 0.030 * H)
	f._hand(p, -1.0, frog, Vector3(0.80, -0.25, 0.35), Vector3(0.25, 0.85, -0.2), Vector3(-1.0, -0.6, -0.4), "pinch", "pinch")
	p.tool = "bow"
	p.stick_at = frog
	p.stick_tip = lap + Vector3(0.02 * H, 0.050 * H, 0.030 * H)
	p.blink = 0.75 * _beat(fmod(t, 6.5), 1.5, 2.2, 4.6, 5.2) * well
	p.brow_up = 0.35 * well
	p.brow_knit = lerpf(0.45, 0.15, well)
	p.smile = lerpf(0.0, 0.22, well)
	p.press = 0.35 * (1.0 - well)
	p.look = Vector2(0.10, -0.35).lerp(Vector2(0.35, -0.50), 1.0 - well)
	match what:
		"flub":
			# 吱的一声：肩膀一缩，龇牙，把弓毛瞅一眼，再来
			var ouch := _beat(u, 0.05, 0.2, 0.9, 1.3)
			_add(p, "cl_l", Vector3(0, 0, 0.16 * ouch))
			_add(p, "cl_r", Vector3(0, 0, -0.16 * ouch))
			_add(p, "neck", Vector3(-0.08 * ouch, -0.25 * _beat(u, 1.0, 1.4, 1.9, 2.4), 0.12 * ouch))
			p.squint = 0.85 * ouch
			p.brow_knit = maxf(float(p.brow_knit), 0.7 * ouch)
			p.smile = lerpf(float(p.smile), -0.30, ouch) + 0.5 * _beat(u, 1.6, 2.0, 2.9, 3.3)
			p.look = (p.look as Vector2).lerp(Vector2(-0.45, -0.45), _beat(u, 1.0, 1.4, 1.9, 2.4))
		"train":
			# 学火车：短弓越拉越快，身子跟着一颠一颠，得意地瞟一眼
			var go := smoothstep(0.4, 3.2, u) * e
			f._bend(p, 0.05 * e + 0.018 * go * sin(u * 30.0), 0, 0, 0.4)
			_add(p, "neck", Vector3(-0.12 * _beat(u, 3.2, 3.6, 4.4, 4.9), -0.25 * _beat(u, 3.2, 3.6, 4.4, 4.9), 0))
			p.look = (p.look as Vector2).lerp(Vector2(-0.30, 0.10), _beat(u, 3.2, 3.6, 4.4, 4.9))
			p.blink = 0.0
			p.round = 0.7 * _beat(u, 2.6, 2.9, 3.6, 3.9)
			p.open = 0.25 * float(p.round)
			p.smile = lerpf(float(p.smile), 0.80, e)
			p.brow_up = 0.6 * e
		"deep":
			# 拉到伤心处：手滑到低把，长弓，闭着眼，头慢慢仰起来
			f._bend(p, -0.10 * e, 0.05 * e * sin(u * 1.2), 0.04 * e * sin(u * 1.2), 0.5)
			_add(p, "neck", Vector3(-0.20 * _beat(u, 1.0, 2.2, 4.2, 5.4), 0.06 * e, 0.10 * e))
			p.blink = 0.95 * _beat(u, 0.6, 1.2, 4.8, 5.5)
			p.brow_knit = 0.45 * e
			p.brow_up = 0.65 * e
			p.smile = lerpf(float(p.smile), 0.02, e)
