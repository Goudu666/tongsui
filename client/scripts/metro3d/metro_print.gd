extends RefCounted
## 地铁站的画片总图（client/art3d/metro/print.png，tools/art/build_metro.py 画的）怎么往站里贴。和街上的花饰总图（town_trim.gd）一个用法，图不一样。
##   Print.part(self, "poster", 2, 3, 2, mid, 3.3, 1.7, 0.0, 1.0)      三列两行里的第 2 张，脸朝 +Z，末一个是自己亮几成
##   Print.strip(self, "mosaic", a, b2, 0.4)                          一条，a 在看的人左手，给的是下沿；花样照原来的比例一直铺过去
##   Print.wrap(self, "mosaic", c, 0.35, 0.4)                         绕着圆柱子一圈
##   Print.flat(self, "compass", mid, 2.2, 2.2)                       平铺在地上，图的上头朝 -Z
## 一条两个面，不投影子；整站的画片是一种料，一格地（12 米）一次绘制，比一张海报好几个字牌省。

const SHEET := preload("res://art3d/metro/print.png")
const SHADER := preload("res://shaders/3d/town_trim.gdshader")
const SIZE := Vector2(2048.0, 2048.0)
const CUT := {
	"poster": Rect2(0, 0, 2046, 768), "mosaic": Rect2(0, 768, 2048, 96), "inlay": Rect2(0, 864, 2048, 64), "fabric": Rect2(0, 928, 2048, 96), "tall": Rect2(0, 1024, 1200, 360),
	"vend": Rect2(1200, 1024, 400, 360), "fridge": Rect2(1600, 1024, 200, 360), "screen": Rect2(1800, 1024, 248, 200), "xray": Rect2(1800, 1224, 248, 160), "strip": Rect2(0, 1384, 2046, 100),
	"area": Rect2(0, 1484, 564, 420), "compass": Rect2(564, 1484, 564, 564), "signs": Rect2(1128, 1484, 896, 112), "goods": Rect2(0, 1904, 564, 144), "notice": Rect2(1128, 1596, 300, 420),
	"tram": Rect2(1428, 1596, 620, 452),
}


static func quad(kit: Node3D, u: Rect2, a: Vector3, b2: Vector3, c: Vector3, d: Vector3, col := Color.WHITE, glow := 0.0, pile := "print") -> void:
	if not kit._mats.has(pile):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("sheet", SHEET)
		m.set_shader_parameter("lamp", 1.0)
		if pile == "print_line":      # 跟着线路色走的（座椅布），换线的时候 recolor() 改 dye
			m.set_shader_parameter("dye", (kit.line_col as Color).lightened(0.16))
		kit._mats[pile] = m
	var st: SurfaceTool = kit._tool(pile)
	var n := (b2 - a).cross(d - a).normalized()
	var k := Color(col.r, col.g, col.b, 1.0 - glow)
	var lo := u.position + Vector2(0.0, 0.75)
	var hi := u.end - Vector2(0.0, 0.75)
	for q: Array in [[a, lo.x, hi.y], [c, hi.x, lo.y], [b2, hi.x, hi.y], [a, lo.x, hi.y], [d, lo.x, lo.y], [c, hi.x, lo.y]]:
		st.set_color(k)
		st.set_normal(n)
		st.set_uv(Vector2(q[1], q[2]) / SIZE)
		st.add_vertex(q[0])


## 一排里的第 i 个：cols 列 rows 行。正中在 mid，脸朝 +Z，turn 绕竖轴转多少
static func part(kit: Node3D, key: String, i: int, cols: int, rows: int, mid: Vector3, w: float, h: float, turn := 0.0, glow := 0.0, col := Color.WHITE) -> void:
	var r: Rect2 = CUT[key]
	var s := Vector2(r.size.x / cols, r.size.y / rows)
	i = posmod(i, cols * rows)
	var x := Vector3(cos(turn), 0, -sin(turn)) * w * 0.5
	var y := Vector3(0, h * 0.5, 0)
	quad(kit, Rect2(r.position + Vector2(s.x * (i % cols), s.y * (i / cols)), s).grow_individual(-0.75, 0, -0.75, 0), mid - x - y, mid + x - y, mid + x + y, mid - x + y, col, glow)


static func card(kit: Node3D, key: String, mid: Vector3, w: float, h: float, turn := 0.0, glow := 0.0, col := Color.WHITE) -> void:
	part(kit, key, 0, 1, 1, mid, w, h, turn, glow, col)


## 一条。span 给了就是图上一整行（2048）摊成几米；up 是往哪边高（平铺在地上的镶边给水平的方向）
static func strip(kit: Node3D, key: String, a: Vector3, b2: Vector3, h: float, glow := 0.0, span := 0.0, up := Vector3.UP, pile := "print") -> void:
	var r: Rect2 = CUT[key]
	var one := span if span > 0.0 else h * r.size.x / r.size.y
	quad(kit, Rect2(r.position, Vector2(r.size.x * a.distance_to(b2) / one, r.size.y)), a, b2, b2 + up * h, a + up * h, Color.WHITE, glow, pile)


## 绕着圆柱子一圈，c 是下沿的圆心。花样凑成整格子，接头看不出来
static func wrap(kit: Node3D, key: String, c: Vector3, rad: float, h: float, seg := 20) -> void:
	var r: Rect2 = CUT[key]
	var n := maxf(1.0, roundf(TAU * rad / (h * r.size.x / r.size.y) * 8.0)) / 8.0
	for i in seg:
		var a := -TAU * i / seg      # 从外头看是从左往右
		var b2 := -TAU * (i + 1) / seg
		var p := c + Vector3(cos(-a), 0, -sin(-a)) * rad
		var q := c + Vector3(cos(-b2), 0, -sin(-b2)) * rad
		quad(kit, Rect2(r.position + Vector2(r.size.x * n * i / seg, 0), Vector2(r.size.x * n / seg, r.size.y)), p, q, q + Vector3.UP * h, p + Vector3.UP * h)


static func flat(kit: Node3D, key: String, mid: Vector3, w: float, d: float, turn := 0.0) -> void:
	var x := Vector3(cos(turn), 0, -sin(turn)) * w * 0.5
	var z := Vector3(sin(turn), 0, cos(turn)) * d * 0.5
	quad(kit, CUT[key], mid - x + z, mid + x + z, mid + x - z, mid - x - z)
