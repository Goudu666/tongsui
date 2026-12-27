extends RefCounted
## 天：ink_sky.gdshader 加上那张画好的云（tools/art/build_clouds.py）。游戏里、标题页、投胎推门那一页都从这儿拿，云只挂一处。
## 水面照的是同一片天（river_water.gdshader）：pour() 把天这会儿的颜色、太阳、云从哪儿铺起，一起倒给水。

const SKY := preload("res://shaders/3d/ink_sky.gdshader")
const CLOUDS := preload("res://art3d/sky/clouds.png")

## 天的参数 → 水面上叫什么
const SHARED := {"horizon": "sky_hor", "mid": "sky_mid", "zenith": "sky_top", "sun_dir": "sun_dir", "disc_col": "disc_col",
	"cloud_col": "cloud_col", "cloud_shadow": "cloud_shadow", "cloud_amt": "cloud_amt", "cloud_at": "cloud_at", "cloud_tex": "cloud_tex"}


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SKY
	m.set_shader_parameter("cloud_tex", CLOUDS)
	return m


## 头顶是哪一朵：一个地方一个样，过几天也换一换
static func place(sky: ShaderMaterial, id: String, turn := 0) -> void:
	sky.set_shader_parameter("cloud_at", float(posmod(hash(id) + turn * 37, 100)) * 0.02)


## 天倒进水里。每帧叫也行：天没变就不动
static func pour(water: ShaderMaterial, sky: ShaderMaterial) -> void:
	for k: String in SHARED:
		var v: Variant = sky.get_shader_parameter(k)
		if v != null and water.get_shader_parameter(SHARED[k]) != v:
			water.set_shader_parameter(SHARED[k], v)
