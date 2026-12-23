extends RefCounted
## 胶卷：拍照时挑一味。一味就是几个数，全在冲印那一步（shaders/3d/photo_look.gdshaderinc）里算，取景时看见什么样、洗出来就什么样。
## 只在存下来的底片里记序号，往后只能往末尾加，不能挪。

const LOOKS := [
	{"name": "原样"},
	{"name": "暖阳", "warm": 0.42, "contrast": 0.10, "sat": 1.06, "light": Color("#ffd79a", 0.22), "dark": Color("#6b4a72", 0.12), "vig": 0.16, "halo": 0.25},
	{"name": "夏天", "expo": 0.22, "contrast": -0.08, "sat": 0.96, "lift": 0.05, "dark": Color("#5fb3c6", 0.26), "light": Color("#fff6e0", 0.18), "halo": 0.40},
	{"name": "青橙", "contrast": 0.16, "sat": 1.02, "dark": Color("#17616e", 0.42), "light": Color("#ffb57c", 0.26), "vig": 0.22},
	{"name": "桃花", "expo": 0.12, "contrast": -0.06, "lift": 0.05, "light": Color("#ffc6d2", 0.32), "dark": Color("#7a5a8c", 0.24), "halo": 0.45},
	{"name": "旧相纸", "warm": 0.22, "contrast": -0.10, "sat": 0.70, "lift": 0.10, "light": Color("#f3dfb0", 0.38), "dark": Color("#4a5a58", 0.26), "vig": 0.26, "grain": 0.07},
	{"name": "雨后", "warm": -0.32, "contrast": 0.12, "sat": 0.82, "dark": Color("#24505e", 0.34), "light": Color("#dbeef2", 0.20), "vig": 0.16},
	{"name": "夜航", "warm": -0.12, "contrast": 0.16, "sat": 1.05, "dark": Color("#1f2f78", 0.40), "light": Color("#ffe0aa", 0.20), "vig": 0.24, "halo": 0.60},
	{"name": "黑白", "contrast": 0.24, "mono": 1.0, "vig": 0.26, "grain": 0.07},
]


## 照这一味配好药水。k 用几成
static func pour(m: ShaderMaterial, i: int, k: float) -> void:
	var l: Dictionary = LOOKS[clampi(i, 0, LOOKS.size() - 1)]
	m.set_shader_parameter("look_k", 0.0 if i <= 0 else k)
	for key in ["expo", "contrast", "warm", "mono", "lift", "vig", "grain"]:
		m.set_shader_parameter("look_" + key, float(l.get(key, 0.0)))
	m.set_shader_parameter("look_sat", float(l.get("sat", 1.0)))
	m.set_shader_parameter("look_dark", _dye(l.get("dark", Color(0, 0, 0, 0))))
	m.set_shader_parameter("look_light", _dye(l.get("light", Color(1, 1, 1, 0))))


## 亮的地方晕开多少（post3d 的 halo）
static func halo(i: int, k: float) -> float:
	return float(LOOKS[clampi(i, 0, LOOKS.size() - 1)].get("halo", 0.0)) * k


static func _dye(c: Color) -> Vector4:
	return Vector4(c.r, c.g, c.b, c.a)
