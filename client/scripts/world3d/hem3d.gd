extends RefCounted
## 下摆和裤脚怎么动：骨头只带着布的上半截走，吊着的那一截自己垂、慢半拍跟上（跟随动作）。
## 三处各一组弹簧（和头发同一套，见 hair3d.gd）：大衣下摆吊在胯上，两只裤脚各吊在自己那条小腿上。
## 着色器：shaders/3d/hem.gdshaderinc 的 hem_coat、hem_l、hem_r，单位是「离固定边一米偏多少米」，人的坐标。

const Spring := preload("res://scripts/world3d/hair3d.gd")
const DOWN := Vector3(0.0, -1.0, 0.0)
const COAT := 0.55                    ## 呢子重，胯歪了多少，下摆自己垂回来几成
const CUFF := 0.30                    ## 裤脚贴着腿，只荡一点

var mats: Array = []                  ## 布和它外头那两圈描边
var _at := {"coat": Spring.new(), "l": Spring.new(), "r": Spring.new()}


func _init() -> void:
	for k: String in _at:
		_at[k].reach = COAT if k == "coat" else CUFF


func take(cloth: ShaderMaterial) -> void:
	var m: Material = cloth
	while m != null:
		mats.append(m)
		m = m.next_pass


## bones：{coat, l, r} 三节骨头在人自己坐标里的位置朝向（掰直的）；body：人在世界里；wind：世界坐标的风
func step(delta: float, bones: Dictionary, body: Transform3D, wind: Vector3) -> void:
	for k: String in _at:
		var b: Transform3D = bones[k]
		b.basis = b.basis.orthonormalized()
		var s: RefCounted = _at[k]
		s.step(delta, body.orthonormalized() * b if body.basis.determinant() > 0.0 else b, wind)
		for m: ShaderMaterial in mats:
			m.set_shader_parameter("hem_" + k, b.basis * (s.far - DOWN))
