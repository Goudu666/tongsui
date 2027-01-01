extends "res://scripts/town3d/town_hospital.gd"
## 「早市和戏台」那一块（plan.json 的 zaoshi）的戏台、空地、牌楼、庙会的摊子（docs/TOWN3D.md）。早市、河沿、批发棚在 town_market.gd。
## 进了牌楼，正对面就是戏台：全块最高、最红、最亮的一样，别的都让着它。一根灯杆十八米，河对岸也看得见。

const STAGE_MOUTH := [-102.5, 50.0]      ## 平面图 m_zaoshi，二号线 2010 年通到戏台
const FAIR_MATS := {
	"fairstone": [2, "#b7a78c", "#857762", Vector2(0.7, 0.7), 0.9, 0.9, 0.45, 0.16, 0.0],        # 庙前的大方砖，磨旧了
	"templewall": [6, "#a9604e", "#7d6f66", Vector2.ONE, 0.93, 0.6, 0.45, 0.10, 0.0],             # 褪了色的红庙墙，掉皮的地方露青砖
	"glazed": [11, "#4f8570", "#000000", Vector2(0.27, 0.24), 0.6, 1.2, 0.2, 0.12, 0.0],          # 绿琉璃
	"stageback": [0, "#c9a36a", "#000000", Vector2.ONE, 0.92, 0.2, 0.25, 0.0, 0.0],               # 台上的后墙：自己带一点亮，白天台里头才不黑
}
const FAIR_GLOW := {"stageback": [0.30, "#d08a44"]}
const FAIR_GOLD := Color("#d8a548")
const PILLAR := Color("#a8322c")
const EAVE_G := Color("#3f7a66")
const BOARD := Color("#27424c")
const TALL := 2.5                      ## 撑伞支棚的摊子按这么高算：镜头停在摊子外头，不钻到伞杆中间去
const FLOOR := 1.3                     ## 戏台台面多高


func _house_mats() -> void:
	super._house_mats()
	extra_mats.merge(FAIR_MATS)
	extra_glow.merge(FAIR_GLOW)


func fair() -> void:
	_fair_ground()
	_theatre()
	_archway()
	_mast()
	_benches()
	_sugar_stall()
	_dough_stall()
	_pinwheel_stall()
	_ring_toss()
	_haw_seller()
	_balloon_seller()
	_elm_seat()
	stand(-98.6, 57.75, 0.47, -0.88, func() -> void: stop_pole("戏台"))
	era_only(["now"], func() -> void:      # 二号线 2010 年通到这儿：空地东边一座玻璃的口，门脸朝着戏台这片空地（plan.json 的 m_zaoshi）
		Mouth.build(self, pt(STAGE_MOUTH), -PI * 0.5, {"名": "戏台", "字": "A", "色": "#0FA594", "深": 5.0}))
	_copper_kettle()
	_peep_show()
	at(Vector3.ZERO, 0.0, _sky_strings)


func _fair_ground() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		_poly("fairstone", [[-119.0, 42.0], [-97.0, 42.0], [-97.0, 62.6], [-119.0, 62.6]], 0.016)
		# 当中一条磨亮了的石板路，从牌楼直到台口
		_poly("flagstone", [[-102.4, 42.3], [-100.1, 42.3], [-107.8, 61.9], [-110.1, 61.9]], 0.019)
		for q: Array in [[3.3, "setts"], [3.0, "flagstone"], [1.9, "setts"], [1.65, "fairstone"], [0.55, "setts"]]:      # 空地当中一朵石头花：三条路在这儿碰头
			var ring: Array = []
			for k in 26:
				ring.append([-106.9 + cos(TAU * k / 26.0) * float(q[0]), 50.6 + sin(TAU * k / 26.0) * float(q[0])])
			_poly(q[1], ring, 0.0215 + 0.0015 * (3.4 - float(q[0])))
		for k in 8:
			var a := TAU * k / 8.0
			_poly("curb", [[-106.9 + cos(a - 0.16) * 2.0, 50.6 + sin(a - 0.16) * 2.0], [-106.9 + cos(a) * 2.9, 50.6 + sin(a) * 2.9], [-106.9 + cos(a + 0.16) * 2.0, 50.6 + sin(a + 0.16) * 2.0]], 0.0245))
	small(func() -> void:      # 瓜子皮、糖纸、竹签子
		for i in 46:
			var q: Array = [[-111.0, 57.5], [-113.0, 46.6], [-102.0, 59.0], [-116.0, 46.4]][i % 4]
			bc("flat", pt([float(q[0]) + _deco.randf_range(-3.0, 3.0), float(q[1]) + _deco.randf_range(-1.6, 1.6)], 0.023), Vector3(0.07, 0.004, 0.05) if i % 3 else Vector3(0.18, 0.006, 0.012), _deco.randf() * TAU, 0.0,
				[Color("#d3574a"), Color("#e6c96a"), Color("#efe6d2"), Color("#8fb3a4")][i % 4]))


# ---------------------------------------------------------------- 翘角的屋顶

## 一面坡：往里收、往上弯，两头翘起来。半长 half、离屋脊多远 out，k 是坡的水平长；vg 以上两头不再收（歇山的山花从那儿起）；画到 vmax
func _sweep(half: float, out: float, k: float, vg: float, vmax: float, h: float, rise: float, lift: float, tile: String, rib := 0.30) -> void:
	var wide := func(v: float) -> float: return half - k * minf(v, vg)
	var p := func(x: float, v: float) -> Vector3:
		var e := pow(clampf(absf(x) / maxf(wide.call(v), 0.01), 0.0, 1.0), 4.0) * pow(maxf(0.0, 1.0 - v / vg), 1.6)
		return Vector3(x * (1.0 + 0.02 * e), h + rise * (0.50 * v + 0.50 * v * v) + lift * e, out - k * v + 0.10 * e)
	var tk := along(tile)
	var nu := maxi(4, int(half * 2.0 / 1.1) / 2 * 2)
	var nv := maxi(2, int(ceil(vmax * 5.0)))
	for j in nv:
		var v0 := vmax * j / nv
		var v1 := vmax * (j + 1) / nv
		for i in nu:
			var s0 := signf(i * 2.0 / nu - 1.0) * pow(absf(i * 2.0 / nu - 1.0), 0.8)      # 翘起来的那头切得密
			var s1 := signf((i + 1) * 2.0 / nu - 1.0) * pow(absf((i + 1) * 2.0 / nu - 1.0), 0.8)
			var a: Vector3 = p.call(s0 * wide.call(v0), v0)
			var b2: Vector3 = p.call(s1 * wide.call(v0), v0)
			var c: Vector3 = p.call(s1 * wide.call(v1), v1)
			var d: Vector3 = p.call(s0 * wide.call(v1), v1)
			var n := (b2 - a).cross(d - a).normalized()
			quad(along("glazed") if j == 0 and tile != "glazed" and nv > 2 else tk, a, b2, c, d, n if n.y > 0.0 else -n)
			if j == 0:      # 檐口：滴水一道，底下望板
				var dn := Vector3(0, -0.13, 0)
				if half > 1.0:      # 一排椽子头
					var rf := Sheet.cut("rafter")
					Sheet.quad(self, Rect2(rf.position + Vector2((a.x + half) / 4.6 * 2048.0, 0), Vector2((b2.x - a.x) / 4.6 * 2048.0, rf.size.y)), a + dn, b2 + dn, b2, a)
				else:
					quad("c", a, b2, b2 + dn, a + dn, Vector3.BACK, EAVE_G.darkened(0.15))
				quad("c", a + dn, b2 + dn, Vector3(b2.x * 0.9, h - 0.10, out - k * 0.42), Vector3(a.x * 0.9, h - 0.10, out - k * 0.42), Vector3.DOWN, Color("#7d3a30"))
	var cnt := int(half * 2.0 / rib)
	for i in cnt + 1:      # 瓦垄
		var x := lerpf(-half + 0.06, half - 0.06, float(i) / cnt)
		var top := vmax if absf(x) <= float(wide.call(vmax)) else clampf((half - absf(x)) / k, 0.0, vmax)
		var steps := 3 if top > 0.4 else (2 if top > 0.12 else 1)
		for j in steps:
			var a: Vector3 = p.call(x, top * j / steps)
			var c: Vector3 = p.call(x, top * (j + 1) / steps)
			var n := Vector3(0, c.z - a.z, a.y - c.y).normalized() * -1.0
			n = n if n.y > 0.0 else -n
			var w := Vector3(0.055, 0, 0)
			var l := n * 0.065
			var green := j == 0 and steps == 3
			quad(along("glazed" if green else tile) + "~", a - w, a + l, c + l, c - w, Vector3(-0.7, n.y * 0.7, n.z * 0.7).normalized())
			quad(along("glazed" if green else tile) + "~", a + w, a + l, c + l, c + w, Vector3(0.7, n.y * 0.7, n.z * 0.7).normalized())
		if half > 1.6:
			var e: Vector3 = p.call(x, 0.0)
			small(func() -> void:      # 瓦当，两垄当中一片滴水
				Sheet.card(self, "tile_end_b", e + Vector3(0, 0.005, 0.035), 0.155, 0.155, 0.0, Color("#ffd98a"))
				if i < cnt:
					var e2: Vector3 = p.call(lerpf(-half + 0.06, half - 0.06, (i + 0.5) / cnt), 0.0)
					Sheet.card(self, "drip", e2 + Vector3(0, -0.055, 0.03), 0.20, 0.15, 0.0, Color("#9fe0b8")))
	for s: float in [-1.0, 1.0]:      # 戗脊，头上蹲着小兽
		var line: Array = []
		for j in 5:
			var v := vg * j / 4.0
			line.append((p.call(s * float(wide.call(v)), v) as Vector3) + Vector3(0, 0.07, 0))
		rod(line, 0.075, Color("#5f6a62"), 6)
		if half > 3.0:
			for j in 3:
				ell((line[0] as Vector3).lerp(line[1], 0.15 + 0.32 * j) + Vector3(0, 0.16, 0), Vector3(0.06, 0.11, 0.07), FAIR_GOLD.darkened(0.1), 6, 4)


## 歇山顶：l 长 d 深，h 檐口高，o 出檐。脊上两头有吻兽
func upturned(l: float, d: float, h: float, rise: float, o: float, lift := 0.5, tile := "rooftile", vg := 0.5) -> void:
	var hx := l * 0.5 + o
	var hz := d * 0.5 + o
	for i in 4:
		at(Vector3.ZERO, PI * 0.5 * i, func() -> void:
			if i % 2 == 0:
				_sweep(hx, hz, hz, vg, 1.0, h, rise, lift, tile)
			else:
				_sweep(hz, hx, hz, vg, vg, h, rise, lift, tile))
	var gx := hx - hz * vg
	var gy := h + rise * (0.50 * vg + 0.50 * vg * vg)
	var gz := hz * (1.0 - vg)
	for s: float in [-1.0, 1.0]:      # 山花
		tri("templewall", Vector3(s * (gx - 0.16), gy - 0.05, -gz), Vector3(s * (gx - 0.16), gy - 0.05, gz), Vector3(s * (gx - 0.16), h + rise, 0), Vector3(s, 0, 0))
		for e: float in [-1.0, 1.0]:
			rod([Vector3(s * gx, gy, e * gz), Vector3(s * gx, lerpf(gy, h + rise, 0.44), e * gz * 0.5), Vector3(s * gx, h + rise + 0.02, 0)], 0.07, Color("#5f6a62"), 5)
	var k := clampf(rise / 2.4, 0.45, 1.0)
	bx("c", -gx, gx, h + rise - 0.06, h + rise + 0.24 * k, -0.11 * k, 0.11 * k, Color("#56685f"))
	bx("c", -gx, gx, h + rise + 0.24 * k, h + rise + 0.31 * k, -0.15 * k, 0.15 * k, Color("#46574f"))
	for s: float in [-1.0, 1.0]:      # 吻兽：张着嘴咬住正脊，尾巴往上卷
		var x := s * gx
		prism([Vector2(x + s * 0.10, h + rise - 0.05), Vector2(x - s * 0.55 * k, h + rise), Vector2(x - s * 0.50 * k, h + rise + 0.34 * k), Vector2(x - s * 0.22 * k, h + rise + 0.46 * k), Vector2(x - s * 0.34 * k, h + rise + 0.80 * k), Vector2(x - s * 0.10 * k, h + rise + 0.95 * k), Vector2(x + s * 0.12 * k, h + rise + 0.72 * k), Vector2(x + s * 0.14 * k, h + rise + 0.3 * k)], -0.13 * k, 0.13 * k, EAVE_G)


## 画着彩画的额枋，两面都有，底下一面画云。y0..y1。big 是大额枋（青箍头），不然小额枋（绿箍头），上下两根颜色岔开
func _fair_painted(x0: float, x1: float, y0: float, y1: float, z: float, t := 0.13, big := true) -> void:
	b(x0, x1, y0, y1, z - t, z + t, Color("#2f6f7a"))
	Sheet.timber(self, "beam" if big else "beam_b", Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), x1 - x0, y1 - y0, t * 2.0 + 0.008)


## 斗拱一攒，两面都往外挑：坐斗、两层拱、拱头上的小升、往下探的昂。一攒青一攒绿
func _bracket(x: float, y: float, z: float, k := 1.0) -> void:
	var one := posmod(roundi(x * 2.0 + 40.0), 2) == 0
	var c0 := Color("#2f5fa0") if one else Color("#2c8068")
	var c1 := Color("#2c8068") if one else Color("#2f5fa0")
	b(x - 0.11 * k, x + 0.11 * k, y, y + 0.10 * k, z - 0.11 * k, z + 0.11 * k, c1)
	bx("flat", x - 0.115 * k, x + 0.115 * k, y + 0.085 * k, y + 0.10 * k, z - 0.115 * k, z + 0.115 * k, FAIR_GOLD)
	for s: float in [1.0, -1.0]:
		for q: Array in [[0.25, 0.10, 0.10, c0], [0.34, 0.26, 0.24, c1]]:      # 横着的拱：底下两头往上收圆
			var w: float = float(q[0]) * k
			var y0: float = y + float(q[1]) * k
			var z0: float = z + s * float(q[2]) * k
			var h := 0.095 * k
			prism([Vector2(x - w, y0 + h), Vector2(x - w, y0 + h * 0.5), Vector2(x - w * 0.82, y0 + h * 0.15), Vector2(x - w * 0.60, y0), Vector2(x + w * 0.60, y0), Vector2(x + w * 0.82, y0 + h * 0.15), Vector2(x + w, y0 + h * 0.5), Vector2(x + w, y0 + h)], z0 - 0.035 * k, z0 + 0.035 * k, q[3])
			bx("flat", x - w, x + w, y0 + h * 0.86, y0 + h, z0 + s * 0.035 * k, z0 + s * 0.038 * k, Color("#f4f0e2"))
			for e: float in [-1.0, 0.0, 1.0]:      # 升：小方斗，底下收一点
				bx("c", x + e * w * 0.84 - 0.052 * k, x + e * w * 0.84 + 0.052 * k, y0 + h, y0 + h + 0.055 * k, z0 - 0.050 * k, z0 + 0.050 * k, (q[3] as Color).lightened(0.12))
		# 昂：一根斜着探出来的嘴
		var tip := Vector3(x, y + 0.10 * k, z + s * 0.50 * k)
		for e: float in [-1.0, 1.0]:
			var o := Vector3(e * 0.038 * k, 0, 0)
			quad("c", Vector3(x, y + 0.20 * k, z) + o, Vector3(x, y + 0.32 * k, z) + o, tip + Vector3(0, 0.085 * k, 0) + o, tip + o, Vector3(e, 0, 0), c0)
		quad("c", Vector3(x - 0.038 * k, y + 0.32 * k, z), Vector3(x + 0.038 * k, y + 0.32 * k, z), tip + Vector3(0.038 * k, 0.085 * k, 0), tip + Vector3(-0.038 * k, 0.085 * k, 0), Vector3(0, 0.9, s * 0.4), c0.lightened(0.15))
		quad("c", Vector3(x - 0.038 * k, y + 0.20 * k, z), Vector3(x + 0.038 * k, y + 0.20 * k, z), tip + Vector3(0.038 * k, 0, 0), tip - Vector3(0.038 * k, 0, 0), Vector3(0, -0.9, s * 0.4), c0.darkened(0.2))
		quad("flat", tip + Vector3(-0.038 * k, 0, 0), tip + Vector3(0.038 * k, 0, 0), tip + Vector3(0.038 * k, 0.085 * k, 0), tip + Vector3(-0.038 * k, 0.085 * k, 0), Vector3(0, 0, s), Color("#c9483a"))


## 雀替：柱子和枋子的夹角里那块镂空的花牙子。corner 是夹角，d 往哪边伸（±1）。两面看都行
func _queti(corner: Vector3, d: float, w := 0.62, h := 0.40) -> void:
	Sheet.card(self, "queti", corner + Vector3(d * w * 0.5, -h * 0.5, 0), w, h, 0.0, Color.WHITE, 0.0, d < 0.0)


## 红灯笼，并进大块里（不晃）：place3d 那份一只一个节点，挂二十只就多画六十次
func red_lamp(p: Vector3, s := 1.0, col := Color("#c8302a")) -> void:
	rod([p, p - Vector3(0, 0.14 * s, 0)], 0.008, IRON, 3)
	cyl("c", p - Vector3(0, 0.20 * s, 0), 0.085 * s, 0.085 * s, 0.06 * s, 8, FAIR_GOLD)
	ell(p - Vector3(0, 0.39 * s, 0), Vector3(0.25, 0.20, 0.25) * s, col, 10, 6, "ember")
	cyl("c", p - Vector3(0, 0.62 * s, 0), 0.085 * s, 0.085 * s, 0.05 * s, 8, FAIR_GOLD)
	cyl("c", p - Vector3(0, 0.88 * s, 0), 0.035 * s, 0.018 * s, 0.26 * s, 5, Color("#e2b04a"))
	halo(p - Vector3(0, 0.39 * s, 0), 0.62 * s, Color(1.0, 0.42, 0.22), 0.5)


# ---------------------------------------------------------------- 戏台

func _theatre() -> void:
	var o := lot_of("戏台")
	at(o.at, o.yaw, func() -> void:      # +Z 朝南，台口；x -5..5 是台，两头是耳房
		var F: float = o.deep * 0.5
		var H: float = o.h
		_stage_floor(F)
		_stage_frame(F, H)
		_stage_scene(F)
		for s: float in [-1.0, 1.0]:
			_wing(s, F)
		at(Vector3(0, 0, 0.1), 0.0, func() -> void: upturned(10.2, 6.6, H + 0.52, 2.5, 1.15, 0.75))
		solid(-5.2, 5.2, F - 0.2, F + 0.25, 1.3))


func _stage_floor(F: float) -> void:
	bx("wood", -5.1, 5.1, FLOOR - 0.10, FLOOR, -F, F)
	for x: float in [-5.1, 5.1]:
		bx("stone", x - 0.12, x + 0.12, 0.0, FLOOR - 0.10, -F, F)
	bx("cellar", -5.0, 5.0, 0.0, FLOOR - 0.1, F - 1.8, F - 1.7)
	bx("c", -5.1, 5.1, FLOOR - 0.13, FLOOR + 0.015, F, F + 0.05, FAIR_GOLD.darkened(0.12))
	for k in 7:      # 台底下的木架子，从豁口看得见
		b(-4.8 + k * 1.6 - 0.07, -4.8 + k * 1.6 + 0.07, 0.0, FLOOR - 0.1, F - 0.30, F - 0.16, OLDWOOD)
	rod([Vector3(1.7, 0.15, F - 0.34), Vector3(3.1, 1.1, F - 0.34)], 0.035, OLDWOOD, 5)
	# 红布围着，右边撩开一块：小孩从这儿钻进去
	drape(-4.98, 2.05, 0.03, FLOOR - 0.12, F + 0.03, Color("#a8322c"), 34, 1.0, 0.0, 0.035)
	drape(3.10, 4.98, 0.03, FLOOR - 0.12, F + 0.03, Color("#a8322c"), 9, 1.0, 0.0, 0.035)
	drape(1.95, 2.55, 0.03, FLOOR - 0.12, F + 0.07, Color("#8c2a26"), 4, 0.4, -1.0, 0.035)
	bx("flat", -4.98, 2.05, FLOOR - 0.34, FLOOR - 0.28, F + 0.072, F + 0.076, FAIR_GOLD)
	bx("flat", 3.10, 4.98, FLOOR - 0.34, FLOOR - 0.28, F + 0.072, F + 0.076, FAIR_GOLD)
	b(2.62, 2.84, 0.0, 0.07, F - 0.5, F - 0.40, Color("#4a4d5e"))      # 里头落下一只小鞋
	for s: float in [-1.0, 1.0]:      # 台口两头的石头蹲狮
		stone_lion(Vector3(s * 5.75, 0, F + 0.35), s)


func stone_lion(p: Vector3, s: float) -> void:
	at(p, 0.0, func() -> void:
		var c := Color("#b9b0a0")
		bx("stone", -0.36, 0.36, 0.0, 0.50, -0.42, 0.42)
		bx("c", -0.40, 0.40, 0.50, 0.58, -0.46, 0.46, c)
		ell(Vector3(0, 0.84, -0.10), Vector3(0.23, 0.32, 0.27), c, 10, 7)
		ell(Vector3(0, 1.22, 0.10), Vector3(0.24, 0.24, 0.23), c, 10, 7)
		for i in 9:
			var a := TAU * i / 9.0
			ell(Vector3(cos(a) * 0.23, 1.24 + sin(a) * 0.22, 0.0), Vector3.ONE * 0.085, c.darkened(0.08), 6, 4)
		ell(Vector3(0, 1.14, 0.29), Vector3(0.15, 0.11, 0.11), c, 8, 5)
		bx("flat", -0.09, 0.09, 1.07, 1.10, 0.385, 0.40, Color("#6b3a34"))
		for e: float in [-1.0, 1.0]:
			ell(Vector3(e * 0.09, 1.27, 0.30), Vector3(0.035, 0.035, 0.02), Color("#4a433c"), 6, 4, "flat")
			b(e * 0.14 - 0.065, e * 0.14 + 0.065, 0.58, 0.95, 0.12, 0.27, c)
		ell(Vector3(-s * 0.18, 0.68, 0.34), Vector3.ONE * 0.11, c.darkened(0.06), 8, 5)
		solid(-0.42, 0.42, -0.46, 0.46, 1.4))


func _stage_frame(F: float, H: float) -> void:
	var zf := F - 0.45
	for x: float in [-4.8, -2.85, 2.85, 4.8]:
		for z: float in ([zf, -F + 0.3] if absf(x) > 4.0 else [zf]):
			cyl("stone", Vector3(x, FLOOR, z), 0.27, 0.22, 0.20, 12)
			cyl("c", Vector3(x, FLOOR + 0.20, z), 0.165, 0.155, H - FLOOR - 0.55, 12, PILLAR)
			for y: float in [FLOOR + 0.24, H - 0.50]:
				cyl("c", Vector3(x, y, z), 0.18, 0.18, 0.07, 12, FAIR_GOLD)
	_fair_painted(-5.05, 5.05, H - 0.40, H + 0.06, zf, 0.15)
	_fair_painted(-5.05, 5.05, H - 0.72, H - 0.50, zf, 0.09, false)
	for s: float in [-1.0, 1.0]:
		at(Vector3(s * 4.8, 0, 0), PI * 0.5, func() -> void: _fair_painted(-F + 0.3, zf, H - 0.40, H + 0.06, 0.0, 0.13))
		for q: Array in [[4.64, -1.0], [3.01, 1.0], [2.69, -1.0]]:      # 雀替
			var x: float = s * float(q[0])
			var d: float = s * float(q[1])
			_queti(Vector3(x, H - 0.72, zf + 0.03), d, 0.74, 0.50)
	for k in 9:
		_bracket(-4.8 + k * 1.2, H + 0.07, zf)
	bx("wood", -5.0, 5.0, H + 0.42, H + 0.47, -F + 0.2, zf)      # 天花
	# 匾，往前倾着
	at(Vector3(0, H - 0.18, zf + 0.34), 0.0, func() -> void:
		r(Vector3.ZERO, Vector3(3.0, 0.92, 0.07), 0.0, 0.16, 0.0, FAIR_GOLD.darkened(0.1))
		r(Vector3(0, 0, 0.022), Vector3(2.80, 0.74, 0.07), 0.0, 0.16, 0.0, BOARD)
		var l := words("河 口 戏 楼", Vector3(0, 0.0, 0.075), 0.0150, Color("#f3cf7a"), 70.0)
		l.rotation.x = 0.16)
	for q: Array in [[-2.85, "一方台唱千般事"], [2.85, "四面人听一夜春"]]:
		var t := ""
		for ch in str(q[1]):
			t += ch + "\n"
		b(float(q[0]) - 0.19, float(q[0]) + 0.19, FLOOR + 0.55, H - 1.02, zf + 0.165, zf + 0.20, BOARD)
		for e: float in [FLOOR + 0.55, H - 1.05]:
			b(float(q[0]) - 0.20, float(q[0]) + 0.20, e, e + 0.03, zf + 0.16, zf + 0.215, FAIR_GOLD)
		words(t.strip_edges(), Vector3(q[0], (FLOOR + H - 0.47) * 0.5, zf + 0.21), 0.0056, Color("#f3cf7a"), 45.0)
	for x: float in [-4.05, -2.15, 2.15, 4.05]:
		red_lamp(Vector3(x, H + 0.44, F + 0.55), 1.35)
	for q: Array in [[-4.64, -3.01], [3.01, 4.64]]:      # 台口两边的矮栏杆
		for y: float in [0.16, 0.56]:
			b(q[0], q[1], FLOOR + y, FLOOR + y + 0.06, zf - 0.03, zf + 0.03, PILLAR)
		for k in 7:
			var x := lerpf(q[0], q[1], (k + 0.5) / 7.0)
			b(x - 0.025, x + 0.025, FLOOR + 0.02, FLOOR + 0.58, zf - 0.02, zf + 0.02, EAVE_G if k % 2 else PILLAR)


## 台上：后墙、两道门帘、画的后幕、一桌二椅、大鼓
func _stage_scene(F: float) -> void:
	var z := -1.1
	bx("stageback", -4.75, 4.75, FLOOR, 5.3, z - 0.15, z)
	bx("templewall", -5.1, 5.1, 0.0, 5.3, -F, -F + 0.2)
	for s: float in [-1.0, 1.0]:
		bx("templewall", s * 5.05 - 0.1, s * 5.05 + 0.1, 0.0, 5.2, -F, z)
	# 后幕：日头、仙鹤、海水江崖（总图上的 backdrop）
	b(-2.58, 2.58, FLOOR + 0.05, 4.05, z, z + 0.04, FAIR_GOLD.darkened(0.05))
	Sheet.card(self, "backdrop", Vector3(0, FLOOR + 0.05 + 1.35, z + 0.046), 5.10, 2.64, 0.0, Color.WHITE, 0.35)
	Sheet.strip(self, "hang", Vector3(-2.58, 4.05, z + 0.05), Vector3(2.58, 4.05, z + 0.05), 0.30)
	for q: Array in [[-3.62, "出將"], [3.62, "入相"]]:
		drape(float(q[0]) - 0.62, float(q[0]) + 0.62, FLOOR + 0.02, FLOOR + 2.25, z + 0.07, Color("#c8903a"), 7, 1.0, 0.0, 0.05)
		prism(arc(q[0], FLOOR + 1.25, 0.34, 0.34, 16, 0.0, TAU - 0.4), z + 0.125, z + 0.13, Color("#b8322e"), Transform3D.IDENTITY, "flat")
		b(float(q[0]) - 0.52, float(q[0]) + 0.52, FLOOR + 2.34, FLOOR + 2.80, z, z + 0.06, BOARD)
		words(q[1], Vector3(q[0], FLOOR + 2.57, z + 0.075), 0.0078, Color("#f3cf7a"), 45.0)
	drape(-4.6, 4.6, 4.28, 4.78, F - 0.72, Color("#d8a548"), 40, 1.0, 0.0, 0.03)
	for q: Array in [[-4.62, -3.35, -1.0], [3.35, 4.62, 1.0]]:      # 大幕，两边束起来
		drape(q[0], q[1], FLOOR + 0.02, 4.74, F - 0.85, Color("#9c2a2a"), 7, 0.42, q[2], 0.07)
	# 一桌二椅
	b(-0.55, 0.55, FLOOR, FLOOR + 0.76, -0.35, 0.25, Color("#b8322e"))
	for y: float in [0.06, 0.64]:
		bx("flat", -0.55, 0.55, FLOOR + y, FLOOR + y + 0.05, 0.25, 0.256, FAIR_GOLD)
	prism(arc(0.0, FLOOR + 0.37, 0.19, 0.19, 14, 0.0, TAU - 0.45), 0.25, 0.258, FAIR_GOLD, Transform3D.IDENTITY, "flat")
	prop("armchair_old", Vector3(-1.05, FLOOR, -0.1), 0.35, 0.9)
	prop("armchair_old", Vector3(1.05, FLOOR, -0.1), -0.35, 0.9)
	# 大鼓架着，一面锣
	at(Vector3(4.05, FLOOR, 0.9), -0.5, func() -> void:
		lathe(Vector3(0, 0.55, 0), [[0.27, 0.0], [0.37, 0.16], [0.37, 0.38], [0.27, 0.54]], Color("#b8322e"), 14)
		cyl("c", Vector3(0, 1.09, 0), 0.275, 0.275, 0.012, 14, Color("#efe0be"))
		for k in 10:
			var a := TAU * k / 10.0
			ell(Vector3(sin(a) * 0.30, 1.04, cos(a) * 0.30), Vector3.ONE * 0.02, FAIR_GOLD, 5, 3)
		legs(-0.28, 0.28, -0.28, 0.28, 0.58, 0.03, OLDWOOD))
	at(Vector3(-3.95, FLOOR, 0.3), 0.5, func() -> void:
		for s: float in [-0.42, 0.42]:
			b(s - 0.03, s + 0.03, 0.0, 1.45, -0.03, 0.03, PILLAR)
		b(-0.50, 0.50, 1.42, 1.50, -0.04, 0.04, PILLAR)
		prism(arc(0, 0.98, 0.33, 0.33, 18, 0.0, TAU - 0.34), -0.02, 0.02, BRASS)
		prism(arc(0, 0.98, 0.10, 0.10, 12, 0.0, TAU - 0.5), 0.02, 0.05, BRASS.lightened(0.15)))
	_add_lamp(Vector3(0, 4.6, F + 3.4), Color(1.0, 0.70, 0.42), 10.5, 2.0, 0.0, HIGH_LAMP)      # 檐下那排灯笼照出来的：匾、柱子、头几排凳子
	_add_lamp(Vector3(-2.2, 3.7, 1.9), Color(1.0, 0.80, 0.52), 7.5, 1.7, 0.45)
	_add_lamp(Vector3(2.2, 3.7, 1.9), Color(1.0, 0.80, 0.52), 7.5, 1.7, 0.45)


## 耳房：化装、放箱子的。矮一截，往后缩，前头留着上台的台阶
func _wing(s: float, F: float) -> void:
	at(Vector3(s * 6.6, 0, -0.85), 0.0, func() -> void:
		house(2.8, F * 2.0 - 1.8, 3.1, {"seed": 61 + int(s), "key": "templewall", "rise": 0.9, "eave": 0.34, "faces": [
			[["door", 0.0, 0.95, 2.1, GREEN]], [["win", 0.0, 1.15, 1.2, 1.2, GREEN]], [["high", 0.0, 2.0, 0.9, 0.5]], [["win", 0.0, 1.15, 1.2, 1.2, GREEN]]]}))
	for k in 5:      # 台阶从外往里上
		bx("stone", s * 5.22, s * (6.9 - k * 0.32), k * 0.26, (k + 1) * 0.26, F - 1.55, F - 0.35)
	rod([Vector3(s * 6.9, 0.85, F - 0.32), Vector3(s * 5.35, 2.10, F - 0.32)], 0.035, PILLAR, 6)
	for k in 3:
		rod([Vector3(s * (6.8 - k * 0.70), 0.0, F - 0.32), Vector3(s * (6.8 - k * 0.70), 0.93 + k * 0.57, F - 0.32)], 0.025, PILLAR, 5)
	solid(minf(s * 5.2, s * 7.0), maxf(s * 5.2, s * 7.0), F - 1.6, F - 0.2, 1.2)
	if s > 0.0:      # 戏箱、刀枪架子摆在耳房门口
		at(Vector3(7.55, 0, F - 0.75), 0.0, func() -> void:
			b(-0.38, 0.38, 0.05, 0.50, -0.26, 0.26, Color("#8a3029"))
			b(-0.40, 0.40, 0.50, 0.58, -0.28, 0.28, Color("#a04038"))
			bx("shiny", -0.07, 0.07, 0.36, 0.52, 0.26, 0.28, BRASS)
			b(-0.34, 0.34, 0.58, 0.92, -0.24, 0.24, Color("#2f5a4c"))
			bx("shiny", -0.06, 0.06, 0.80, 0.93, 0.24, 0.26, BRASS))
	else:
		at(Vector3(-7.55, 0, F - 0.8), 0.0, func() -> void:
			for y: float in [0.35, 1.05]:
				b(-0.42, 0.42, y, y + 0.06, -0.05, 0.05, PILLAR)
			for x: float in [-0.42, 0.42]:
				b(x - 0.03, x + 0.03, 0.0, 1.15, -0.05, 0.05, PILLAR)
			for k in 5:
				var x := -0.32 + k * 0.16
				var tip := Vector3(x, 1.95 + 0.12 * (k % 2), -0.02)
				rod([Vector3(x, 0.05, 0.02), tip], 0.014, Color("#b8322e") if k % 2 else OLDWOOD, 5)
				prism([Vector2(tip.x - 0.05, tip.y), Vector2(tip.x, tip.y + 0.28), Vector2(tip.x + 0.05, tip.y)], -0.03, -0.015, Color("#cfd3d4"), Transform3D.IDENTITY, "shiny")
				ell(tip - Vector3(0, 0.03, 0), Vector3(0.05, 0.07, 0.05), Color("#d9483c"), 6, 4))


# ---------------------------------------------------------------- 牌楼、灯杆、天上的绳

## 进空地的牌楼，四柱三间，两面都有字
func _archway() -> void:
	at(pt([-101.25, 42.0]), 0.0, func() -> void:
		for x: float in [-3.62, -2.25, 2.25, 3.62]:
			var hh := 4.1 if absf(x) < 3.0 else 3.15
			bx("stone", x - 0.24, x + 0.24, 0.0, 0.62, -0.46, 0.46)
			bx("c", x - 0.20, x + 0.20, 0.62, 0.74, -0.34, 0.34, CAP)
			cyl("c", Vector3(x, 0.74, 0), 0.155, 0.145, hh - 0.74, 10, PILLAR)
			for y: float in [0.78, hh - 0.34]:
				cyl("c", Vector3(x, y, 0), 0.17, 0.17, 0.06, 10, FAIR_GOLD)
			for s: float in [1.0, -1.0]:      # 斜着撑的戗木
				rod([Vector3(x, 1.9, s * 0.10), Vector3(x, 0.60, s * 0.42)], 0.05, PILLAR, 6)
			solid(x - 0.26, x + 0.26, -0.48, 0.48, 3.0)
		_fair_painted(-2.25, 2.25, 3.62, 4.06, 0.0, 0.14)
		_fair_painted(-3.62, -2.25, 2.78, 3.10, 0.0, 0.12, false)
		_fair_painted(2.25, 3.62, 2.78, 3.10, 0.0, 0.12, false)
		for q: Array in [[-2.09, 3.62, 1.0], [2.09, 3.62, -1.0], [-3.46, 2.78, 1.0], [3.46, 2.78, -1.0], [-2.41, 2.78, -1.0], [2.41, 2.78, 1.0]]:
			_queti(Vector3(q[0], q[1], 0), q[2], 0.66 if float(q[1]) > 3.0 else 0.44, 0.44 if float(q[1]) > 3.0 else 0.30)
		bx("c", -1.55, 1.55, 4.10, 4.86, -0.08, 0.08, BOARD)
		for s: float in [1.0, -1.0]:
			at(Vector3.ZERO, 0.0 if s > 0.0 else PI, func() -> void:
				for e: Array in [[-1.55, 1.55, 4.10, 4.15], [-1.55, 1.55, 4.81, 4.86], [-1.55, -1.49, 4.10, 4.86], [1.49, 1.55, 4.10, 4.86]]:
					bx("flat", e[0], e[1], e[2], e[3], 0.08, 0.09, FAIR_GOLD)
				words("河 口 庙 会" if s > 0.0 else "人 寿 年 丰", Vector3(0, 4.48, 0.10), 0.0122, Color("#f3cf7a"), 70.0)
				for q: Array in [[-2.25, "天南地北都是客"], [2.25, "春去秋来又一年"]]:
					var t := ""
					for ch in str(q[1]):
						t += ch + "\n"
					b(float(q[0]) - 0.16, float(q[0]) + 0.16, 1.15, 3.30, 0.155, 0.185, BOARD)
					words(t.strip_edges(), Vector3(q[0], 2.22, 0.195), 0.0050, Color("#f3cf7a"), 40.0)
				for x: float in [-1.25, 1.25]:
					red_lamp(Vector3(x, 3.60, 0.36), 1.05))
		for x: float in [-1.8, -0.9, 0.0, 0.9, 1.8]:
			_bracket(x, 4.88, 0.0, 0.85)
		for x: float in [-3.35, -2.75, 2.75, 3.35]:
			_bracket(x, 3.12, 0.0, 0.7)
		at(Vector3.ZERO, 0.0, func() -> void: upturned(4.3, 0.5, 5.15, 0.95, 0.72, 0.42, "glazed", 0.55))
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 3.05, 0, 0), 0.0, func() -> void: upturned(1.35, 0.4, 3.36, 0.62, 0.50, 0.26, "glazed", 0.55))
		_add_lamp(Vector3(0, 3.2, 1.2), Color(1.0, 0.62, 0.36), 6.5, 1.2, 0.0))


## 戏台灯杆：十八米，一串灯笼升到顶（plan.json 的高地标，河对岸就认得）
func _mast() -> void:
	var m: Dictionary = P0["高地标"]["戏台灯杆"]
	at(pt([m.x, m.y]), 0.0, func() -> void:
		var top: float = m["顶高"]
		bx("stone", -0.55, 0.55, 0.0, 0.7, -0.55, 0.55)
		for s: float in [-1.0, 1.0]:      # 夹杆石
			bx("stone", s * 0.28 - 0.10, s * 0.28 + 0.10, 0.7, 2.3, -0.2, 0.2)
		cyl("c", Vector3(0, 0.7, 0), 0.17, 0.08, top - 1.1, 10, PILLAR)
		for y: float in [2.0, 6.0, 10.0, 14.0]:
			cyl("c", Vector3(0, y, 0), 0.185, 0.185, 0.10, 10, FAIR_GOLD)
		lathe(Vector3(0, top - 0.5, 0), [[0.10, 0.0], [0.24, 0.10], [0.24, 0.16], [0.10, 0.24], [0.16, 0.38], [0.02, 0.62]], FAIR_GOLD, 10, "shiny")
		b(-1.25, 1.25, top - 1.25, top - 1.13, -0.06, 0.06, PILLAR)
		rod([Vector3(0, top - 0.55, 0), Vector3(1.2, top - 1.1, 0)], 0.02, IRON, 4)
		rod([Vector3(0, top - 0.55, 0), Vector3(-1.2, top - 1.1, 0)], 0.02, IRON, 4)
		for s: float in [-1.0, 1.0]:      # 两串灯笼，一串五只，夜里像两挂糖葫芦
			for k in 6:
				red_lamp(Vector3(s * 1.15, top - 1.25 - k * 1.55, 0.0), 1.75, Color("#d23a2c") if k % 2 == 0 else Color("#e07a30"))
				rod([Vector3(s * 1.15, top - 1.25 - k * 1.55 - 1.2, 0), Vector3(s * 1.15, top - 1.25 - (k + 1) * 1.55, 0)], 0.012, IRON, 3)
		prism([Vector2(0.08, top - 1.9), Vector2(0.08, top - 4.6), Vector2(0.72, top - 4.3), Vector2(0.58, top - 1.9)], -0.01, 0.01, Color("#d9a63c"))      # 一面杏黄旗
		words("戏", Vector3(0.36, top - 3.0, 0.02), 0.011, Color("#a83028"), 80.0))


## 绳上一溜三角旗
func pennants(a: Vector3, c: Vector3, sag: float, n: int, cols: Array = [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#efe6d2"), Color("#5a86b8")]) -> void:
	_wire(a, c, sag)
	var yaw := atan2(-(c - a).z, (c - a).x)
	var d := Vector3(cos(yaw), 0, -sin(yaw))
	var nn := Vector3(sin(yaw), 0, cos(yaw))
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t) + 0.01, 0)
		var lean := nn * 0.05 * sin(i * 2.1)
		for s: float in [1.0, -1.0]:
			tri("c", p - d * 0.13, p + d * 0.13, p - Vector3(0, 0.33, 0) + lean, nn * s, cols[i % cols.size()])


## 绳上一溜灯泡（并在大块里的便宜货）
func bulbs(a: Vector3, c: Vector3, sag: float, n: int, cols: Array = [Color("#ffd98a"), Color("#ffb46a"), Color("#fff0c4")]) -> void:
	_wire(a, c, sag)
	var cold: bool = era == "now"      # 换成白的小灯珠
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t) + 0.05, 0)
		ell(p, Vector3(0.045, 0.06, 0.045), Color("#f4f8ff") if cold else cols[i % cols.size()], 6, 4, "glow")
		halo(p, 0.26, Color(0.86, 0.93, 1.0) if cold else Color(1.0, 0.78, 0.46), 0.45)


func _sky_strings() -> void:
	_add_lamp(pt([-107.5, 51.5], 4.6), Color(1.0, 0.76, 0.48), 10.0, 1.7, 0.0, HIGH_LAMP)      # 几串灯泡底下
	var gate := pt([-101.25, 42.0], 5.2)
	var eave := func(x: float) -> Vector3: return pt([x, 61.9], 5.95)
	bulbs(gate + Vector3(-1.9, 0, 0), eave.call(-115.0), 1.0, 15)
	bulbs(gate + Vector3(1.9, 0, 0), eave.call(-106.4), 1.0, 13)
	pennants(gate, eave.call(-110.9), 0.9, 26)
	var m := pt([-100.5, 66.0], 9.5)
	pennants(m, pt([-97.3, 52.0], 4.4), 0.7, 20)
	pennants(m, eave.call(-105.4) + Vector3(0, 1.2, 0), 0.3, 8)
	pole(pt([-97.3, 52.0]), 0.05, 4.5, OLDWOOD, 0.04, 6)
	pole(pt([-118.6, 53.3]), 0.05, 4.9, OLDWOOD, 0.04, 6)
	bulbs(pt([-118.6, 53.3], 4.8), gate + Vector3(-3.0, -1.4, 0), 0.9, 15)


# ---------------------------------------------------------------- 看戏的凳子

## 各家带来的凳子，高矮长短不一样，一排一排大致对齐
func _benches() -> void:
	var cols := [Color("#8a5f3e"), Color("#7c5a3e"), Color("#9a7048"), Color("#6b4f3a")]
	for row in 4:
		for k in 4:
			if (row == 3 and k > 2) or (row == 0 and k == 3):
				continue
			var x: float = [-115.7, -113.4, -111.1, -107.2][k] + 0.2 * (row % 2)      # 右边留一条道，从空地当中直通台底下那个豁口
			var y := 59.6 - row * 1.35
			at(pt([x, y]), 0.04 * ((k * 3 + row) % 3 - 1), func() -> void:
				var l := 0.95 if (row + k) % 3 else 0.7
				bench(-l, l, 0.0, 0.42, cols[(row * 3 + k) % 4], 0.13)
				solid(-l, l, -0.15, 0.15, 0.42)
				if (row * 2 + k) % 5 == 1:      # 占座的：一件衣裳、一只搪瓷缸子、一把蒲扇
					small(func() -> void:
						r(Vector3(-0.3, 0.45, 0), Vector3(0.42, 0.05, 0.27), 0.2, 0.0, 0.0, [Color("#4f6f8c"), Color("#b5606a")][k % 2])
						cyl("enamel", Vector3(0.3, 0.42, 0.02), 0.05, 0.055, 0.10, 9, Color("#eef1ec")))
				elif (row * 2 + k) % 5 == 3:
					small(func() -> void:
						prism(arc(0.1, 0.0, 0.15, 0.17, 10, 0.0, TAU - 0.6), 0.0, 0.012, Color("#d9bd7a"), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.43, 0)))
						rod([Vector3(0.1, 0.436, 0.15), Vector3(0.14, 0.436, 0.38)], 0.011, Color("#b08a4a"), 4)))
	for q: Array in [[-116.9, 57.5, 0.3], [-105.0, 60.5, -0.4]]:
		at(pt([q[0], q[1]]), q[2], func() -> void:
			stool(Vector3.ZERO, 0.36, 0.17, Color("#a8493f"))
			solid(-0.18, 0.18, -0.18, 0.18, 0.4))


# ---------------------------------------------------------------- 庙会的摊子

## 一顶摊：四根杆、平挑的布棚、前头一道布招。+Z 是脸。h 前沿高
func _booth(w: float, cols: Array, skirt: Color, name_: String, h := 2.45) -> void:
	stall(-w * 0.5, w * 0.5, 0.0, cols, skirt, h, 1.35)
	bx("wood", -w * 0.5 + 0.1, w * 0.5 - 0.1, 0.05, 0.74, -0.74, -0.70)
	b(-0.62, 0.62, h + 0.10, h + 0.50, 0.24, 0.28, Color("#8c2f2b"))
	for y: float in [h + 0.12, h + 0.46]:
		bx("flat", -0.60, 0.60, y, y + 0.015, 0.28, 0.285, FAIR_GOLD)
	for s: float in [-1.0, 1.0]:      # 招牌两头各一朵描金的花，台面下头一道彩边，棚檐底下一道木格
		Sheet.card(self, "rosette", Vector3(s * 0.50, h + 0.30, 0.287), 0.15, 0.19, 0.0, FAIR_GOLD)
	Sheet.strip(self, "cloudband", Vector3(-w * 0.5 + 0.03, 0.66, 0.045), Vector3(w * 0.5 - 0.03, 0.66, 0.045), 0.10)
	Sheet.strip(self, "hang", Vector3(-w * 0.5 + 0.05, h - 0.44, -0.04), Vector3(w * 0.5 - 0.05, h - 0.44, -0.04), 0.22)
	words(name_, Vector3(0, h + 0.30, 0.295), 0.0078, Color("#f3cf7a"), 45.0)
	red_lamp(Vector3(w * 0.5 - 0.1, h, 0.24), 0.8)
	_add_lamp(Vector3(0, h - 0.35, -0.2), Color(1.0, 0.76, 0.46), 4.6, 1.25, 0.0)
	solid(-w * 0.5, w * 0.5, -1.35, 0.02, TALL)


## 糖画：大理石板、铜勺、插满了的草把，边上竖一只转盘（转着龙得龙）
func _sugar_stall() -> void:
	stand(-116.3, 45.1, 0.0, 1.0, func() -> void:
		_booth(2.5, [Color("#b8483e"), PAPER_C], Color("#7d3a36"), "糖 画")
		b(-0.95, 0.05, 0.80, 0.85, -0.62, -0.12, Color("#e9e4d8"))
		lathe(Vector3(0.38, 0.80, -0.42), [[0.13, 0.0], [0.16, 0.14], [0.13, 0.15], [0.12, 0.05], [0.0, 0.04]], BRASS, 12, "shiny")
		cyl("c", Vector3(0.38, 0.88, -0.42), 0.13, 0.13, 0.01, 12, Color("#b5661c"))
		rod([Vector3(0.38, 0.9, -0.42), Vector3(0.58, 1.14, -0.32)], 0.012, BRASS, 5)
		b(-1.05, 1.05, 1.34, 1.42, -0.10, -0.02, Color("#d2b06a"))
		for x: float in [-1.02, 1.02]:
			b(x - 0.02, x + 0.02, 0.8, 1.36, -0.08, -0.04, OLDWOOD)
		small(func() -> void:
			for i in 6:
				_sugar_art(Vector3(-0.86 + i * 0.345, 1.66, -0.06), i)
			_sugar_art(Vector3(-0.45, 0.60, -0.40), 3, true)))
	at(pt([-114.55, 45.35]), PI, func() -> void:      # 转盘
		rod([Vector3(0, 0, 0), Vector3(0, 0.95, 0)], 0.03, OLDWOOD, 6)
		for k in 3:
			rod([Vector3(0, 0.25, 0), Vector3(sin(k * 2.1) * 0.26, 0, cos(k * 2.1) * 0.26)], 0.02, OLDWOOD, 4)
		cyl("c", Vector3(0, 0.95, 0), 0.33, 0.33, 0.04, 16, PAPER_C)
		for i in 8:
			var a := TAU * i / 8.0
			tri("flat", Vector3(0, 0.994, 0), Vector3(cos(a) * 0.30, 0.994, sin(a) * 0.30), Vector3(cos(a + TAU / 8.0) * 0.30, 0.994, sin(a + TAU / 8.0) * 0.30), Vector3.UP, [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#5a86b8")][i % 4])
		r(Vector3(0.05, 1.03, 0), Vector3(0.42, 0.016, 0.025), 0.7, 0.0, 0.0, Color("#7a4a2c"))
		cyl("c", Vector3(0, 0.99, 0), 0.02, 0.02, 0.06, 6, BRASS)
		solid(-0.34, 0.34, -0.34, 0.34, 1.0))


## 一片糖画：鱼、兔子、蝴蝶、龙
func _sugar_art(p: Vector3, kind: int, flat_ := false) -> void:
	var c := Color("#dd9430")
	var shapes := [
		[Vector2(-0.16, 0.1), Vector2(-0.06, 0.2), Vector2(0.06, 0.18), Vector2(0.12, 0.12), Vector2(0.2, 0.2), Vector2(0.2, 0.02), Vector2(0.12, 0.09), Vector2(0.04, 0.02), Vector2(-0.08, 0.02)],
		[Vector2(-0.1, 0.0), Vector2(0.1, 0.0), Vector2(0.13, 0.12), Vector2(0.08, 0.2), Vector2(0.09, 0.34), Vector2(0.03, 0.22), Vector2(-0.01, 0.35), Vector2(-0.03, 0.21), Vector2(-0.12, 0.13)],
		[Vector2(0, 0.06), Vector2(0.16, 0.0), Vector2(0.12, 0.12), Vector2(0.2, 0.26), Vector2(0.02, 0.18), Vector2(-0.02, 0.18), Vector2(-0.2, 0.26), Vector2(-0.12, 0.12), Vector2(-0.16, 0.0)],
		[Vector2(-0.18, 0.02), Vector2(-0.08, 0.12), Vector2(0.02, 0.04), Vector2(0.12, 0.14), Vector2(0.2, 0.3), Vector2(0.1, 0.26), Vector2(0.0, 0.16), Vector2(-0.1, 0.24), Vector2(-0.2, 0.14)],
	]
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) if flat_ else Basis(), p if not flat_ else Vector3(p.x, 0.855, p.z))
	prism(shapes[kind % 4], 0.0, 0.012, c, xf, "shiny")
	if not flat_:
		rod([p + Vector3(0, -0.26, 0.006), p + Vector3(0, 0.1, 0.006)], 0.007, WOOD_L, 4)


## 面人、吹糖人
func _dough_stall() -> void:
	stand(-113.0, 44.95, 0.0, 1.0, func() -> void:
		_booth(2.1, [Color("#c98f3e"), PAPER_C], Color("#7a5a2e"), "面 人", 2.3)
		for k in 2:
			b(-0.85, 0.85, 0.80 + k * 0.20, 0.84 + k * 0.20, -0.30 - k * 0.26, -0.06 - k * 0.26, Color("#c9a060"))
			b(-0.85, 0.85, 0.80, 0.80 + k * 0.20, -0.32 - k * 0.24, -0.30 - k * 0.24, Color("#a98048"))
		small(func() -> void:
			for i in 11:
				_dough_doll(Vector3(-0.75 + (i % 6) * 0.30 + (0.15 if i > 5 else 0.0), 0.84 + 0.20 * (i / 6), -0.18 - 0.26 * (i / 6)), i)
			_monkey_king(Vector3(0.0, 1.04, -0.60))
			for i in 5:      # 一团一团的彩面
				ell(Vector3(0.70 + 0.07 * (i % 2), 0.83, -0.66 + i * 0.05), Vector3(0.045, 0.03, 0.045), [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#f4efe4"), Color("#3a3238")][i], 6, 4)))


## 插在当中最高的一个：孙猴子，扛着金箍棒，两根翎子
func _monkey_king(p: Vector3) -> void:
	rod([p, p + Vector3(0, 0.22, 0)], 0.008, WOOD_L, 3)
	for s: float in [-1.0, 1.0]:
		rod([p + Vector3(s * 0.03, 0.34, 0), p + Vector3(s * 0.07, 0.26, 0.02), p + Vector3(s * 0.05, 0.18, 0)], 0.022, Color("#d8433a"), 5)
		rod([p + Vector3(s * 0.05, 0.45, 0), p + Vector3(s * 0.12, 0.42, 0.04), p + Vector3(s * 0.10, 0.51, 0.06)], 0.018, Color("#e6b84a"), 5)
		rod([p + Vector3(s * 0.03, 0.63, 0), p + Vector3(s * 0.09, 0.76, -0.02), p + Vector3(s * 0.19, 0.78, -0.03)], 0.006, Color("#d8433a"), 3)
		ell(p + Vector3(s * 0.018, 0.56, 0.048), Vector3(0.009, 0.009, 0.006), Color("#2b2a33"), 5, 3, "flat")
	lathe(p + Vector3(0, 0.31, 0), [[0.075, 0.0], [0.05, 0.05], [0.055, 0.15], [0.02, 0.18]], Color("#e6b84a"), 8)
	ell(p + Vector3(0, 0.55, 0), Vector3(0.058, 0.060, 0.052), Color("#a8622f"), 8, 6)
	ell(p + Vector3(0, 0.545, 0.022), Vector3(0.040, 0.046, 0.036), Color("#f3c9a0"), 7, 5)
	cyl("c", p + Vector3(0, 0.585, 0), 0.062, 0.05, 0.03, 8, FAIR_GOLD)
	rod([p + Vector3(-0.19, 0.47, 0.07), p + Vector3(0.19, 0.54, 0.05)], 0.010, Color("#c8382e"), 4)


func _dough_doll(p: Vector3, i: int) -> void:
	var c: Color = [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#5a86b8"), Color("#9a74a8")][i % 5]
	rod([p, p + Vector3(0, 0.14, 0)], 0.006, WOOD_L, 3)
	lathe(p + Vector3(0, 0.12, 0), [[0.07, 0.0], [0.04, 0.13], [0.02, 0.15]], c, 7)
	ell(p + Vector3(0, 0.31, 0), Vector3(0.042, 0.045, 0.04), Color("#f3d6bd"), 7, 5)
	ell(p + Vector3(0, 0.33, -0.010), Vector3(0.045, 0.042, 0.042), Color("#1f1b20"), 6, 4)
	ell(p + Vector3(0, 0.375, 0), Vector3(0.03, 0.02, 0.02), FAIR_GOLD, 5, 3)


## 风车、面具、拨浪鼓：后头竖一面竹架子，风车插满了，自己转
func _pinwheel_stall() -> void:
	stand(-109.9, 44.75, 0.0, 1.0, func() -> void:
		_booth(2.5, [EAVE_G, PAPER_C], Color("#2f5a4c"), "风 车", 2.6)
		for x: float in [-1.1, 1.1]:
			rod([Vector3(x, 0.0, -1.12), Vector3(x, 2.5, -1.12)], 0.022, WOOD_L, 5)
		for i in 3:
			rod([Vector3(-1.15, 1.25 + i * 0.52, -1.12), Vector3(1.15, 1.25 + i * 0.52, -1.12)], 0.016, WOOD_L, 4)
		small(func() -> void:
			for i in 5:
				_opera_mask(Vector3(-0.88 + i * 0.44, 1.48, -1.06), i)
			for i in 4:      # 拨浪鼓
				var p := Vector3(0.35 + i * 0.18, 0.80, -0.38 + 0.1 * (i % 2))
				rod([p, p + Vector3(0, 0.16, 0)], 0.009, WOOD_L, 4)
				cyl("c", p + Vector3(-0.03, 0.20, 0), 0.05, 0.05, 0.05, 9, [Color("#c8382e"), Color("#2e8b7a")][i % 2])
			for i in 4:
				ell(Vector3(-0.95 + i * 0.22, 0.90, -0.5 + 0.1 * (i % 2)), Vector3.ONE * 0.10, [Color("#d9485f"), Color("#e6b84a"), Color("#5a86b8"), Color("#2e8b7a")][i], 9, 6))
		for i in 9:
			_fair_pinwheel(Vector3(-0.96 + (i % 5) * 0.48 + (0.24 if i > 4 else 0.0), 1.98 + 0.46 * (i / 5), -1.0), i, 0.20)
		for i in 4:
			var x := -0.9 + i * 0.3
			rod([Vector3(x, 0.8, -0.22), Vector3(x, 1.28 + 0.08 * (i % 2), -0.16)], 0.008, WOOD_L, 3)
			_fair_pinwheel(Vector3(x, 1.28 + 0.08 * (i % 2), -0.14), i + 3, 0.17))


func _opera_mask(p: Vector3, i: int) -> void:
	var c: Color = [Color("#c8382e"), Color("#efe6d2"), Color("#e6b84a"), Color("#2f6f7a"), Color("#4a3f46")][i % 5]
	ell(p, Vector3(0.15, 0.19, 0.06), c, 10, 7)
	for s: float in [-1.0, 1.0]:
		ell(p + Vector3(s * 0.06, 0.03, 0.05), Vector3(0.034, 0.024, 0.012), Color("#f4efe4") if i == 4 else Color("#1f1b20"), 7, 4, "flat")
		r(p + Vector3(s * 0.065, 0.09, 0.045), Vector3(0.08, 0.022, 0.008), 0.0, 0.0, s * 0.45, FAIR_GOLD if i == 4 else Color("#1f1b20"), "flat")
	r(p + Vector3(0, 0.0, 0.06), Vector3(0.02, 0.10, 0.012), 0.0, 0.0, 0.0, Color("#f4efe4"), "flat")
	r(p + Vector3(0, -0.10, 0.045), Vector3(0.09, 0.022, 0.008), 0.0, 0.0, 0.0, Color("#7d1f22"), "flat")


## 会转的风车。一只一个节点，所以走远了就不画；转在 tick 里
func _fair_pinwheel(p: Vector3, i: int, rad: float) -> void:
	nested(func() -> void:
		var cols := [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#5a86b8"), Color("#efe6d2")]
		for k in 4:
			var a := TAU * k / 4.0
			var d := Vector3(cos(a), sin(a), 0)
			var e := Vector3(-d.y, d.x, 0)
			for s: float in [1.0, -1.0]:
				tri("c", Vector3.ZERO, d * rad, d * rad * 0.74 + e * rad * 0.60 + Vector3(0, 0, 0.03), Vector3(0, 0, s), cols[(k + i) % 5] if s > 0.0 else (cols[(k + i) % 5] as Color).darkened(0.15))
		ell(Vector3(0, 0, 0.02), Vector3.ONE * 0.022, PAPER_C, 5, 3)
		var n := Node3D.new()
		n.position = p
		add_child(n)
		super_commit(n)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 20.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spins.append([n, Vector3.BACK, 2.0 + 0.7 * (i % 4)]))


func super_commit(n: Node3D) -> void:
	_commit(n, false)


func tick(delta: float, x := 0.0) -> void:
	super.tick(delta, x)
	for s: Array in _spins:
		var n := s[0] as Node3D
		if n.global_position.distance_squared_to(_eye) < 400.0:
			n.rotate_object_local(s[1], float(s[2]) * delta * (0.7 + 0.3 * sin(_t * 0.7 + n.position.x)))


## 套圈：红布铺一地，摆着瓷兔子、暖壶、小黄鸭，当中一只大瓷瓶；前头一道绳
func _ring_toss() -> void:
	stand(-100.9, 60.3, -0.55, -0.85, func() -> void:
		var z0 := -1.35
		bx("flat", -1.95, 1.95, 0.017, 0.028, z0, 0.55, Color("#a83a38"))
		for q: Array in [[-1.95, 1.95, z0, z0 + 0.09], [-1.95, 1.95, 0.46, 0.55], [-1.95, -1.86, z0, 0.55], [1.86, 1.95, z0, 0.55]]:
			bx("flat", q[0], q[1], 0.028, 0.032, q[2], q[3], FAIR_GOLD)
		for x: float in [-1.95, 0.0, 1.95]:
			rod([Vector3(x, 0, 0.95), Vector3(x, 0.46, 0.95)], 0.022, WOOD_L, 5)
		for x: float in [-1.95, 0.0]:
			_wire(Vector3(x, 0.42, 0.95), Vector3(x + 1.95, 0.42, 0.95), 0.04)
		small(func() -> void:
			for i in 5:
				_china_rabbit(Vector3(-1.6 + i * 0.36, 0.03, 0.22 - 0.10 * (i % 2)), Color("#f4efe4") if i % 2 else Color("#f0d9c4"))
			for i in 3:
				thermos(Vector3(0.95 + i * 0.30, 0.03, -0.55 + 0.20 * (i % 2)), [Color("#3f8a78"), Color("#c4574a"), Color("#e0b04a")][i])
			for i in 4:
				prop("duck_toy", Vector3(0.45 + i * 0.36, 0.03, 0.16), 0.5 - 0.35 * i, 0.95)
			_basin(Vector3(-1.35, 0.03, -0.62), 0.22, Color("#eef1ec"))
			_basin(Vector3(-0.78, 0.03, -0.50), 0.19, Color("#f0cdd0"))
			for q: Array in [[-1.20, 0.05], [0.55, -0.35], [1.35, 0.25], [-0.2, 0.75]]:
				_fair_hoop(Vector3(q[0], 0.045, q[1]), 0.17, Color("#d2b06a")))
		prop("vase_old", Vector3(0.05, 0.03, -0.85), 0.0, 1.5)
		for s: float in [-1.0, 1.0]:
			rod([Vector3(s * 0.95, 0, z0 - 0.12), Vector3(s * 0.95, 2.1, z0 - 0.12)], 0.025, WOOD_L, 5)
		b(-1.0, 1.0, 1.50, 2.06, z0 - 0.13, z0 - 0.10, PAPER_C)
		words("套 圈", Vector3(0, 1.78, z0 - 0.09), 0.0110, Color("#a83a38"), 45.0)
		b(1.55, 2.0, 0.0, 0.5, 1.15, 1.6, Color("#a5855a"))
		for i in 6:
			_fair_hoop(Vector3(1.78, 0.52 + i * 0.022, 1.37), 0.17, Color("#d2b06a") if i % 2 else Color("#b8483e"))
		solid(-2.0, 2.0, z0 - 0.15, 1.0, 0.45)
		solid(1.5, 2.05, 1.1, 1.65, 0.6))


func _fair_hoop(p: Vector3, rad: float, col: Color) -> void:
	var pts: Array = []
	for i in 11:
		pts.append(p + Vector3(cos(TAU * i / 10.0) * rad, 0, sin(TAU * i / 10.0) * rad))
	rod(pts, 0.011, col, 3)


func _china_rabbit(p: Vector3, c: Color) -> void:
	ell(p + Vector3(0, 0.09, 0), Vector3(0.075, 0.09, 0.075), c, 8, 6)
	ell(p + Vector3(0, 0.21, 0.01), Vector3(0.06, 0.055, 0.055), c, 8, 5)
	for s: float in [-1.0, 1.0]:
		ell(p + Vector3(s * 0.028, 0.31, 0), Vector3(0.017, 0.065, 0.014), c, 5, 4)
		ell(p + Vector3(s * 0.025, 0.22, 0.058), Vector3(0.008, 0.01, 0.006), Color("#8a2430"), 4, 3, "flat")
	bx("flat", p.x - 0.05, p.x + 0.05, p.y + 0.145, p.y + 0.17, p.z + 0.055, p.z + 0.066, RED)


## 糖葫芦：旧自行车后架上绑着草靶子，插满了，四面都是
func _haw_seller() -> void:
	at(pt([-106.95, 43.35]), 0.35, func() -> void:
		_bike_plain(Vector3.ZERO, 0.0, Color("#3a4a44"), false)
		haw_pole(Vector3(-0.48, 0.55, 0.0), 1.15)
		solid(-0.95, 0.95, -0.3, 0.3, 1.0))


func haw_pole(p: Vector3, tall := 1.2) -> void:
	pole(p, 0.022, tall, WOOD_L, 0.022, 6)
	lathe(p + Vector3(0, tall * 0.48, 0), [[0.08, 0.0], [0.13, 0.08], [0.13, 0.60], [0.06, 0.70]], Color("#d2b06a"), 9)
	for y: float in [0.16, 0.40]:
		cyl("c", p + Vector3(0, tall * 0.48 + y, 0), 0.136, 0.136, 0.03, 9, Color("#a07a3a"))
	for i in 20:
		var a := i * 2.4
		var d := Vector3(cos(a), 0.55, sin(a)).normalized()
		var q := p + Vector3(0, tall * 0.56 + 0.50 * i / 20.0, 0) + d * 0.10
		rod([q, q + d * 0.36], 0.006, WOOD_L, 3)
		for k in 4:
			ell(q + d * (0.11 + k * 0.070), Vector3.ONE * 0.037, Color("#d43a2e") if k < 3 or i % 3 else Color("#e88a3a"), 6, 4, "shiny")


## 一大把气球，拴在小板车上
func _balloon_seller() -> void:
	at(pt([-98.35, 44.0]), 0.0, func() -> void:
		b(-0.22, 0.22, 0.0, 0.32, -0.22, 0.22, Color("#8a6a4a"))
		rod([Vector3(0, 0.3, 0), Vector3(0, 1.15, 0)], 0.018, WOOD_L, 5)
		var cols := [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#5a86b8"), Color("#e98a5c"), Color("#efe6d2"), Color("#9a74a8")]
		for i in 15:
			var g := i * 2.399
			var t := 1.0 - 2.0 * (i + 0.5) / 15.0
			var q := Vector3(cos(g) * sqrt(1.0 - t * t) * 0.52, 2.55 + t * 0.50, sin(g) * sqrt(1.0 - t * t) * 0.52)
			rod([Vector3(0, 1.15, 0), q - Vector3(0, 0.22, 0)], 0.004, Color("#8a8070"), 3)
			ell(q, Vector3(0.19, 0.235, 0.19), cols[i % 7], 9, 6, "shiny")
		solid(-0.3, 0.3, -0.3, 0.3, 1.2))


## 老槐树，围一圈石头座
func _elm_seat() -> void:
	var p := pt([-117.1, 54.6])
	tree(p, 3.1, 9.4, 4.0, "huai", 1.0)
	at(p, 0.0, func() -> void:
		for k in 10:
			var a := TAU * k / 10.0
			bc("stone", Vector3(sin(a) * 0.95, 0.225, cos(a) * 0.95), Vector3(0.56, 0.45, 0.34), a, 0.0)
		cyl("earth", Vector3.ZERO, 0.82, 0.82, 0.22, 14)
		solid(-1.05, 1.05, -1.05, 1.05, 0.45)
		solid(-0.3, 0.3, -0.3, 0.3, 3.0)
		season_only(["spring", "summer"], func() -> void:      # 系着红布条
			for k in 7:
				bc("flat", Vector3(sin(k * 0.9) * 0.36, 1.5 + 0.09 * (k % 3), cos(k * 0.9) * 0.36), Vector3(0.05, 0.42, 0.01), k * 0.9, 0.0, RED)))


## 茶汤摊：一把半人高的大铜壶，壶嘴是条龙。看戏的渴了上这儿
func _copper_kettle() -> void:
	stand(-103.9, 57.3, -0.9, -0.44, func() -> void:
		bx("c", -1.0, 0.25, 0.0, 0.70, -0.66, 0.0, Color("#8a3029"))
		for k in 3:
			bx("flat", -0.94 + k * 0.40, -0.60 + k * 0.40, 0.12, 0.58, 0.0, 0.006, Color("#a8443a"))
		bx("wood", -1.05, 0.30, 0.70, 0.75, -0.70, 0.04)
		small(func() -> void:
			for i in 8:
				bowl(Vector3(-0.90 + (i % 4) * 0.20, 0.75 + 0.06 * (i / 4), -0.16), 0.075, 0.06, Color("#f1ece0"), Color("#b5763c"))
			for i in 4:
				cyl("c", Vector3(-0.85 + i * 0.24, 0.75, -0.48), 0.08, 0.08, 0.13, 9, [Color("#3f6f9a"), Color("#e9ebe6")][i % 2]))
		at(Vector3(0.78, 0, -0.30), 0.0, func() -> void:
			legs(-0.30, 0.30, -0.30, 0.30, 0.50, 0.03, IRON)
			bx("c", -0.34, 0.34, 0.50, 0.55, -0.34, 0.34, OLDWOOD)
			lathe(Vector3(0, 0.55, 0), [[0.22, 0.0], [0.30, 0.10], [0.34, 0.30], [0.30, 0.52], [0.17, 0.66], [0.13, 0.72], [0.18, 0.76], [0.18, 0.80], [0.08, 0.90], [0.04, 0.98], [0.0, 1.0]], Color("#c9823a"), 16, "shiny")
			for y: float in [0.68, 1.05]:
				cyl("shiny", Vector3(0, y, 0), 0.335 if y < 1.0 else 0.31, 0.335 if y < 1.0 else 0.30, 0.035, 16, Color("#e0a850"))
			# 龙头壶嘴
			rod([Vector3(-0.28, 0.85, 0), Vector3(-0.50, 1.02, 0), Vector3(-0.52, 1.30, 0), Vector3(-0.70, 1.42, 0)], 0.045, Color("#c9823a"), 7)
			ell(Vector3(-0.72, 1.43, 0), Vector3(0.10, 0.065, 0.06), Color("#e0a850"), 8, 5, "shiny")
			for s: float in [-1.0, 1.0]:
				rod([Vector3(-0.66, 1.47, s * 0.03), Vector3(-0.56, 1.56, s * 0.06), Vector3(-0.50, 1.54, s * 0.08)], 0.011, Color("#e0a850"), 4)
				ell(Vector3(-0.50, 1.28, s * 0.07), Vector3.ONE * 0.045, Color("#d9483c"), 6, 4)
			rod([Vector3(0.26, 1.18, 0), Vector3(0.46, 1.20, 0), Vector3(0.48, 0.92, 0), Vector3(0.33, 0.86, 0)], 0.022, Color("#8a5a2c"), 5)
			vapor(Vector3(0, 1.55, 0), 0.7, 1.2, Color(0.97, 0.95, 0.92), 0.7))
		_umbrella(Vector3(-0.35, 0, -0.95), 2.9, 1.35, [Color("#b8483e"), Color("#f0e4cc")])
		b(-0.95, -0.15, 1.72, 2.06, -0.93, -0.90, Color("#8c2f2b"))
		words("茶 汤", Vector3(-0.55, 1.89, -0.89), 0.0070, Color("#f3cf7a"), 40.0)
		solid(-1.05, 1.15, -1.0, 0.05, 1.3))


## 空地一圈是褪了色的红庙墙，绿瓦帽；别处的墙照旧
func hang_wall(w: Dictionary, k: int) -> bool:
	if area != "zaoshi" or absf(float(w["高"]) - 2.6) > 0.01:
		return super.hang_wall(w, k)
	var a := pt(w["从"])
	var c := pt(w["到"])
	var run := a.distance_to(c)
	if run < 0.05:
		return true
	at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), func() -> void:
		var h := 2.6
		var x := run * 0.5 + 0.10
		bx("templewall", -x, x, 0.42, h - 0.12, -0.14, 0.14)
		bx("stone", -x, x, 0.0, 0.42, -0.18, 0.18)
		bx("c", -x, x, h - 0.22, h - 0.12, -0.20, 0.20, CAP)
		if run < 0.8:
			return
		for s: float in [1.0, -1.0]:
			quad(along("glazed"), Vector3(-x, h - 0.12, s * 0.34), Vector3(x, h - 0.12, s * 0.34), Vector3(x, h + 0.12, 0), Vector3(-x, h + 0.12, 0), Vector3(0, 0.82, s * 0.57))
			quad("c", Vector3(-x, h - 0.12, s * 0.34), Vector3(x, h - 0.12, s * 0.34), Vector3(x, h - 0.18, s * 0.30), Vector3(-x, h - 0.18, s * 0.30), Vector3(0, 0, s), EAVE_G.darkened(0.2))
		bx("c", -x, x, h + 0.10, h + 0.20, -0.07, 0.07, Color("#56685f"))
		if run > 5.0:      # 花窗似的圆光，一段墙一两个
			for i in int(run / 5.0):
				var u := (i + 0.5) / int(run / 5.0) * run - run * 0.5
				for s: float in [1.0, -1.0]:
					at(Vector3(u, 1.45, 0), 0.0 if s > 0.0 else PI, func() -> void:
						# 什锦花窗：白灰框子，里头木格，一段墙换一样
						bx("c", -0.46, 0.46, -0.62, 0.62, 0.14, 0.165, CAP)
						bx("c", -0.40, 0.40, -0.56, 0.56, 0.165, 0.178, EAVE_G)
						bx("c", -0.56, 0.56, -0.70, -0.62, 0.14, 0.23, CAP)
						Sheet.card(self, ["lattice_a", "lattice_c", "lattice_b"][posmod(i + roundi(a.x), 3)], Vector3(0, 0, 0.183), 0.72, 1.04)))
	return true


## 拉洋片：一只描金的大箱子，四个圆眼，凑上去看
func _peep_show() -> void:
	stand(-117.5, 59.4, 1.0, 0.0, func() -> void:
		legs(-0.95, 0.95, -0.55, -0.05, 0.62, 0.04, OLDWOOD)
		b(-1.0, 1.0, 0.62, 1.42, -0.60, 0.0, Color("#9c2f2a"))
		b(-1.06, 1.06, 1.42, 1.50, -0.66, 0.06, FAIR_GOLD.darkened(0.1))
		b(-0.82, 0.82, 1.50, 2.42, -0.44, -0.16, Color("#27566a"))
		b(-0.90, 0.90, 2.42, 2.50, -0.48, -0.10, FAIR_GOLD.darkened(0.1))
		upturned_lid(0.0, 2.50, -0.30)
		for s: float in [1.0, -1.0]:
			at(Vector3(0, 0, -0.30), 0.0 if s > 0.0 else PI, func() -> void:
				Sheet.card(self, "backdrop", Vector3(0, 1.96, 0.146), 1.52, 0.78))      # 画片：海上日出
		Sheet.strip(self, "cloudband", Vector3(-0.98, 1.30, 0.006), Vector3(0.98, 1.30, 0.006), 0.10)
		for i in 4:
			var x := -0.72 + i * 0.48
			cyl_out(Vector3(x, 1.08, 0.0), 0.13, 0.05, FAIR_GOLD)
			cyl_out(Vector3(x, 1.08, 0.05), 0.10, 0.004, Color("#1d171c"))
		words("往里头瞧", Vector3(0, 0.80, 0.012), 0.0052, Color("#f3cf7a"), 30.0)
		for x: float in [-0.93, 0.93]:
			red_lamp(Vector3(x, 2.40, -0.1), 0.6)
		bench(-0.9, 0.9, 0.62, 0.34, Color("#8a5f3e"), 0.11)
		solid(-1.05, 1.05, -0.66, 0.78, 1.5))


## 朝 +Z 伸出来的一小截圆筒
func cyl_out(p: Vector3, rad: float, l: float, col: Color) -> void:
	prism(arc(p.x, p.y, rad, rad, 14, 0.0, TAU - 0.45), p.z, p.z + l, col)


func upturned_lid(x: float, y: float, z: float) -> void:
	prism([Vector2(x - 1.0, y + 0.06), Vector2(x - 0.72, y), Vector2(x + 0.72, y), Vector2(x + 1.0, y + 0.06), Vector2(x + 0.5, y + 0.26), Vector2(x, y + 0.36), Vector2(x - 0.5, y + 0.26)], z - 0.24, z + 0.24, EAVE_G)
