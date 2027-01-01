extends "res://scripts/town3d/town_house.gd"
## 地铁站的搭法底子（docs/METRO3D.md）。画法是全 3D 那片街的那一套（town_kit.gd），多了这几样：
##   lit / sign     不管几点都自己亮的：灯带、灯箱、屏
##   line           线路色：换一条线只换一个颜色，不用重搭（recolor）
##   floor_*        打过蜡的地，照得见顶上的灯
##   hit / ramp     碰撞和它看得见的样子写在一处，metro_ways.gd 拿去挡人、挡镜头、算路
## 坐标：铁轨顺着 X，站台面是 0，站厅在东头，高 HALL 米。人比真人大三成，门、闸机、座椅都照人放。

const HALL := 4.5                  ## 站厅比站台高多少
const FLOOR := preload("res://shaders/3d/metro_floor.gdshader")
const TUNNEL := preload("res://shaders/3d/metro_tunnel.gdshader")
const Print := preload("res://scripts/metro3d/metro_print.gd")      ## 画片总图：海报、售货机、马赛克、地上的花

const INK_P := Color("#2b2a33")    ## 吊牌的底
const MILK := Color("#efe9dc")     ## 墙板、柱子
const STEEL := Color("#b9bec1")
const STEEL_D := Color("#7d8388")
const WARN := Color("#e8b23a")     ## 盲道、黄线
const LAMPC := Color("#fff6e2")    ## 灯带
const METRO_MATS := {
	"redtile": [1, "#96584a", "#c2a890", Vector2(0.32, 0.085), 0.8, 0.7, 0.12, 0.14, 0.0],        # 楼梯两边的红砖
	"vault": [0, "#ece6d9", "#000000", Vector2.ONE, 0.92, 0.2, 0.0, 0.03, 0.0],                   # 拱顶
	"panel": [2, "#e3ddd0", "#b4aea3", Vector2(1.2, 3.0), 0.6, 0.3, 0.05, 0.04, 0.0],             # 站厅的大墙板
	"cardeck": [6, "#8d8a92", "#000000", Vector2.ONE, 0.8, 0.5, 0.05, 0.05, 0.0],                 # 车里的地胶
	"bed": [6, "#4b474e", "#000000", Vector2.ONE, 0.95, 0.6, 0.3, 0.1, 0.0],                      # 道床
	"line": [6, "#2E8B7A", "#000000", Vector2.ONE, 0.7, 0.1, 0.0, 0.02, 0.0],                     # 线路色，recolor() 换
}
const OWN := ["ceil", "line", "line_lit", "lit", "clear", "floor_p", "floor_h", "tile", "tunnel", "out", "out_win"]     ## 各有各的料，不并进素料里

var line_col := Color("#2E8B7A")
var hits: Array = []        ## [正中, 大小, 朝哪, 前后斜多少, 矮不矮]，引擎坐标


func _metro_mats() -> void:
	_house_mats()
	extra_mats.merge(METRO_MATS, true)
	var l: Array = (METRO_MATS["line"] as Array).duplicate()      # 料单合进一本书以后（town_kit.gd 的 _page），颜色得在开搭前就写对
	l[1] = "#" + line_col.to_html(false)
	extra_mats["line"] = l


func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	if key in ["lit", "line_lit", "out", "out_win", "ceil"]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = line_col if key == "line_lit" else Color.WHITE
		_mats[key] = m
		return m
	if key == "clear":      # 站台门、扶梯的玻璃：淡淡一层，看得见后头
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g.vertex_color_use_as_albedo = true
		g.albedo_color = Color(0.80, 0.91, 0.94, 0.20)
		_mats[key] = g
		return g
	if key == "tunnel":
		var t_ := ShaderMaterial.new()
		t_.shader = TUNNEL
		_mats[key] = t_
		return t_
	if key.trim_suffix("~") == "tile" or key.begins_with("floor_"):
		FLOOR.set_default_texture_parameter("grain", GRAIN)
		var f_ := ShaderMaterial.new()
		f_.shader = FLOOR
		if key.begins_with("tile"):      # 站名墙也用它：花纹跟着墙走，车开起来的时候砖缝不会自己飘
			f_.set_shader_parameter("upright", 1.0)
			f_.set_shader_parameter("col_a", Color("#d8d2c5"))
			f_.set_shader_parameter("col_b", Color("#a9a39a"))
			f_.set_shader_parameter("cell", 0.6)
		_mats[key] = f_
		return f_
	var out := super._mat(key)
	if key == "line":
		(out as ShaderMaterial).set_shader_parameter("col_a", line_col)
	return out


func _plain(key: String) -> String:
	return key if key.trim_suffix("~") in OWN else super._plain(key)


func _hull_ok(key: String, z: float, size: Vector3) -> bool:
	if key.trim_suffix("~") in OWN or key.trim_suffix("~") in ["redtile", "vault", "panel", "bed", "cardeck"]:
		return false
	return super._hull_ok(key, z, size)


## 换一条线：只动颜色
func recolor(col: Color) -> void:
	line_col = col
	if _pages.has("line"):
		var i := int(_pages["line"])
		var was: Vector4 = _book["book_a"][i]
		_book["book_a"][i] = Vector4(col.r, col.g, col.b, was.w)
		var full: PackedVector4Array = (_book["book_a"] as PackedVector4Array).duplicate()
		full.resize(64)
		(_mat("book") as ShaderMaterial).set_shader_parameter("book_a", full)
	if _mats.has("print_line"):
		(_mats["print_line"] as ShaderMaterial).set_shader_parameter("dye", col.lightened(0.16))
	if _mats.has("line"):
		(_mats["line"] as ShaderMaterial).set_shader_parameter("col_a", col)
	if _mats.has("line_lit"):
		(_mats["line_lit"] as StandardMaterial3D).albedo_color = col


# ---------------------------------------------------------------- 撞得着的

## 一块撞得着的。low：矮的，挡人不挡镜头
func hit(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, low := false) -> void:
	hits.append([frame * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)), frame.basis.get_euler().y, 0.0, low])


## 一块斜板：顺着 -Z 往上走，从 (z0, y0) 到 (z1, y1)
func ramp(x0: float, x1: float, z0: float, y0: float, z1: float, y1: float) -> void:
	var run := Vector2(z1 - z0, y1 - y0)
	var tilt := atan2(run.y, -run.x)
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var up := Vector3(0, cos(tilt), sin(tilt))
	hits.append([frame * (mid - up * 0.15), Vector3(absf(x1 - x0), 0.3, run.length() + 0.1), frame.basis.get_euler().y, tilt, false])


## 看得见又撞得着的盒子
func solid_box(key: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col := Color.WHITE, low := false) -> void:
	bx(key, x0, x1, y0, y1, z0, z1, col)
	hit(x0, x1, y0, y1, z0, z1, low)


# ---------------------------------------------------------------- 牌子、灯箱

## 站里的字：不吃场景的光（牌子都是自己亮的）
func sign_text(text: String, p: Vector3, px: float, col: Color, far := 30.0, left := false) -> Label3D:
	var l := words(text, p, px, col, far)
	l.shaded = false
	if left:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## 顶上吊下来的导向牌：墨底白字，一头一块线路色。两面都有字（背面的箭头得反过来，所以字分两份给）。
## 每面：[[字, x, 多大, "ink" / "line" / "warn"], …]
func hanging(x: float, y: float, z: float, yaw: float, w: float, front: Array, back: Array, roof: float, h := 0.56) -> void:
	at(Vector3(x, y, z), yaw, func() -> void:
		bx("c", -w * 0.5, w * 0.5, -h * 0.5, h * 0.5, -0.07, 0.07, INK_P)
		bx("line", -w * 0.5, w * 0.5, -h * 0.5 - 0.05, -h * 0.5, -0.07, 0.07)
		for s: float in [-0.38, 0.38]:
			rod([Vector3(s * w, h * 0.5, 0), Vector3(s * w, roof - y, 0)], 0.018, STEEL_D, 5)
		for i in 2:
			at(Vector3.ZERO, PI * i, func() -> void:
				for t: Array in [front, back][i]:
					var kind := str(t[3]) if t.size() > 3 else "ink"
					var px := float(t[2])
					if kind != "ink":      # 字底下垫一块颜色
						var half := px * 52.0 * maxf(0.72, 0.52 * (str(t[0]).length()))
						bx("line_lit" if kind == "line" else "lit", float(t[1]) - half, float(t[1]) + half, -h * 0.36, h * 0.36, 0.07, 0.076, Color.WHITE if kind == "line" else WARN)
					sign_text(str(t[0]), Vector3(float(t[1]), 0.0, 0.082), px, INK_P if kind == "warn" else Color("#f6f1e6"), 26.0)))


## 灯箱：脸朝 +Z，中心在 (x, y)，第 n 张画（画片总图的 poster，一共六张）。铝框子一圈凸边，四角螺丝
func lightbox(x: float, y: float, z: float, n: int, w := 2.7, h := 1.5) -> void:
	var hw := w * 0.5
	var hh := h * 0.5
	bx("c", x - hw - 0.08, x + hw + 0.08, y - hh - 0.08, y + hh + 0.08, z, z + 0.06, STEEL_D)
	for s: float in [-1.0, 1.0]:
		bx("c", x - hw - 0.08, x + hw + 0.08, y + s * (hh + 0.05) - 0.03, y + s * (hh + 0.05) + 0.03, z + 0.06, z + 0.10, STEEL)
		bx("c", x + s * (hw + 0.05) - 0.03, x + s * (hw + 0.05) + 0.03, y - hh - 0.02, y + hh + 0.02, z + 0.06, z + 0.10, STEEL)
	Print.part(self, "poster", n, 3, 2, Vector3(x, y, z + 0.066), w, h, 0.0, 1.0)


const CEIL_LIT := Color("#efe5d6")
const CEIL_DIM := Color("#a597ab")

## 顶棚挨着灯的地方亮，离远了暗，一档一档的。顶棚朝下，太阳照不着，所以明暗自己写
static func ceil_tone(d: float, k := 1.0) -> Color:
	var u := exp(-maxf(d - 0.25, 0.0) / 0.85)
	u = floorf(u * 5.0 + 0.5) / 5.0
	return CEIL_DIM.lerp(CEIL_LIT, clampf(u * k, 0.0, 1.0))


## 一段弧顶：从 (z0, y) 到 (z1, y)，中间拱起 rise，顺着 X 从 x0 到 x1。从底下看。lights 是灯在哪几条线上（z）
func vault(x0: float, x1: float, z0: float, z1: float, y: float, rise: float, lights: Array, n := 14, tint := 1.0) -> void:
	var st := _tool("ceil")
	var c := (z0 + z1) * 0.5
	var half := (z1 - z0) * 0.5
	var rad := (half * half + rise * rise) / (2.0 * rise)
	var mid := y + rise - rad
	var a1 := asin(clampf(half / rad, -1.0, 1.0))
	for i in n:
		var a := lerpf(-a1, a1, float(i) / n)
		var b2 := lerpf(-a1, a1, float(i + 1) / n)
		var p := [Vector3(x0, mid + cos(a) * rad, c + sin(a) * rad), Vector3(x1, mid + cos(a) * rad, c + sin(a) * rad), Vector3(x1, mid + cos(b2) * rad, c + sin(b2) * rad), Vector3(x0, mid + cos(b2) * rad, c + sin(b2) * rad)]
		var z := c + sin((a + b2) * 0.5) * rad
		var d := 99.0
		for l: float in lights:
			d = minf(d, absf(z - l))
		var col := ceil_tone(d) * tint
		col.a = 1.0
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.set_normal(Vector3.DOWN)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p[k])


## 料名后头加 ~ 就不投影。自己另有着色器的料（tile）不走 set3d 那张表
func ns(key: String) -> String:
	return key + "~" if key in OWN else super.ns(key)


## 一段隧道（+Z 那条道），里头看得见的四面
func tunnel(x0: float, x1: float, z0 := 4.72, z1 := 8.5, y0 := -1.2, y1 := 3.9) -> void:
	quad("tunnel", Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3.BACK)
	quad("tunnel", Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.FORWARD)
	quad("tunnel", Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.DOWN)


## 自己亮的、透的、顶棚都不投影：投了站里就是一整片黑
func _pour(key: String, mesh: Array, shadow: int) -> void:
	super._pour(key, mesh, 0 if key in OWN and key != "line" else shadow)
