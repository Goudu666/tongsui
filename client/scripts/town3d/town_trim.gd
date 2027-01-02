extends RefCounted
## 花饰总图（client/art3d/trim/trim.png，tools/art/build_trim.py 画的）怎么往街上贴。哪片街、地铁站都能用，给它一个 town_kit 的搭手：
##   const Trim := preload("res://scripts/town3d/town_trim.gd")
##   Trim.strip(self, "cornice", a, b2, 0.5)          从 a 到 b2 一条，高 0.5 米；a 在左、b2 在右，给的是下沿。花样一个接一个铺过去
##   Trim.beam(self, "beam", a, b2, 0.45)             一根彩画枋子：两头的箍头藻头不变形，只拉当中的枋心
##   Trim.card(self, "cartouche", mid, 1.2, 0.9)      一块，脸朝 +Z；turn 给弧度就转过去
##   Trim.part(self, "label", 3, 16, mid, w, h)       一排里的第几个
## 都在 at() 的坐标里搭，跟别的东西一起挪。一条两个面，不投影子，一格地（12 米）一次绘制。贴在墙上离墙 2 毫米以上，不然打架。
## 透空的：iron crest hang seat queti cartouche pediment keystone rosette capital fan grille_* hatch_* tile_end_* drip fu plates flyers。
## 浅色的（石膏、铁花格、门板、百叶、楼面）乘 col 换颜色；glow 给几成，夜里就自己亮几成。

const SHEET := preload("res://art3d/trim/trim.png")
const SHADER := preload("res://shaders/3d/town_trim.gdshader")
const SIZE := Vector2(2048.0, 4096.0)
const CUT := {
	"beam": Rect2(0, 0, 2048, 192), "beam_b": Rect2(0, 192, 2048, 128), "cloudband": Rect2(0, 320, 2048, 48), "rafter": Rect2(0, 368, 2048, 56),
	"hang": Rect2(0, 424, 2048, 136), "cornice": Rect2(0, 560, 2048, 128), "garland": Rect2(0, 688, 2048, 128), "iron": Rect2(0, 816, 2048, 192),
	"label": Rect2(0, 1008, 2048, 160), "spine": Rect2(0, 1168, 2048, 160), "seat": Rect2(0, 1328, 2048, 128), "queti": Rect2(0, 1456, 256, 160),
	"capital": Rect2(256, 1456, 256, 160), "keystone": Rect2(512, 1456, 128, 160), "rosette": Rect2(640, 1456, 128, 160), "lattice_a": Rect2(768, 1456, 256, 384),
	"lattice_b": Rect2(1024, 1456, 256, 384), "lattice_c": Rect2(1280, 1456, 256, 384), "glass": Rect2(1536, 1456, 256, 384), "picture": Rect2(1792, 1456, 256, 384),
	"cartouche": Rect2(0, 1616, 384, 288), "fan": Rect2(384, 1616, 384, 192), "pediment": Rect2(384, 1808, 384, 96), "map": Rect2(768, 1840, 1280, 104),
	"tile": Rect2(768, 1944, 104, 104), "crest": Rect2(0, 1904, 768, 144), "ads": Rect2(872, 1944, 1176, 104), "grille_a": Rect2(0, 2048, 256, 256),
	"grille_b": Rect2(256, 2048, 256, 256), "grille_c": Rect2(512, 2048, 256, 256), "grille_d": Rect2(768, 2048, 256, 256), "floor_a": Rect2(1024, 2048, 256, 256),
	"floor_b": Rect2(1280, 2048, 256, 256), "floor_c": Rect2(1536, 2048, 256, 256), "fu": Rect2(1792, 2048, 256, 256), "door_a": Rect2(0, 2304, 256, 512),
	"door_b": Rect2(256, 2304, 256, 512), "louver": Rect2(512, 2304, 256, 512), "window_a": Rect2(768, 2304, 512, 256), "window_b": Rect2(768, 2560, 512, 256),
	"facade": Rect2(1280, 2304, 512, 512), "hatch_a": Rect2(1792, 2304, 256, 256), "hatch_b": Rect2(1792, 2560, 256, 256), "hatch_c": Rect2(0, 2816, 256, 256),
	"tile_end_a": Rect2(256, 2816, 128, 128), "tile_end_b": Rect2(384, 2816, 128, 128), "tile_end_c": Rect2(512, 2816, 128, 128), "drip": Rect2(640, 2816, 128, 128),
	"plates": Rect2(256, 2944, 512, 128), "flyers": Rect2(768, 2816, 1280, 256), "lotus_leaf": Rect2(0, 3072, 512, 512), "lotus_flower": Rect2(512, 3072, 256, 256),
	"petal": Rect2(768, 3072, 128, 256), "sepal": Rect2(896, 3072, 128, 256), "wisteria": Rect2(1024, 3072, 192, 512), "bark": Rect2(1216, 3072, 320, 512),
	"bloom_rose": Rect2(512, 3328, 128, 128), "bloom_daisy": Rect2(640, 3328, 128, 128), "bloom_mum": Rect2(768, 3328, 128, 128), "bloom_peony": Rect2(896, 3328, 128, 128),
	"bloom_poppy": Rect2(512, 3456, 128, 128), "bloom_plum": Rect2(640, 3456, 128, 128), "bloom_hydrangea": Rect2(768, 3456, 128, 128),
	"bloom_marigold": Rect2(896, 3456, 128, 128), "bed_mix": Rect2(0, 3584, 512, 256), "bed_tulip": Rect2(512, 3584, 512, 256), "bed_lavender": Rect2(0, 3840, 512, 256),
	"bed_rose": Rect2(512, 3840, 512, 256), "backdrop": Rect2(1024, 3584, 1024, 512), "sun_flower": Rect2(1536, 3072, 256, 512), "reed": Rect2(1792, 3072, 256, 512),
}
const END := 4.35                ## 枋子两头不许拉的那一截有几个高（箍头、盒子、藻头、枋心的尖）


static func _ready_mat(kit: Node3D) -> void:
	if kit._mats.has("trim"):
		return
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("sheet", SHEET)
	kit._mats["trim"] = m


## 最底下一层：四个角自己给。a 左下、b2 右下、c 右上、d 左上，u 是图上的格子（像素）
static func quad(kit: Node3D, u: Rect2, a: Vector3, b2: Vector3, c: Vector3, d: Vector3, col := Color.WHITE, glow := 0.0) -> void:
	_ready_mat(kit)
	var st: SurfaceTool = kit._tool("trim")
	var n := (b2 - a).cross(d - a).normalized()
	var k := Color(col.r, col.g, col.b, 1.0 - glow)
	var lo := u.position + Vector2(0.0, 1.0)
	var hi := u.end - Vector2(0.0, 1.0)
	for q: Array in [[a, lo.x, hi.y], [c, hi.x, lo.y], [b2, hi.x, hi.y], [a, lo.x, hi.y], [d, lo.x, lo.y], [c, hi.x, lo.y]]:
		st.set_color(k)
		st.set_normal(n)
		st.set_uv(Vector2(q[1], q[2]) / SIZE)
		st.add_vertex(q[0])


static func cut(key: String) -> Rect2:
	return CUT[key]


## 一条：下沿从 a 到 b2（a 在看的人左手），高 h。整行的花样照原来的比例一直铺；span 给了米数就拿它当图上一整行的长。lean 往外斜多少（挑檐）
static func strip(kit: Node3D, key: String, a: Vector3, b2: Vector3, h: float, col := Color.WHITE, glow := 0.0, span := 0.0, lean := 0.0) -> void:
	var r := cut(key)
	var run := b2 - a
	var out := run.cross(Vector3.UP).normalized()
	var up := Vector3.UP * h + out * lean
	var one := span if span > 0.0 else h * r.size.x / r.size.y
	var n := run.length() / one
	# 整行的是 2048 宽，横着能绕回来；凑成整格子（一行八格、十六格、三十二格都是八的倍数），两头不切半朵花
	n = maxf(roundf(n * 8.0) / 8.0, 0.125)
	quad(kit, Rect2(r.position, Vector2(r.size.x * n, r.size.y)), a, b2, b2 + up, a + up, col, glow)


## 围着一圈：长 w 深 d 的一座房子，正中在原点，下沿高 y，四面都贴。faces 里 0 正脸 1 右 2 后 3 左
static func ring(kit: Node3D, key: String, w: float, d: float, y: float, h: float, col := Color.WHITE, faces := [0, 1, 2, 3], lean := 0.0) -> void:
	var x := w * 0.5
	var z := d * 0.5
	var c: Array = [Vector3(-x, y, z), Vector3(x, y, z), Vector3(x, y, -z), Vector3(-x, y, -z)]
	for i: int in faces:
		strip(kit, key, c[i], c[(i + 1) % 4], h, col, 0.0, 0.0, lean)


## 一根彩画枋子的一面
static func beam(kit: Node3D, key: String, a: Vector3, b2: Vector3, h: float, col := Color.WHITE) -> void:
	var r := cut(key)
	var l := a.distance_to(b2)
	var dir := (b2 - a) / l
	var up := Vector3.UP * h
	var e := minf(END * h, l * 0.40)
	var ue := END * r.size.y
	quad(kit, Rect2(r.position, Vector2(ue, r.size.y)), a, a + dir * e, a + dir * e + up, a + up, col)
	# 当中：短的枋子只取正中那一截，火珠不压扁
	var mid := l - e * 2.0
	var um := minf(r.size.x - ue * 2.0, maxf(mid / h * r.size.y, r.size.y * 1.2))
	quad(kit, Rect2(r.position + Vector2((r.size.x - um) * 0.5, 0.0), Vector2(um, r.size.y)), a + dir * e, b2 - dir * e, b2 - dir * e + up, a + dir * e + up, col)
	quad(kit, Rect2(r.position + Vector2(r.size.x - ue, 0.0), Vector2(ue, r.size.y)), b2 - dir * e, b2, b2 + up, b2 - dir * e + up, col)


## 一根枋子四面：前后两面彩画、底下一面。沿 X 走，正中在 mid（高的正中），长 l 高 h 厚 t
static func timber(kit: Node3D, key: String, mid: Vector3, l: float, h: float, t: float) -> void:
	var x := Vector3(l * 0.5, 0, 0)
	var y := Vector3(0, h * 0.5, 0)
	var z := Vector3(0, 0, t * 0.5)
	beam(kit, key, mid - x - y + z, mid + x - y + z, h)
	beam(kit, key, mid + x - y - z, mid - x - y - z, h)
	var r := cut("cloudband")
	quad(kit, Rect2(r.position, Vector2(r.size.x * maxf(roundf(l / 2.4), 1.0) * 0.5, r.size.y)), mid - x - y - z, mid + x - y - z, mid + x - y + z, mid - x - y + z)


## 一块：正中在 mid，脸朝 +Z，turn 绕竖轴转多少弧度
static func card(kit: Node3D, key: String, mid: Vector3, w: float, h: float, turn := 0.0, col := Color.WHITE, glow := 0.0, flip := false) -> void:
	_card(kit, cut(key), mid, w, h, turn, col, glow, flip)


## 一排 n 个里的第 i 个
static func part(kit: Node3D, key: String, i: int, n: int, mid: Vector3, w: float, h: float, turn := 0.0, col := Color.WHITE, glow := 0.0) -> void:
	var r := cut(key)
	var s := r.size.x / n
	_card(kit, Rect2(r.position + Vector2(s * (i % n), 0), Vector2(s, r.size.y)), mid, w, h, turn, col, glow, false)


static func _card(kit: Node3D, r: Rect2, mid: Vector3, w: float, h: float, turn: float, col: Color, glow: float, flip: bool) -> void:
	var x := Vector3(cos(turn), 0, -sin(turn)) * w * 0.5
	var y := Vector3(0, h * 0.5, 0)
	r = r.grow_individual(-3.0, -2.0, -3.0, -2.0)      # 离格子边让三个点：走远了图一糊，隔壁那格的颜色会渗成一条细线
	if flip:
		r = Rect2(r.position.x + r.size.x, r.position.y, -r.size.x, r.size.y)
	quad(kit, r, mid - x - y, mid + x - y, mid + x + y, mid - x + y, col, glow)


## 平铺在地上的一片：x0..x1、z0..z1，一格图 one 米见方（花砖、井盖）。花砖不能绕回来，一格一格铺
static func lay(kit: Node3D, key: String, x0: float, x1: float, z0: float, z1: float, y: float, one: float, col := Color.WHITE) -> void:
	var r := cut(key).grow(-1.0)
	var nx := maxi(roundi((x1 - x0) / one), 1)
	var nz := maxi(roundi((z1 - z0) / one), 1)
	var sx := (x1 - x0) / nx
	var sz := (z1 - z0) / nz
	for i in nx:
		for j in nz:
			var a := Vector3(x0 + i * sx, y, z0 + (j + 1) * sz)
			quad(kit, r, a, a + Vector3(sx, 0, 0), a + Vector3(sx, 0, -sz), a + Vector3(0, 0, -sz), col)


## 花坛里的一垄：图上 2 比 1 的一丛一丛，挨着摆，两面看都行。a 到 b2 是根，h 是多高
static func row(kit: Node3D, key: String, a: Vector3, b2: Vector3, h: float, col := Color.WHITE) -> void:
	var l := a.distance_to(b2)
	var r := cut(key)
	var n := maxi(1, roundi(l / (h * r.size.x / r.size.y)))
	for i in n:
		quad(kit, r.grow_individual(-0.75, 0, -0.75, 0), a.lerp(b2, float(i) / n), a.lerp(b2, (i + 1.0) / n), a.lerp(b2, (i + 1.0) / n) + Vector3.UP * h, a.lerp(b2, float(i) / n) + Vector3.UP * h, col)


## 立着十字交叉的两片：一串紫藤、一丛芦苇、一棵向日葵。top 给的是上头正中，往下挂 h；turn 转多少
static func cross(kit: Node3D, key: String, top: Vector3, w: float, h: float, turn := 0.0, col := Color.WHITE) -> void:
	for k in 2:
		card(kit, key, top - Vector3(0, h * 0.5, 0), w, h, turn + PI * 0.5 * k, col)


## 一朵花：中间鼓起来的四个面，脸朝 out。col 给大概的颜色，自己挑像的那种花
static func bloom(kit: Node3D, p: Vector3, r: float, col: Color, out := Vector3.UP) -> void:
	_ready_mat(kit)
	var kind := "bloom_daisy"
	var tint := Color.WHITE
	var hue := col.h * 360.0
	if col.s < 0.20:
		tint = Color(1.0, 0.99, 0.96).lerp(col, 0.25)
	elif hue < 14.0 or hue > 340.0:
		kind = "bloom_rose" if col.s > 0.45 else "bloom_peony"
	elif hue < 26.0:
		kind = "bloom_poppy"
	elif hue < 39.0:
		kind = "bloom_marigold"
	elif hue < 65.0:
		kind = "bloom_mum"
	elif hue > 300.0:
		kind = "bloom_plum" if col.s < 0.35 else "bloom_peony"
	else:      # 蓝的紫的：翠菊
		tint = col.lightened(0.18)
	var c := cut(kind)
	var side_ := out.cross(Vector3.FORWARD if absf(out.z) < 0.8 else Vector3.RIGHT).normalized()
	side_ = side_.rotated(out, p.x * 7.0 + p.z * 5.0)
	var up := side_.cross(out).normalized()
	var st: SurfaceTool = kit._tool("trim")
	var mid := (c.position + c.size * 0.5) / SIZE
	var half := c.size * 0.49 / SIZE
	var q: Array = []
	for k: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		q.append([p + (side_ * float(k[0]) + up * float(k[1])) * r * 1.12 - out * r * 0.30, mid + half * Vector2(k[0], -float(k[1])), (out + (side_ * float(k[0]) + up * float(k[1])) * 0.35).normalized()])
	for i in 4:
		var w: Array = [[p + out * r * 0.22, mid, out], q[i], q[(i + 1) % 4]]
		for e: int in [0, 1, 2]:
			st.set_color(tint)
			st.set_normal(w[e][2])
			st.set_uv(w[e][1])
			st.add_vertex(w[e][0])


## 一只圆花球（绣球）：三片圆的互相穿着，哪面看都是满的
static func ball(kit: Node3D, key: String, c: Vector3, r: float, col := Color.WHITE, turn := 0.0) -> void:
	card(kit, key, c, r * 2.0, r * 2.0, turn, col)
	card(kit, key, c, r * 2.0, r * 2.0, turn + PI * 0.5, col)
	var x := Vector3(cos(turn), 0, sin(turn)) * r
	var z := Vector3(-x.z, 0, x.x)
	quad(kit, cut(key), c - x + z, c + x + z, c + x - z, c - x - z, col)


## 圆的、六角的、扇面的窗：把一格花样剪成 seg 边的一片，脸朝 +Z，横半径 rx、竖半径 ry。花窗、圆窗、磨盘都能使
static func pane(kit: Node3D, key: String, c: Vector3, rx: float, ry: float, seg := 16, turn := 0.0, col := Color.WHITE, glow := 0.0) -> void:
	_ready_mat(kit)
	var st: SurfaceTool = kit._tool("trim")
	var u := cut(key)
	var mid := u.get_center()
	var half := u.size * 0.5 - Vector2.ONE
	st.set_color(Color(col.r, col.g, col.b, 1.0 - glow))
	st.set_normal(Vector3.BACK)
	for k in range(1, seg - 1):
		for i: int in [0, k + 1, k]:
			var a := turn + TAU * i / seg
			var e := Vector2(cos(a), sin(a))
			st.set_uv((mid + Vector2(e.x, -e.y) * half) / SIZE)
			st.add_vertex(c + Vector3(e.x * rx, e.y * ry, 0.0))


## 一片弯着的花瓣：从 root 出去，经过 mid 到 tip，宽 w，side 是横着的方向
static func petal(kit: Node3D, key: String, root: Vector3, mid: Vector3, tip: Vector3, side_: Vector3, w: float, col := Color.WHITE) -> void:
	var r := cut(key)
	var half := Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5))
	var low := Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5))
	var s := side_ * w * 0.5
	quad(kit, low, root - s, root + s, mid + s, mid - s, col)
	quad(kit, half, mid - s, mid + s, tip + s, tip - s, col)
