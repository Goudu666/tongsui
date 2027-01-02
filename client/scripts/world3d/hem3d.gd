extends RefCounted
## 下摆和裤脚怎么动：骨头只带着布的上半截走，吊着的那一截自己垂、慢半拍跟上（跟随动作）。
## 三处各一组弹簧（和头发同一套，见 hair3d.gd）：大衣下摆吊在胯上，两只裤脚各吊在自己那条小腿上。
## 着色器：shaders/3d/cloth.gdshader 的 hem_coat、hem_l、hem_r，单位是「离固定边一米偏多少米」，人的坐标。

const Spring := preload("res://scripts/world3d/hair3d.gd")
const DOWN := Vector3(0.0, -1.0, 0.0)
const COAT := 0.55                    ## 呢子重，胯歪了多少，下摆自己垂回来几成
const CUFF := 0.30                    ## 裤脚贴着腿，只荡一点
const PAST_KNEE := 1.40               ## 裙子有大腿的几倍长才算过膝。短的腿本来就露在外头；大衣底下的短裙不能往外让，会从大衣里顶出来
const SKIRT := 3                      ## 裙子、裤子的颜色格

var mat: ShaderMaterial
var long := 0.0                       ## 裙子从腰头到下摆多长
var thick := 0.0                      ## 裙子底下的大腿多粗；零是没穿裙子
var _at := {"coat": Spring.new(), "l": Spring.new(), "r": Spring.new()}


func _init() -> void:
	for k: String in _at:
		_at[k].reach = COAT if k == "coat" else CUFF


## bones：{coat, l, r} 三节骨头在人自己坐标里的位置朝向（掰直的）；body：人在世界里；wind：世界坐标的风
func step(delta: float, bones: Dictionary, body: Transform3D, wind: Vector3) -> void:
	for k: String in _at:
		var b: Transform3D = bones[k]
		b.basis = b.basis.orthonormalized()
		var s: RefCounted = _at[k]
		s.step(delta, body.orthonormalized() * b if body.basis.determinant() > 0.0 else b, wind)
		_feed("hem_" + k, b.basis * (s.far - DOWN))


## 穿的是不是裙子：裤子两条腿中间是空的（最窄处离正中 11 毫米，见 wardrobe.py 的 part_legs），裙子正中间也有布
static func is_skirt(mesh: Mesh) -> bool:
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var tone: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for n in tone.size():
			if int(tone[n].r * 16.0) == SKIRT and tone[n].b > 0.15 and absf(at[n].x) < 0.008:
				return true
	return false


## 裙子从腰头到下摆多长（b 通道存的是离腰头多远，单位米）
static func skirt_length(mesh: Mesh) -> float:
	var long := 0.0
	for i in mesh.get_surface_count():
		for c: Color in mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]:
			if int(c.r * 16.0) == SKIRT:
				long = maxf(long, c.b)
	return long


## 坐下、蹲下，裙子搭在大腿上；走着、跑着，腿把裙子往外顶：hip、knee、foot 是左右两条腿的胯、膝盖、脚脖子，人自己的坐标；squat 是蹲着（底下没有凳子）的分量
func drape(hip: PackedVector3Array, knee: PackedVector3Array, foot: PackedVector3Array, squat := 0.0) -> void:
	if thick <= 0.0:
		return
	var flat := Vector2.ZERO
	for i in 2:
		var side := "l" if i == 0 else "r"
		_feed("lap_hip_" + side, Vector4(hip[i].x, hip[i].y, hip[i].z, thick * 1.35))
		var past: bool = long > hip[i].distance_to(knee[i]) * PAST_KNEE
		_feed("lap_knee_" + side, Vector4(knee[i].x, knee[i].y, knee[i].z, thick * (1.18 if past else 1.0)))     # 长裙格子大，绷过膝盖要多留一点
		if past:
			_feed("leg_foot_" + side, Vector4(foot[i].x, foot[i].y, foot[i].z, thick * 0.95))
		flat[i] = smoothstep(0.45, 0.85, 1.0 - (hip[i] - knee[i]).normalized().y)
	_feed("lap", flat)
	_feed("lap_len", long)
	_feed("lap_floor", 0.0)
	_feed("lap_squat", squat)
	_feed("lap_seat", minf(hip[0].y, hip[1].y) - thick * 1.2)


## 布，和套在外头的描边
func _feed(key: String, value: Variant) -> void:
	var m := mat
	while m != null:
		m.set_shader_parameter(key, value)
		m = m.next_pass as ShaderMaterial
