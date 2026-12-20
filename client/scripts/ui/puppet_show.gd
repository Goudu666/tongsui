extends RefCounted
## 楼顶的驴皮影。连旧床单在内，整出戏是一张网格。每件影人纸片的关节和轴心
## 一起记在 UV 里，转轴交给顶点着色器，不用再开一个视口拍一遍。
## 图纸从左下角往右上量，单位厘米。幕宽三米、高一米六。

const AT := Vector2(2040, 260)  ## content/maps/building.yaml 的 roof_stage
const RADIUS := 250.0
enum { SHEET, PRINT, MAN, STEP, DRUM, DONKEY, HOOF, TAIL, HEAD, STRIP }
const INK := Color("#2e1923")
const FAR := Color("#643132")
const CRIMSON := Color("#b5311e")
const JADE := Color("#18534e")
const GOLD := Color("#ffc965")

var _st := SurfaceTool.new()
var _paper := ShaderMaterial.new()
var _depth := 0.0
var _phase := 0.0
var _speed := 0.0


static func near(scene: Dictionary, pos: Vector2) -> bool:
	return scene.get("id") is String and scene.id == "building" and pos.distance_to(AT) < RADIUS


func spatial() -> MeshInstance3D:
	var screen := MeshInstance3D.new()
	screen.name = "PuppetStage"
	screen.mesh = _make_paper()
	_paper.shader = preload("res://shaders/3d/puppet_stage.gdshader")
	screen.material_override = _paper
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.extra_cull_margin = 0.4
	return screen


func flat() -> MeshInstance2D:
	var screen := MeshInstance2D.new()
	screen.mesh = _make_paper()
	screen.scale = Vector2(100, -100)
	_paper.shader = preload("res://shaders/puppet_stage.gdshader")
	screen.material = _paper
	return screen


func _make_paper() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cut([0,0, 300,0, 300,160, 0,160], Color.WHITE, SHEET)
	# 山影、落日、飞雁。布边还留着被单上的两细道蓝线。
	_disc(248, 117, 23, 23, Color("#ef9660"))
	_cut([0,51, 42,71, 72,48, 127,62, 200,30, 288,71, 300,63, 300,7, 0,7], Color("#e8ad74"))
	_cut([0,34, 68,50, 140,26, 211,34, 237,21, 300,50, 300,0, 0,0], Color("#c8825a"))
	for p in [Vector2(115, 134), Vector2(140, 121), Vector2(149, 140)]:
		_cut([-12,4, -4,3, 0,0, 4,3, 12,4, 4,0, 0,-4, -4,0], FAR, PRINT, p)
	for y in [5, 10, 151, 156]:
		_cut([0,y, 300,y, 300,y+2, 0,y+2], JADE)
	_driver()
	_donkey()
	# 旧红绸剪成飘带，绑在两头灯笼下面。
	for side in [-1, 1]:
		var base := Vector2(150 + side * 173, 98)
		_cut([-6,0, 5,0, 8,-31, 2,-57, -2,-49, -10,-54, -3,-30], CRIMSON, STRIP, base, side)
		_cut([2,0, 6,0, 7,-30, 4,-36, 4,-30], GOLD, STRIP, base, side)
	var paper := _st.commit()
	_st = null
	return paper


## 同一个铆钉上的几张纸片用同一个 pivot。每贴一片，向着镜头垫一毫米。
func _cut(xy: Array, dye: Color, joint := PRINT, pivot := Vector2.ZERO, side := 1) -> void:
	var edge := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		edge.append(pivot + Vector2(xy[i], xy[i + 1]))
	var indices := Geometry2D.triangulate_polygon(edge)
	assert(not indices.is_empty())
	_depth += 0.001
	for i in indices:
		var v := edge[i] * 0.01
		_st.set_color(dye)
		# CanvasItem 没有 UV2。横轴每个关节留 4 米容纳轴心，纵轴用正负记左右。
		_st.set_uv(Vector2(4.0 * joint + 0.5 + pivot.x * 0.01, side * (1.0 + pivot.y * 0.01)))
		_st.add_vertex(Vector3(v.x, v.y, _depth))


func _disc(x: float, y: float, rx: float, ry: float, dye: Color,
		joint := PRINT, pivot := Vector2.ZERO) -> void:
	var xy := []
	for i in 16:
		xy.append(x + rx * cos(i * TAU / 16.0))
		xy.append(y + ry * sin(i * TAU / 16.0))
	_cut(xy, dye, joint, pivot)


func _driver() -> void:
	# 两条裤腿、圆口鞋，长衫一前一后压住腿根
	for side in [-1, 1]:
		var hip := Vector2(62 + side * 9, 52)
		_cut([-8,4, 8,3, 5,-25, 13,-29, 13,-34, -5,-34], INK, STEP, hip, side)
	_cut([36,43, 46,83, 30,63, 22,68, 33,89, 48,102, 72,98, 78,64, 90,41, 55,36], INK, MAN)
	_cut([42,48, 51,93, 66,84, 73,61, 80,47, 55,43], JADE, MAN)
	_cut([44,68, 77,71, 78,63, 44,60, 38,46, 30,50], CRIMSON, MAN)
	_disc(62, 68, 4, 4, GOLD, MAN)
	# 侧脸、下巴、翘起的帽檐、帽缨
	_cut([47,100, 42,118, 73,125, 76,115, 84,108, 78,107, 77,99, 71,99, 67,88], INK, MAN)
	_disc(70, 112, 3, 2, GOLD, MAN)
	_cut([21,121, 44,130, 55,143, 62,143, 87,127, 99,127, 81,119, 39,115], INK, MAN)
	_cut([38,123, 58,137, 79,126, 60,123], CRIMSON, MAN)
	_cut([43,121, 33,106, 17,104, 30,112, 36,124], CRIMSON, MAN)
	# 手一抬，拨浪鼓跟着转
	var shoulder := Vector2(65, 85)
	_cut([-3,8, 26,-5, 42,4, 46,-3, 26,-19, -7,-6], INK, DRUM, shoulder)
	_cut([40,-7, 43,25, 47,25, 45,-7], INK, DRUM, shoulder)
	_disc(45, 20, 13, 13, INK, DRUM, shoulder)
	_disc(45, 20, 9, 9, CRIMSON, DRUM, shoulder)
	_disc(45, 20, 4, 4, GOLD, DRUM, shoulder)


func _donkey() -> void:
	var rump := Vector2(151, 79)
	_cut([4,2, -10,8, -21,-2, -23,-23, -31,-33, -23,-34, -15,-27, -15,-6, 1,-5], INK, TAIL, rump)
	# 四条腿各钉在自己的轴上；远处的两条透一点棕色
	for side in [-1, 1]:
		for front in [-1, 1]:
			var hip := Vector2(183 + front * 28 + side * 6, 58)
			_cut([-8,5, 7,4, 4,-18, 5,-30, 12,-36, 12,-40, -4,-40, -6,-20],
				FAR if side < 0 else INK, HOOF, hip, side * front)
	_cut([139,75, 151,87, 199,84, 213,92, 221,106, 240,99, 225,68, 213,50, 169,45, 146,52], INK, DONKEY)
	# 鞍毯上的铜钱纹和坠子
	_cut([159,91, 200,91, 204,62, 184,51, 158,62], CRIMSON, DONKEY)
	_cut([159,79, 201,79, 201,74, 159,74], GOLD, DONKEY)
	_cut([169,70, 192,70, 182,58], JADE, DONKEY)
	_disc(182, 66, 4, 4, GOLD, DONKEY)
	_cut([210,88, 226,74, 222,67, 205,81], CRIMSON, DONKEY)
	_disc(222, 63, 5, 5, GOLD, DONKEY)
	# 一只耳朵剪短了，另一只高出一截。鬃毛和笼头跟着脑袋一点一点。
	var neck := Vector2(222, 88)
	_cut([-20,1, -12,25, 3,30, -6,16, -7,5], INK, HEAD, neck)
	_cut([0,18, -12,31, -14,45, -3,41, 6,24], FAR, HEAD, neck)
	_cut([4,20, 2,46, 9,58, 15,48, 13,33, 9,17], INK, HEAD, neck)
	_cut([-8,11, -4,27, 14,27, 25,15, 45,6, 43,-6, 35,-11, 12,-5, 1,-9, -9,-5], INK, HEAD, neck)
	_disc(12, 14, 4, 4, GOLD, HEAD, neck)
	_disc(38, 1, 2, 2, GOLD, HEAD, neck)
	_cut([29,14, 34,10, 29,-10, 23,-8], CRIMSON, HEAD, neck)


## 走到幕前，驴就开始走。人走了，影人停在原处；灯焰和绸带还随风动。
func tick(delta: float, actors: Dictionary) -> void:
	var speed := 0.0
	for a in actors.values():
		if a.visible and a.position.distance_to(AT) < RADIUS:
			speed = maxf(speed, 1.4 if a.doing.begins_with("puppet_") else 1.0)
	_speed = move_toward(_speed, speed, delta * 4.0)
	if _speed > 0.0:
		_phase = fmod(_phase + delta * _speed, 4.0)
		_paper.set_shader_parameter("phase", _phase)
