extends RefCounted
## 「现在」（2010 年以后）街上的人手里忙什么：低头刷手机、举着手机说话、自拍、拍视频、拉着行李箱查路、送餐的拎着袋子找门牌。
## 谁在哪儿做哪样，看 town_folk.gd 的 NOW。数都是「身高的几分之几」，和 motion3d.gd 一个规矩。
## 低头多少、手机离眼睛多远照真人量过的（出处在 docs/MOTION.md「现在的街坊」）：站着刷手机脖子往前低三十七度、屏幕离眼睛三十来公分；
## 两只手拿比一只手离得远五公分。一直低头不好看也不真：十几秒抬一回头，看看路、看看人。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const ALL := ["scroll", "ring", "selfie", "film", "haul", "rider"]
const SCREEN := 19.0        ## 刷一轮几秒：滑着看、看乐了、抬头
const TALK := 16.0          ## 电话里你一句我一句，一轮几秒
const SHOT := 13.0          ## 自拍一轮：举起来、摆样子、按、放下来看


static func play(f: Node3D, p: Dictionary, what: String, t: float, home: float) -> void:
	match what:
		"scroll":
			_scroll(f, p, t, home)
		"ring":
			_ring(f, p, t, home)
		"selfie":
			_selfie(f, p, t, home)
		"film":
			_film(f, p, t, home)
		"haul":
			_haul(f, p, t, home)
		"rider":
			_rider(f, p, t, home)


static func _span(u: float, a: float, b: float, soft: float) -> float:
	return smoothstep(a - soft, a + soft, u) * (1.0 - smoothstep(b - soft, b + soft, u))


static func _sat(f: Node3D) -> bool:
	return f.place.has("seat")


## 站或者坐，两条腿交给老办法
static func _rest(f: Node3D, p: Dictionary, t: float, home: float, much := 0.85) -> void:
	if _sat(f):
		f._pose_sit(p, false)
	else:
		f._stand(p, home * (much - 0.10 * sin(t * 0.43)), home)


## 手机在 at，屏幕冲着 face（root 坐标），竖着拿；wide 横着拿
static func _phone(p: Dictionary, at: Vector3, face: Vector3, wide := false) -> void:
	var z := face.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	p.tool = "mobile"
	p.stick_at = at
	p.stick_tip = at + z * 0.1
	p.stick_way = b * Basis(Vector3.BACK, PI * 0.5) if wide else b


## 一只手端着手机（sg 哪只手）：手机躺在四根指头上，手心冲脸，拇指在屏幕上头
static func _cradle(f: Node3D, p: Dictionary, sg: float, at: Vector3, face: Vector3, w := 1.0) -> void:
	var H: float = f.height
	var z := face.normalized()
	f._hand_over(p, sg, at - z * 0.014 * H + Vector3(sg * 0.006, -0.020, 0.0) * H, Vector3(-sg * 0.42, 0.74, 0.52), (z + Vector3(-sg * 0.30, 0.0, 0.0)).normalized(), Vector3(sg * 0.75, -1.0, -0.25), "palm", "cup", w)


## 刷手机。三种拿法轮着来：一只手刷；一手端着一手点（上岁数的总这样，离得远、眯着眼）；两只手捧着打字
static func _scroll(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var old: bool = f.stage == "old"
	var clock: float = t + float(f._seed) * 5.0
	var u := fposmod(clock, SCREEN)
	var k := int(floor(clock / SCREEN)) + int(float(f._seed) * 10.0)
	var up := _span(u, 15.2, 18.1, 0.45)                       # 抬头看看
	var fun := _span(u, 8.4, 12.6, 0.5)                        # 刷着乐的了
	var way := 1 if old else k % 3
	var sg := -home                                            # 松的那条腿那边的手
	_rest(f, p, t, home)
	f._bend(p, 0.07 - 0.03 * up, 0.0, 0.0, 0.0)
	f._add(p, "neck", Vector3((0.36 if not old else 0.30) * (1.0 - up), 0.0, 0.03 * sin(t * 0.37)))
	f._add(p, "head", Vector3((0.26 if not old else 0.16) * (1.0 - up), 0.34 * up * sin(float(k) * 2.4 + 0.7), 0.0))
	f._add(p, "chest", Vector3(0.02 * fun * sin(t * 11.0), 0.0, 0.0))      # 乐得肩膀一颤一颤
	var far := (0.185 if way == 0 else 0.200) + (0.030 if old else 0.0)
	var at: Vector3 = f._on_chest(Vector3((-0.030 if way == 0 else -0.012) * -sg, (0.006 if not old else -0.010) - 0.045 * up + 0.004 * sin(t * 0.9), far) * H)
	var eye: Vector3 = f._on_head(Vector3(0.0, 0.0, 0.9))
	var face := (eye - at).normalized().lerp(Vector3(0.0, 0.9, -0.4).normalized(), 0.35 * up)
	_phone(p, at, face)
	# 划一下屏幕：看得快的一秒多一划，往上一撩
	var flick := _span(fposmod(t, 1.9), 0.25, 0.48, 0.10) * (1.0 - up)
	if way == 2:
		for q: float in [1.0, -1.0]:
			_cradle(f, p, q, at + Vector3(q * 0.014, -0.014 + 0.0022 * sin(t * 15.0 + q) * (1.0 - fun), 0.0) * H, face)
	else:
		_cradle(f, p, sg, at, face)
		if way == 0:
			if not _sat(f):
				f._stance(p, "pockets", home * 0.8)            # 那只手插着兜
				_cradle(f, p, sg, at, face)
				p["ik_at_" + ("l" if sg > 0.0 else "r")] += Vector3(0.0, 0.003 * flick, 0.0) * H
			else:
				f._hand(p, -sg, f._on_hips(Vector3(-sg * 0.055, 0.045, 0.150) * H), Vector3(sg * 0.5, -0.15, 0.85), Vector3(0, -1, 0), Vector3(-sg * 1.0, -0.2, -0.6), "palm", "drape")
		else:
			var side := Basis(Vector3.UP.cross(face).normalized(), face.cross(Vector3.UP.cross(face)).normalized(), face)
			var tap := at + side * Vector3(-sg * 0.006, -0.012 + 0.032 * flick, 0.010 + 0.016 * (1.0 - _span(fposmod(t, 1.9), 0.12, 0.60, 0.10))) * H
			var off: Vector3 = f._on_chest(Vector3(-sg * 0.085, -0.075, 0.150) * H)
			f._hand(p, -sg, tap.lerp(off, up), Vector3(sg * 0.62, 0.05, 0.62), Vector3(sg * 0.35, -0.55, 0.45), Vector3(-sg * 1.0, -0.75, -0.2), "tips", "point")
	p.look = Vector2(0.06 * sin(t * 0.8), -0.50).lerp(Vector2(0.20 * sin(float(k) * 2.4), 0.05), up)
	p.smile = 0.10 + 0.70 * fun + 0.10 * up
	p.squint = (0.45 if old else 0.10) * (1.0 - up) + 0.35 * fun
	p.brow_up = (0.35 if old else 0.0) * (1.0 - up) + 0.35 * _span(u, 7.6, 9.2, 0.3)
	p.brow_knit = 0.16 * (1.0 - fun) * (1.0 - up)
	p.open = 0.22 * fun * absf(sin(t * 5.5))


## 打电话：手机贴着耳朵，说的时候那只手比画、身子来回倒腿；听的时候点头、看地
static func _ring(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var clock: float = t + float(f._seed) * 4.0
	var u := fposmod(clock, TALK)
	var mine := _span(u, 0.9, 7.6, 0.5)                        # 我说
	var haha := _span(u, 10.6, 13.0, 0.35)                     # 那头说了句逗的
	var sg := -1.0
	var sway := sin(t * 0.55)
	if _sat(f):
		f._pose_sit(p, false)
	else:
		f._stand(p, clampf(sway * 1.5, -0.9, 0.9), home)       # 打电话的人站不住，慢慢来回倒腿
	f._bend(p, 0.05 + 0.04 * haha, 0.12 * sin(t * 0.33), 0.0, 0.2)
	f._add(p, "neck", Vector3(0.06 + 0.10 * (1.0 - mine) * absf(sin(t * 2.1)) * _span(fposmod(u, 3.0), 0.8, 1.7, 0.2), 0.20 * sin(t * 0.41), -sg * 0.10))
	var ear: Vector3 = f._on_head(Vector3(sg * 1.10, -0.10, 0.30))
	var z: Vector3 = (f._rel(f.j.head) as Transform3D).basis.orthonormalized() * Vector3(-sg * 1.0, 0.0, 0.10)
	_phone(p, ear, z)
	var up: Vector3 = (f._rel(f.j.head) as Transform3D).basis.orthonormalized() * Vector3(0.0, 0.94, -0.34)
	p.stick_way = Basis(up.cross(z).normalized(), (z.cross(up.cross(z))).normalized(), z.normalized())
	f._hand(p, sg, ear + Vector3(sg * 0.014, -0.014, 0.0) * H, (up + z * 0.15).normalized(), (z + Vector3(0.0, 0.0, -0.15)).normalized(), Vector3(sg * 0.30, -1.0, 0.45), "palm", "cup")
	if _sat(f):
		f._hand(p, -sg, f._on_hips(Vector3(-sg * 0.060, 0.045, 0.150) * H), Vector3(sg * 0.4, -0.15, 0.85), Vector3(0, -1, 0), Vector3(-sg * 1.0, -0.2, -0.6), "palm", "drape")
	else:
		# 另一只手：听的时候托着这边的胳膊肘，说起来往外送
		f._hand(p, -sg, f._on_chest(Vector3(sg * 0.062, -0.092, 0.125) * H), Vector3(sg * 0.95, 0.10, 0.10), Vector3(0.0, 0.80, -0.55), Vector3(-sg * 0.8, -1.0, 0.1), "palm", "drape")
	var beat := maxf(0.0, sin(t * 3.4))
	f._hand_over(p, -sg, f._on_chest(Vector3(-sg * (0.125 + 0.040 * beat), -0.060 + 0.030 * beat, 0.190) * H), Vector3(-sg * 0.30, 0.15, 0.90), Vector3(sg * 0.25, 0.95, 0.0), Vector3(-sg * 0.9, -0.9, -0.3), "palm", "cup", mine)
	var syl := absf(sin(t * 8.7)) * (0.45 + 0.55 * absf(sin(t * 2.3 + 0.4)))
	p.open = 0.40 * syl * mine + 0.45 * haha * absf(sin(t * 5.0))
	p.round = 0.5 * smoothstep(0.5, 0.9, sin(t * 3.7)) * mine
	p.smile = 0.25 + 0.65 * haha
	p.brow_up = 0.5 * beat * mine + 0.3 * haha
	p.look = Vector2(0.30 * sin(t * 0.41), -0.15 - 0.20 * (1.0 - mine) * (1.0 - haha))


## 自拍：胳膊伸直把手机举到斜上方，歪头比个耶，换个样子再来一张，放下来看看拍得怎么样
static func _selfie(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var u := fposmod(t + float(f._seed) * 3.0, SHOT)
	var hold := _span(u, 1.1, 8.6, 0.50)
	var two := smoothstep(4.5, 5.3, u) * hold                  # 第二个样子
	var sg := -1.0
	_rest(f, p, t, home, 0.95)
	f._bend(p, 0.05 - 0.09 * hold, 0.10 * hold, -0.05 * hold, 0.0)
	f._add(p, "neck", Vector3(0.34 * (1.0 - hold) - 0.04 * hold, 0.10 * hold, lerpf(0.14, -0.13, two) * hold))
	f._add(p, "head", Vector3(0.22 * (1.0 - hold) - 0.06 * hold, 0.0, lerpf(0.08, -0.08, two) * hold))
	var low: Vector3 = f._on_chest(Vector3(sg * 0.018, 0.004, 0.190) * H)
	var high: Vector3 = f._on_chest(Vector3(sg * 0.120, 0.175, 0.265) * H)
	var at := low.lerp(high, hold) + Vector3(0.0, 0.0, 0.5) * hold * (1.0 - hold) * 0.12 * H
	var eye: Vector3 = f._on_head(Vector3(0.0, 0.0, 0.9))
	var face := (eye - at).normalized()
	_phone(p, at, face)
	_cradle(f, p, sg, at, face)
	# 那只手：先比个耶搁在脸边上，第二张托着腮
	f._stance(p, "hang", home * 0.8)
	_cradle(f, p, sg, at, face)
	var vee: Vector3 = f._on_head(Vector3(-sg * 1.25, -0.55, 0.95))
	var chin: Vector3 = f._on_head(Vector3(-sg * 0.72, -0.98, 0.72))
	f._hand_over(p, -sg, vee.lerp(chin, two), Vector3(-sg * 0.18, 0.97, 0.10).lerp(Vector3(sg * 0.45, 0.85, 0.10), two), Vector3(0.0, 0.05, 1.0).slerp(Vector3(sg * 0.75, 0.45, -0.45).normalized(), two), Vector3(-sg * 0.8, -1.0, 0.0), "palm", "vee" if two < 0.5 else "soft", hold)
	p.look = Vector2(0.0, -0.45 * (1.0 - hold)) + Vector2(-0.10, 0.12) * hold
	var done := _span(u, 9.4, 12.4, 0.35)
	p.smile = 0.15 + 0.75 * hold * (1.0 - 0.4 * two) + 0.35 * done
	p.round = 0.5 * two
	p.brow_up = 0.45 * hold + 0.3 * done
	p.blink = 0.9 * _span(u, 8.95, 9.05, 0.06)


## 拍视频：两只手横端着手机，跟着慢慢扫过去，眼睛一会儿看屏幕一会儿看真的
static func _film(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var pan := sin(t * 0.46)
	var real := _span(fposmod(t, 8.0), 5.2, 6.8, 0.35)         # 从手机上头看一眼真的
	var old: bool = f.stage == "old"
	_rest(f, p, t, home, 0.6)
	f._bend(p, 0.03, 0.16 * pan, 0.0, 0.0)
	f._add(p, "neck", Vector3(0.10 - 0.12 * real, 0.05 * pan, 0.0))
	var at: Vector3 = f._on_chest(Vector3(0.0, (0.115 if not old else 0.095) + 0.003 * sin(t * 1.7), 0.235) * H)
	var eye: Vector3 = f._on_head(Vector3(0.0, 0.0, 0.9))
	var face := (eye - at).normalized()
	face = (face + Vector3(0.0, -face.y * 0.6, 0.0)).normalized()
	_phone(p, at, face, true)
	for sg: float in [1.0, -1.0]:
		f._hand(p, sg, at + Vector3(sg * 0.044, -0.006, 0.004) * H, Vector3(-sg * 0.35, 0.72, 0.55), Vector3(-sg * 0.90, 0.05, -0.30), Vector3(sg * 0.70, -1.0, 0.0), "pinch", "pinch")
	p.look = Vector2(0.0, -0.12 + 0.20 * real)
	p.smile = 0.30 + 0.35 * real
	p.squint = 0.35 * float(old) * (1.0 - real)
	p.brow_up = 0.35 * real


## 拉着行李箱查路：右手搭在拉杆上，左手看地图，抬头找路牌，又低头对一对
static func _haul(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var u := fposmod(t + float(f._seed) * 6.0, 14.0)
	var seek := _span(u, 5.8, 10.6, 0.5)
	var scan := sin((u - 5.8) * 1.5) * seek
	f._stand(p, home * (0.8 - 0.15 * sin(t * 0.4)), home)
	f._bend(p, 0.05, 0.14 * scan, 0.0, 0.0)
	f._add(p, "neck", Vector3(0.34 * (1.0 - seek) - 0.12 * seek, 0.30 * scan, 0.0))
	f._add(p, "head", Vector3(0.20 * (1.0 - seek) - 0.06 * seek, 0.18 * scan, 0.0))
	var at: Vector3 = f._on_chest(Vector3(0.030, 0.000 - 0.040 * seek, 0.190) * H)
	var eye: Vector3 = f._on_head(Vector3(0.0, 0.0, 0.9))
	var face := (eye - at).normalized().lerp(Vector3(0.0, 0.9, -0.4).normalized(), 0.4 * seek)
	_phone(p, at, face)
	_cradle(f, p, 1.0, at, face)
	var bar := Vector3(-0.150, 0.585, 0.015) * H               # 拉杆的横把
	f._hand(p, -1.0, bar + Vector3(0.0, 0.006, 0.0) * H, Vector3(0.10, -0.50, 0.85), Vector3(0.12, -0.86, -0.50), Vector3(-0.75, 0.1, -0.9), "grip", "hold")
	p.prop = "wheels"
	p.prop_at = bar
	p.prop_rot = Vector3.ZERO
	p.look = Vector2(0.0, -0.45).lerp(Vector2(0.45 * scan, 0.15), seek)
	p.brow_knit = 0.30 * (1.0 - seek)
	p.brow_up = 0.45 * seek
	p.smile = 0.10 + 0.25 * _span(u, 10.2, 12.0, 0.4)


## 送餐的：左手拎着餐袋，右手看单子；抬头对门牌，没找着，低头再看；看一眼钟点，脚底下着急
static func _rider(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var u := fposmod(t + float(f._seed) * 6.0, 15.0)
	var seek := _span(u, 4.0, 7.4, 0.35)
	var bag := _span(u, 10.2, 12.6, 0.40)                      # 把袋子提起来看看洒没洒
	var scan := sin((u - 4.0) * 1.9) * seek
	f._stand(p, clampf(1.6 * sin(t * 0.72), -0.9, 0.9), home, 1.1)
	f._bend(p, 0.06 + 0.05 * bag, 0.12 * scan + 0.10 * bag, 0.0, 0.0)
	f._add(p, "neck", Vector3(0.32 * (1.0 - seek) - 0.16 * seek, 0.28 * scan + 0.22 * bag, 0.0))
	f._add(p, "head", Vector3(0.18 * (1.0 - seek) - 0.08 * seek, 0.16 * scan, 0.0))
	var at: Vector3 = f._on_chest(Vector3(-0.030, 0.000 - 0.050 * maxf(seek, bag), 0.185) * H)
	var eye: Vector3 = f._on_head(Vector3(0.0, 0.0, 0.9))
	var face := (eye - at).normalized().lerp(Vector3(0.0, 0.9, -0.4).normalized(), 0.4 * maxf(seek, bag))
	_phone(p, at, face)
	_cradle(f, p, -1.0, at, face)
	var hang: Vector3 = f._on_hips(Vector3(0.158, -0.015, 0.030) * H)
	var show: Vector3 = f._on_chest(Vector3(0.105, -0.050, 0.195) * H)
	var hand := hang.lerp(show, bag)
	f._hand(p, 1.0, hand, Vector3(-0.05, -0.90, 0.35).lerp(Vector3(-0.35, -0.35, 0.85), bag), Vector3(-0.95, 0.0, -0.20).lerp(Vector3(-0.45, -0.85, 0.0), bag), Vector3(0.7, 0.1, -1.0).lerp(Vector3(1.0, -0.6, -0.3), bag), "grip", "hold")
	p.prop = "takeout"
	p.prop_at = hand
	p.prop_rot = Vector3(0.05 * sin(t * 2.3), 0.0, 0.05 * cos(t * 1.9) + 0.10 * f._pose.get("x", 0.0))
	p.look = Vector2(0.0, -0.45).lerp(Vector2(0.45 * scan, 0.20), seek).lerp(Vector2(0.25, -0.40), bag)
	p.brow_knit = 0.35 * (1.0 - bag)
	p.brow_up = 0.40 * seek
	p.press = 0.25 * (1.0 - seek)
	p.smile = 0.05 + 0.30 * bag


## 手里的东西。返回 false 就是不归这儿管
static func build(f: Node3D, kind: String, n: Node3D) -> bool:
	var H: float = f.height
	match kind:
		"mobile":
			# 原点在机身正中，屏幕朝 +Z；壳子什么颜色看人
			var shell: Color = [Color("#2B2D36"), Color("#D9DDE2"), Color("#8FA3C7"), Color("#5E7F78")][int(float(f._seed) * 10.0) % 4]
			f._mesh(n, Kit.box(Vector3(0.0450, 0.0930, 0.0052) * H), f._toon(shell))
			f._mesh(n, Kit.box(Vector3(0.0140, 0.0150, 0.0020) * H), f._toon(shell.darkened(0.35)), Vector3(-0.0120, 0.0340, -0.0032) * H)
			Ware._fuse(f, n)
			var glass: MeshInstance3D = f._mesh(n, Kit.box(Vector3(0.0405, 0.0870, 0.0006) * H), Ware._glow(Color("#C9DCEC")), Vector3(0.0, 0.0, 0.0029) * H)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return true
		"wheels":
			# 二十寸的拉杆箱：原点在拉杆横把正中，箱子立在地上
			var skin := Color("#B58FA6") if f._girl() else Color("#4A4F5C")
			var tall := 0.585 * H
			var case := Vector3(0.205, 0.315, 0.125) * H
			var mid := Vector3(0.0, -tall + 0.030 * H + case.y * 0.5, -0.050 * H)
			f._mesh(n, Kit.box(case), f._toon(skin), mid)
			for i in 4:      # 箱面上的竖棱
				f._mesh(n, Kit.box(Vector3(0.012 * H, case.y * 0.90, 0.006 * H)), f._toon(skin.darkened(0.16)), mid + Vector3((i - 1.5) * 0.046 * H, 0.0, case.z * 0.5))
			f._mesh(n, Kit.box(Vector3(case.x * 1.015, case.y * 1.01, 0.006 * H)), f._toon(skin.darkened(0.35)), mid)      # 当中一圈拉链
			for sg: float in [1.0, -1.0]:
				f._mesh(n, Kit.tube(PackedVector3Array([Vector3(sg * 0.046 * H, 0.0, 0.0), Vector3(sg * 0.046 * H, mid.y + case.y * 0.5, mid.z - 0.030 * H)]), 0.0044 * H, 5), f._toon(Color("#B9BEC4")))
				for z: float in [1.0, -1.0]:
					f._mesh(n, Kit.ellipsoid(Vector3(0.009, 0.015, 0.015) * H, 8, 6), f._toon(Color("#26262C")), Vector3(sg * case.x * 0.40, -tall + 0.015 * H, mid.z + z * case.z * 0.36))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(-0.050, 0.0, 0.0) * H, Vector3(0.050, 0.0, 0.0) * H]), 0.0085 * H, 7), f._toon(Color("#26262C")))
		"takeout":
			# 牛皮纸餐袋，封口贴一条小票；原点在提手顶上
			var paper := Color("#C79A62")
			f._mesh(n, Kit.box(Vector3(0.080, 0.125, 0.130) * H), f._toon(paper), Vector3(0.0, -0.118, 0.0) * H)
			f._mesh(n, Kit.box(Vector3(0.082, 0.020, 0.132) * H), f._toon(paper.darkened(0.14)), Vector3(0.0, -0.062, 0.0) * H)
			f._mesh(n, Kit.box(Vector3(0.003, 0.080, 0.044) * H), f._toon(Color("#F4F1EA")), Vector3(0.0415, -0.100, 0.014) * H)
			for sg: float in [1.0, -1.0]:
				f._mesh(n, Kit.tube(PackedVector3Array([Vector3(sg * 0.014, -0.054, -0.030) * H, Vector3(sg * 0.005, -0.006, -0.018) * H, Vector3(0.0, 0.0, 0.0) * H, Vector3(sg * 0.005, -0.006, 0.018) * H, Vector3(sg * 0.014, -0.054, 0.030) * H]), 0.0030 * H, 5), f._toon(paper.darkened(0.30)))
		_:
			return false
	Ware._fuse(f, n)
	return true
