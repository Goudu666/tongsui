extends RefCounted
## 夜里的光斑、光晕、光束：一堆朝着镜头的板并成一个网格，加在画面上，一批只画一次（shaders/3d/glow_card.gdshader）。
##   var g := Glow.new()
##   g.soft(灯在哪, 多大, 颜色)          灯边上散开的一团
##   g.wash(墙上哪儿, 多大, 颜色)       灯照在墙上洇开的一大片，没有边
##   g.disc(在哪, 多大, 颜色)            远处的灯虚成一个圆
##   g.beam(顶上正中, 半宽, 底有多低, 底下半宽, 颜色)   一束往下的光、水里拖长的倒影
##   g.panel(左, 右, 底, 顶, 哪个面, 颜色)          自己亮的一块：灯箱、橱窗。底下那块板白天是什么颜色照旧
##   g.pool(正中, 半宽, 从多靠后, 到多靠前, 颜色)    躺在地上的一道：湿地里拖过来的倒影
##   add_child(g.mesh())

const SHADER := preload("res://shaders/3d/glow_card.gdshader")

var _st := SurfaceTool.new()
var _n := 0


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func soft(at: Vector3, r: float, col: Color, k := 1.0) -> void:
	_quad(at + Vector3(-r, r, 0), at + Vector3(r, r, 0), at + Vector3(r, -r, 0), at + Vector3(-r, -r, 0), col, k, 0.0)


func wash(at: Vector3, r: float, col: Color, k := 0.4) -> void:
	_quad(at + Vector3(-r, r, 0), at + Vector3(r, r, 0), at + Vector3(r, -r, 0), at + Vector3(-r, -r, 0), col, k, 5.0)


func disc(at: Vector3, r: float, col: Color, k := 0.6) -> void:
	_quad(at + Vector3(-r, r, 0), at + Vector3(r, r, 0), at + Vector3(r, -r, 0), at + Vector3(-r, -r, 0), col, k, 1.0)


func beam(top: Vector3, w0: float, drop: float, w1: float, col: Color, k := 0.5) -> void:
	var low := top + Vector3(0, -drop, 0)
	_quad(top + Vector3(-w0, 0, 0), top + Vector3(w0, 0, 0), low + Vector3(w1, 0, 0), low + Vector3(-w1, 0, 0), col, k, 2.0)


func panel(x0: float, x1: float, y0: float, y1: float, z: float, col: Color, k := 1.0) -> void:
	_quad(Vector3(x0, y1, z), Vector3(x1, y1, z), Vector3(x1, y0, z), Vector3(x0, y0, z), col, k, 3.0)


func pool(at: Vector3, w: float, z0: float, z1: float, col: Color, k := 0.5) -> void:
	_quad(Vector3(at.x - w, at.y, z0), Vector3(at.x + w, at.y, z0), Vector3(at.x + w * 1.15, at.y, z1), Vector3(at.x - w * 1.15, at.y, z1), col, k, 4.0)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, k: float, kind: float) -> void:
	_n += 1
	for v: Array in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [c, Vector2(1, 1)], [a, Vector2(0, 0)], [c, Vector2(1, 1)], [d, Vector2(0, 1)]]:
		_st.set_color(Color(col.r, col.g, col.b, k))
		_st.set_uv(v[1])
		_st.set_uv2(Vector2(kind, 0.0))
		_st.set_normal(Vector3.BACK)
		_st.add_vertex(v[0])


## day：白天留几成（0 是天黑了才有）
func mesh(day := 0.0, gain := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "glow"
	if _n > 0:
		mi.mesh = _st.commit()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("day", day)
	m.set_shader_parameter("gain", gain)
	mi.set_meta("gain", gain)   # 停电的时候跟着灯一起暗（set3d.dim_bulbs）
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
