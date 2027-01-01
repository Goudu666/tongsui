extends RefCounted
## 成片的调色（post3d.gdshader）：一天里每个时段一套数，中间线性过渡。游戏里（stage3d）和标题页（title3d）共用。
##
## 写法照电影调色那一套（docs/STAGE3D.md「调色」）：
##   冷暖对着来（split toning）：暗处往影色偏、亮处往光色偏，早晚偏得多，正午偏得少；
##   透光（bloom）：灯、窗、晚霞漫一圈；白天只留一点，傍晚和夜里才放开；
##   一头来的光（light wash）：太阳那一角染上一层。人就在光里头了，不是光照在一张画上。

const Mood := preload("res://scripts/world3d/mood3d.gd")
const GLOW := preload("res://shaders/3d/glow_far.gdshader")

## [几点, 透光, 透光的颜色, 染色, 染多浓, 暗处偏, 亮处偏, 反差, 浓淡, 亮度, 四角]
const DAY := [
	[360.0, 0.55, "#ffd9b0", "#ffb98c", 0.34, "#7a7a9e", "#8c8074", 0.16, 1.06, 1.05, 0.22],
	[470.0, 0.42, "#fff0cf", "#ffe0a6", 0.32, "#787f9a", "#8c8476", 0.26, 1.12, 1.10, 0.18],
	[660.0, 0.30, "#fffaf0", "#fff2d2", 0.22, "#788098", "#8a8478", 0.28, 1.16, 1.14, 0.14],
	[840.0, 0.32, "#fff4da", "#ffecc0", 0.24, "#797e98", "#8b8375", 0.26, 1.13, 1.12, 0.16],
	[990.0, 0.50, "#ffdb9c", "#ffc27a", 0.34, "#7a7898", "#8e826f", 0.18, 1.06, 1.12, 0.20],
	[1090.0, 0.72, "#ffbf80", "#ff9a5c", 0.46, "#78729c", "#92806c", 0.20, 1.04, 1.12, 0.22],
	[1150.0, 0.80, "#ffb48c", "#e8688a", 0.34, "#746f9c", "#8c7c74", 0.20, 1.04, 1.12, 0.24],
]
const NIGHT := [0.0, 0.95, "#ffc98a", "#5a64b8", 0.16, "#747a9e", "#8a7f70", 0.22, 1.10, 1.12, 0.28]
const RAIN := [0.0, 0.70, "#dcf0e4", "#a4c8bc", 0.16, "#6c8292", "#7e8a80", 0.24, 1.12, 1.08, 0.24]
const SNOW := [0.0, 0.60, "#ffe8d8", "#ffd9cc", 0.26, "#747ca4", "#8a827e", 0.24, 1.14, 1.12, 0.18]


## 主次光比（key ratio）：太阳照到的那面比背光那面亮几倍（按线性亮度算）。[白天, 傍晚]
## 屋子大小、窗户多少、日子好坏先在光里分出来：窗大的亮堂，窗小的屋里一道亮、其余沉下去
const RATIO := {
	"newhome": [3.0, 5.0], "villa": [3.0, 5.0], "hotel": [3.2, 5.5], "store": [3.0, 4.5], "library": [3.4, 6.0],
	"building": [3.8, 6.0], "compound": [3.8, 6.0], "rental": [4.2, 6.5],
	"yard": [4.8, 7.0], "tongzi": [4.8, 7.0], "nook": [4.8, 7.0],
	"hospital": [2.7, 5.5], "primary": [3.8, 6.0], "middle": [3.8, 6.0],
}
const RATIO_OUT := [4.2, 6.5]   ## 没写的：外头的街、早市、公园……
## 看得见天的地方：傍晚太阳落到人身后，人是暗的、边上一圈亮（逆光）
const OPEN := ["river", "seaside", "park", "village"]


## 傍晚走到几成：下午三点四十起，六点十分到头
static func dusk(minute: float) -> float:
	return smoothstep(940.0, 1090.0, minute)


## 脸上的亮面、暗面各该照成什么光：影色加上太阳，凑成这一份，肤色才有血色。每张图的影色不一样（公园发青，街上发紫），
## 太阳收几成得跟着算，不能写死一份，不然公园里的脸是一张淡黄的纸。暗面红多绿少，不然亮面粉、暗面黄，像两个人的脸
const FACE_LIT := Vector3(1.0, 0.715, 0.715)
const FACE_LIT_DUSK := Vector3(1.0, 0.58, 0.50)
const FACE_SHADE := Vector3(0.80, 0.53, 0.55)
const FACE_NIGHT := [Vector3(0.92, 0.48, 0.60), Vector3(0.607, 0.331, 0.184)]    # 夜里照的是月光和补的那盏，另有一套

## 太阳那份光照在皮肤上收几成：[亮面, 暗面]
static func sun_skin(sun: Color, shade: Color, key: Color, minute: float, night: float) -> Array:
	var lum := key.get_luminance() / 0.92
	var want := [FACE_LIT.lerp(FACE_LIT_DUSK, dusk(minute + 60.0)) * lum, FACE_SHADE * lum]
	var out := []
	for k in 2:
		var v := Vector3.ZERO
		for i in 3:
			v[i] = clampf((want[k][i] - shade[i]) / maxf(sun[i], 0.04), 0.0, 1.0)
		out.append(v.lerp(FACE_NIGHT[k], night))
	return out


## 四面走的街上：镜头转到哪边都有，脸背着太阳是常事，暗面、补光那一面都得单算。
## 暗面的绿多留一点（影色里的蓝减不掉，绿再一抽就成了桃红）；补光是镜头这边另一盏灯，不能照太阳那份收：
## 太阳那份是红收满、绿收三成、蓝不收，拿它去乘一盏近白的灯，脸就是红的
const TOWN_SHADE := Vector3(0.765, 0.625, 0.68)
const TOWN_SHADE_DUSK := Vector3(0.78, 0.57, 0.60)
const TOWN_FILL := Vector3(0.93, 0.735, 0.76)
const TOWN_FILL_DUSK := Vector3(0.93, 0.67, 0.64)

## [太阳照着, 太阳没照着, 补光照着, 补光没照着]。fill 是补光的颜色乘上开到头的亮度
static func town_skin(sun: Color, shade: Color, key: Color, fill: Color, minute: float, night: float) -> Array:
	var lum := key.get_luminance() / 0.92
	var d := dusk(minute + 60.0)
	var dark := TOWN_SHADE.lerp(TOWN_SHADE_DUSK, d) * lum
	var full := TOWN_FILL.lerp(TOWN_FILL_DUSK, d) * lum
	var off := Vector3.ZERO
	var more := Vector3.ZERO
	for i in 3:
		off[i] = clampf((dark[i] - shade[i]) / maxf(sun[i], 0.04), 0.0, 1.0)
		more[i] = clampf((full[i] - maxf(dark[i], shade[i])) / maxf(fill[i], 0.04), 0.0, 1.0)
	return [sun_skin(sun, shade, key, minute, night)[0], off.lerp(FACE_NIGHT[1], night), more.lerp(FACE_NIGHT[0], night), (more * 0.6).lerp(FACE_NIGHT[1], night)]


## 照光比把影色调亮或压暗：颜色还是那个颜色。阴天没有主次，夜里归夜里的那一套
static func shade_for(id: String, key: Color, shade: Color, minute: float, night: float, wet: float, forced := 0.0, times := 1.0, dull := 1.8) -> Color:
	var r: Array = RATIO.get(id, RATIO_OUT)
	var ratio := lerpf(lerpf(float(r[0]), float(r[1]), dusk(minute)) * times, dull, wet)
	if forced > 0.0:
		ratio = forced
	var want := key.get_luminance() / pow(ratio, 1.0 / 2.2)
	var lum := maxf(shade.get_luminance(), 0.01)
	var out := shade.lightened((want - lum) / (1.0 - lum)) if want > lum else shade.darkened(1.0 - want / lum)
	return out.lerp(shade, night)


## 太阳光往哪儿走。早上从左边来、傍晚从右边来，中午抬高；一头一尾压低，贴着墙扫过去，影子拖成一大块斜的
static func sun_dir(id: String, minute: float, inside: bool, school: bool) -> Vector3:
	var d := dusk(minute)
	var early := 1.0 - smoothstep(400.0, 560.0, minute)
	if inside:   # 光得从（看不见的）前墙窗户进来，落得到后墙：只换左右和高低
		return Vector3(0.56, -0.15, -0.62).slerp(Vector3(-0.60, -0.11, -0.56), _over(minute)).normalized()
	if school:   # 操场上影子拖长一点，教室里照得到课桌和黑板
		return Vector3(0.60, -0.20, -0.62).slerp(Vector3(-0.66, -0.16, -0.54), _over(minute)).normalized()
	var noon := Vector3(0.62, -0.80, -0.62) if id != "market" else Vector3(0.58, -0.25, -0.62)
	var from := noon.lerp(Vector3(0.90, -0.30, -0.34), early)
	if d <= 0.0:
		return from.normalized()
	var to := Vector3(-0.25, -0.30, 0.92) if id in OPEN else Vector3(-0.90, -0.28, -0.36)
	return from.normalized().slerp(to.normalized(), d).normalized()


## 屋里的窗光下午换到另一边：三点到五点之间转过去
static func _over(minute: float) -> float:
	return smoothstep(900.0, 1020.0, minute)


## 轮廓光（rim）：从人身后、太阳那一侧来，只照人。[往哪儿照, 颜色, 多亮]
static func rim(sun: Vector3, key: Color, minute: float, night: float, wet: float, duo := 0.0) -> Array:
	var dir := Vector3(signf(sun.x) * 0.66, -0.42, 0.62).normalized()
	var col := key.lerp(Color("#ffc98a"), 0.35 * dusk(minute)).lerp(Color("#93a8f0"), night).lerp(Color("#ff6fb0"), duo)
	return [dir, col, lerpf(lerpf(lerpf(0.55, 1.05, dusk(minute)) * (1.0 - 0.6 * wet), 1.15, night), 1.5, duo)]


## 夜里从另一边再勾一道。只勾一边，深色的头发、裤子贴着黑墙还是糊的。平常一冷一暖（月光和灯）；
## duo（游戏厅、旱冰场，Mood 的 neon 那一套）一粉一青，白天屋里也是黑的，照样开
static func rim_b(first: Vector3, night: float, duo: float) -> Array:
	return [Vector3(-first.x, first.y, first.z), Color("#ffca94").lerp(Color("#5fe6ff"), duo), maxf(0.95 * night, 1.4 * duo)]


static func at(minute: float, night: float, wet: float, snow := 0.0) -> Array:
	var i := 0
	while i < DAY.size() - 2 and minute > float(DAY[i + 1][0]):
		i += 1
	var u := clampf((minute - float(DAY[i][0])) / (float(DAY[i + 1][0]) - float(DAY[i][0])), 0.0, 1.0)
	return _mix(_mix(_mix(DAY[i], DAY[i + 1], u), SNOW if snow > 0.5 else RAIN, wet * (1.0 - night)), NIGHT, night)


static func _mix(a: Array, b: Array, u: float) -> Array:
	var out: Array = []
	for k in a.size():
		if k in [2, 3, 5, 6]:
			out.append(_col(a[k]).lerp(_col(b[k]), u))
		else:
			out.append(lerpf(float(a[k]), float(b[k]), u))
	return out


static func _col(v: Variant) -> Color:
	return v if v is Color else Color(str(v))


## inside：大半是屋里。光从窗户来，不从屏幕那一角整片染
static func dress(post: ShaderMaterial, minute: float, night: float, wet: float, inside := false, vivid := 1.0, lean := [], lit := 1.0, snow := 0.0) -> void:
	var g := at(minute, night, wet, snow)
	if lean.size() == 2:
		Mood.grade(g, lean[0], lean[1])
	post.set_shader_parameter("glow", float(g[1]) * (0.75 if inside else 1.0) * lit)
	post.set_shader_parameter("glow_col", g[2])
	post.set_shader_parameter("wash_col", g[3])
	post.set_shader_parameter("wash", float(g[4]) * (0.55 if inside else 1.0))
	post.set_shader_parameter("cool", g[5])
	post.set_shader_parameter("warm", g[6])
	post.set_shader_parameter("punch", g[7])
	post.set_shader_parameter("vivid", float(g[8]) * vivid)
	post.set_shader_parameter("gain", g[9])
	post.set_shader_parameter("corner_soft", g[10])
	post.set_shader_parameter("clean", (1.0 - dusk(minute)) * (1.0 - night))   # 傍晚的金、夜里的灯该染就染
	post.set_shader_parameter("ripe", smoothstep(900.0, 980.0, minute) * (1.0 - 0.2 * dusk(minute)) * (1.0 - night))
	post.set_shader_parameter("pool", pool_for(minute, night, inside))


## 光往人身上收几成：白天的屋里收得最多（窗光把一面墙照得一样亮，得有个地方是主角）；
## 傍晚的斜阳、夜里的灯自己就有明暗，少收；屋外有天有远处，只收一点
static func pool_for(minute: float, night: float, inside: bool) -> float:
	if not inside:
		return 0.22 * (1.0 - night)
	return lerpf(lerpf(0.85, 0.42, dusk(minute)), 0.25, night)


## 透光用的小图：挂在 soft（四分之一糊图）外头，子视口先画，这一帧就用得上。返回新的外层视口，调用的人把它加进树里
static func glow_view(soft: SubViewport) -> SubViewport:
	var v := SubViewport.new()
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v.add_child(soft)
	var r := TextureRect.new()
	r.texture = soft.get_texture()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("src", soft.get_texture())
	r.material = m
	v.add_child(r)
	return v


static func size_glow(v: SubViewport, full: Vector2i) -> void:
	v.size = Vector2i(maxi(4, full.x / 16), maxi(4, full.y / 16))
	((v.get_child(1) as TextureRect).material as ShaderMaterial).set_shader_parameter("px", Vector2(1.0 / v.size.x, 1.0 / v.size.y))
