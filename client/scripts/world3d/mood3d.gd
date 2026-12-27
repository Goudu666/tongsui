extends RefCounted
## 场景跟着歌走：五个年纪、每个有自己的歌的地方，各一套颜色。色号照音画对照表定（docs/STAGE3D.md「跟着歌走」）。
##
## 名字和歌单（ui/song_book.gd）里的歌一个名字。放哪首歌、画面用哪一套是同一个判断：先看地方（PLACES），再看年纪。
## 歌单里写的地方和这里对不上，unit_world3d 会红：不然会歌是中年、画是青年。
##
## 每个时辰自己的样子还在：这里只把 stage3d.palette_at 的颜色往这边偏（BIAS），亮度还是原来那个亮度。
## 河水、湖水、树叶一起偏过去，不然看着就是贴了一张滤镜。
## 霓虹色只给入夜的街（young 的 neon）和游戏厅。

const BIAS := 0.8       ## 白天往歌的颜色偏几成
const BIAS_DUSK := 0.6  ## 傍晚本来就浓，少偏一点
const BIAS_NIGHT := 0.75
const FADE := 5.0        ## 长大那一下，颜色走多久（和配乐收、起的时间差不多）

const AGES := {"childhood": "child", "teen": "teen", "young": "young", "middle": "middle", "old": "old"}
const PLACES := {
	"seaside": "seaside_day", "park": "seaside_day", "greatwall": "seaside_day", "blossom": "seaside_day", "campus": "campus", "arcade": "neon", "store": "lobby", "hotel": "lobby",
	"station": "platform", "villa": "courtyard", "ownshop": "courtyard", "nook": "courtyard", "rental": "tenement", "yard": "tenement",
	"market": "market", "fair": "market", "lantern": "lantern", "snowtown": "lantern", "village": "village", "zoo": "village", "steppe": "steppe", "lijiang": "lijiang", "dunes": "dunes", "beacon": "beacon", "aquarium": "aquarium",
}
## 一张图里只有一段有自己的歌（歌单里写 zones 的）：走到那一段才换
const ZONES := {"rink": "neon", "market": "market"}
const FADE_ZONE := 1.6   ## 走进去那几步，颜色走多久

## day / dusk / night：[主光, 影, 天顶, 半空, 天边, 云亮, 云影]，后五个可以不写（天照旧）；dusk 不写就用 day 的主光和影
## leaf：树叶暗面、亮面；water：水往下看的颜色；vivid：颜色浓淡乘几；ratio：光比乘几；
## lone：夜里离人远的灯剩几成（stage3d._apply_lamps，越小越像只点着一盏）；pool：夜里屋里的灯照得到的那一圈缩到几成；neon：街上的霓虹亮不亮；duo：人身上勾边的光是不是一粉一青
const TONES := {
	# 《小皮球》：蜜糖黄配藕荷，记忆里的颜色
	"child": {
		"day": ["#fff0b0", "#9a5fae", "#4a9cc4", "#b4dcc4", "#ffe6a0", "#fff4d0", "#c8a4cc"],
		"dusk": ["#ffc870", "#8a4f9e", "#6a5aa8", "#e88a8c", "#ffd070", "#ffe4a0", "#a86a9c"],
		"night": ["#6c68ac", "#33265a", "#18184a", "#302a72", "#5c4694", "#4a3c80", "#221c50"],
		"leaf": ["#4f7048", "#c9c456"], "water": "#2f8a84", "vivid": 1.06, "ratio": 0.95},
	# 《车棚后面》：青绿，发凉，发亮
	"teen": {
		"day": ["#f4ffd4", "#1f7f8c", "#1676a8", "#5cc4c8", "#e4f6d0", "#f8fff0", "#7fb8c8"],
		"dusk": ["#ffc08c", "#3d7f98", "#1f6f98", "#78bcb4", "#ffc296", "#ffe2cc", "#5f90a4"],
		"night": ["#4c7ca8", "#152c48"],
		"leaf": ["#1c5a50", "#84b84a"], "water": "#157684", "vivid": 1.04, "ratio": 1.0},
	# 《压马路》：一辈子最浓的时候，橙黄灯、桃红的天、紫的影子
	"young": {
		"day": ["#ffdca4", "#4a3a9a", "#2c58c4", "#7f98e4", "#ffd2b4", "#fff0e0", "#9a86d0"],
		"dusk": ["#ffa860", "#43309a", "#2c2474", "#a04a98", "#ff7e8c", "#ffb48c", "#5a3488"],
		"night": ["#5c58a8", "#2b2262", "#17143e", "#33245e", "#7a3c74", "#5c3a78", "#221a4c"],
		"leaf": ["#23485a", "#8fa04c"], "water": "#2a4594", "vivid": 1.14, "ratio": 1.2, "neon": 1.0, "lone": 0.6},
	# 《阳台灯》：颜色褪下去，只有家里的灯是暖的
	"middle": {
		"day": ["#d4dce0", "#4f6078", "#587c9c", "#9cb2c0", "#d8dcd8", "#e6e8e8", "#8a98a8"],
		"dusk": ["#dca880", "#4c5270", "#3c4866", "#84788c", "#d8a88c", "#d4b4a4", "#5c5a74"],
		"night": ["#48546c", "#1c2236", "#10162a", "#1c2840", "#3c4860", "#36425a", "#161c30"],
		"leaf": ["#3c5250", "#7c8a66"], "water": "#38525e", "vivid": 0.82, "ratio": 1.15, "lone": 0.2, "pool": 0.86},
	# 《慢慢走》：浅，暖，回到童年的那两个颜色，淡一半
	"old": {
		"day": ["#fff3df", "#a58cb4", "#84b0cc", "#c0d6d8", "#fae8d4", "#fffaf2", "#ccbccc"],
		"dusk": ["#ffd8a8", "#9478a4", "#8684b4", "#dcaab0", "#ffdcac", "#ffe8cc", "#ac8cac"],
		"night": ["#8482a4", "#3a3452", "#22264a", "#3c4470", "#7a7298", "#5c5a80", "#2a2a4c"],
		"leaf": ["#5a7466", "#b8bc84"], "water": "#6a9298", "vivid": 0.90, "ratio": 0.72},
	# 《葡萄架》：洋房和小院，树影底下的橄榄绿
	"courtyard": {
		"day": ["#fff0c4", "#5f8578", "#3f94b8", "#94ccc8", "#f4f0cc", "#fffaec", "#9ab8b4"],
		"dusk": ["#ffcf88", "#5a7068"], "night": ["#546c94", "#1c2e38"],
		"leaf": ["#2c5a44", "#96b455"], "water": "#2f7a72", "vivid": 1.05, "ratio": 0.92},
	# 《海边那班车》：晴天，天青
	"seaside_day": {
		"day": ["#fff4d4", "#4f9cc0", "#0f74cc", "#50b8ec", "#e0f6f2", "#ffffff", "#8cc6e8"],
		"dusk": ["#ffc07c", "#4a68a4", "#2c4c98", "#e0789c", "#ffc078", "#ffd8a4", "#7a5c9c"],
		"night": ["#4c74b0", "#182c54"],
		"leaf": ["#1f6048", "#90c050"], "water": "#0c7ea4", "vivid": 1.14, "ratio": 1.0},
	# 《银杏道》：一整条路的金黄，影子是藕紫的，天洗得很干净
	"campus": {
		"day": ["#ffeab0", "#7f6a98", "#3080cc", "#80bce8", "#f6ecc8", "#fffaf0", "#a8a4c8"],
		"dusk": ["#ffbe6c", "#5c4c88", "#3a4494", "#c07894", "#ffb870", "#ffd8a0", "#74588c"],
		"night": ["#5868a4", "#201e48"],
		"leaf": ["#5a5a2c", "#dcb838"], "water": "#2c7894", "vivid": 1.08, "ratio": 1.0},
	# 《灯管》：品红和青对着打，中间黑
	"neon": {
		"day": ["#5a4a94", "#241a4c"], "night": ["#4a3c84", "#1f1546"],
		"vivid": 1.12, "ratio": 1.0, "duo": 1.0},
	# 《旋转门》：吊灯的金、地毯的棕红
	"lobby": {
		"day": ["#ffe0ac", "#6a4444"], "dusk": ["#ffcc88", "#5c3a3a"], "night": ["#7c5c68", "#3a2234"],
		"vivid": 1.05, "ratio": 1.1},
	# 《站台》：冷的，只有远处一盏灯是暖的
	"platform": {
		"day": ["#c4d2ea", "#4a5c94", "#5078b0", "#94b0d4", "#ccd8e4", "#e4ecf4", "#7c90b4"],
		"dusk": ["#c0a4b8", "#33427c", "#22306c", "#5068a8", "#c0a8c8", "#9aa8d0", "#48588c"],
		"night": ["#5c70a8", "#1c2650"],
		"leaf": ["#34505c", "#74886c"], "water": "#304c78", "vivid": 0.92, "ratio": 1.15},
	# 《一间屋》：窗小，一道暖光，影子是烟紫的
	"tenement": {
		"day": ["#ffd89c", "#5a4060", "#5488ac", "#a4c0bc", "#f4dcac", "#f8ecd0", "#a08ca0"],
		"dusk": ["#ffb464", "#52385c"], "night": ["#544c78", "#221a38"],
		"leaf": ["#475c40", "#a4a450"], "water": "#46685c", "vivid": 1.0, "ratio": 1.12, "lone": 0.28, "pool": 0.9},
	# 《赶集》：红棚布底下的光，灯泡黄，影子发绿
	"market": {
		"day": ["#ffe2a8", "#4e6a5c", "#3c8cb4", "#9cc8c4", "#fbe6b8", "#fff4dc", "#b09a90"],
		"dusk": ["#ffab58", "#4a5058", "#34386c", "#96587c", "#ff9458", "#ffc48c", "#6a4668"], "night": ["#8c5c50", "#26263a"],
		"leaf": ["#3a5a34", "#b0b048"], "water": "#3c7468", "vivid": 1.12, "ratio": 1.08, "lone": 0.62},
	# 《放灯》：雪和水都是蓝的，只有灯是橙的
	"lantern": {
		"day": ["#eef2fc", "#5474a8", "#3c78b8", "#94bce0", "#e2ecf4", "#ffffff", "#9cb0d0"],
		"dusk": ["#ffb070", "#364a8c", "#1c2c70", "#4c5cac", "#f0907c", "#dca4a8", "#404c8c"],
		"night": ["#5870b0", "#141e4c", "#080e30", "#14205a", "#34488c", "#384c8c", "#101844"],
		"leaf": ["#2c4c54", "#7c9470"], "water": "#1c3c78", "vivid": 1.06, "ratio": 1.1, "lone": 0.5},
	# 《二八大杠》：麦子黄，土路，天很高
	"village": {
		"day": ["#fff0b8", "#76764c", "#2c84c8", "#84c0e0", "#f8ecc0", "#fffcec", "#b4b8a8"],
		"dusk": ["#ffb850", "#6c5444", "#46589c", "#d08474", "#ffc460", "#ffd890", "#886470"], "night": ["#546898", "#1c2a3c"],
		"leaf": ["#3c6430", "#c8b83c"], "water": "#3c8480", "vivid": 1.08, "ratio": 0.98},
	# 《跑马》：草绿得发亮，天又高又蓝，影子是草底下的青
	"steppe": {
		"day": ["#fff6c4", "#5c7c58", "#1c7cd0", "#7cc4ec", "#f0f2cc", "#ffffff", "#a4bcc4"],
		"dusk": ["#ffb44c", "#6c5048", "#3c549c", "#d08070", "#ffc05c", "#ffd88c", "#846070"], "night": ["#5068a4", "#18283c"],
		"leaf": ["#2c6c34", "#b4cc40"], "water": "#2c88a0", "vivid": 1.10, "ratio": 1.0},
	# 《竹筏》：水墨里化开的青，雾是白的，傍晚一江的铜色
	"lijiang": {
		"day": ["#f2f8ec", "#4c7c80", "#3c84a8", "#98c8cc", "#e4f0e6", "#ffffff", "#9cbcbc"],
		"dusk": ["#ffb06c", "#3c4c80", "#243470", "#6c5c9c", "#f4987c", "#e8b0a0", "#4c5088"],
		"night": ["#5078a8", "#10244c", "#080e30", "#142860", "#305080", "#38548c", "#101c44"],
		"leaf": ["#1c5444", "#84b060"], "water": "#1c5c6c", "vivid": 1.02, "ratio": 1.0, "lone": 0.5},
	# 《沙山》：沙子是金的，背阴那面是紫的，当中一湾青
	"dunes": {
		"day": ["#ffecb4", "#74609c", "#1c6cc0", "#7cb4e4", "#fae8c4", "#fffaf0", "#b8a8c4"],
		"dusk": ["#ffa45c", "#4c4090", "#282c74", "#8c5098", "#ff947c", "#ecac9c", "#5c4488"],
		"night": ["#5c6cb0", "#181c50", "#080c30", "#1c1c60", "#44448c", "#40488c", "#141644"],
		"leaf": ["#4c5c44", "#d0b050"], "water": "#1c7890", "vivid": 1.10, "ratio": 1.1, "lone": 0.5},
	# 《四道光》：石头的灰白、海的钢青，灯是一道暖黄
	"beacon": {
		"day": ["#fbf6e0", "#456c84", "#1c6cac", "#80b8d4", "#e8eee4", "#ffffff", "#98b0bc"],
		"dusk": ["#ffb468", "#34507c", "#1c3870", "#5c6ca0", "#f8a078", "#f0c0a0", "#4c5c88"],
		"night": ["#5080ac", "#0c2440", "#06122c", "#0e2850", "#285078", "#345880", "#0e2038"],
		"leaf": ["#3c6444", "#a8b458"], "water": "#14587c", "vivid": 1.06, "ratio": 1.12, "lone": 0.45},
	# 《水底下》：满屋子水的青蓝，人脸上晃着一层波光，亮的地方带一点水母的粉
	"aquarium": {
		"day": ["#d0f4f4", "#1c508c", "#0c4c8c", "#2c94b8", "#90d8d8", "#e0fcfc", "#5c98b8"],
		"dusk": ["#b8dcf4", "#2c3c88", "#142c74", "#3c60a8", "#c890c0", "#d8c8e8", "#44589c"],
		"night": ["#5c94d0", "#0c2050", "#040e34", "#0c2c68", "#1c5c90", "#3068a0", "#0c1c48"],
		"leaf": ["#1c6460", "#70c0a0"], "water": "#0c6c94", "vivid": 1.08, "ratio": 1.05, "lone": 0.6},
}


## 这张图、这个年纪，该用哪一套（也是该放哪首歌）
static func pick(scene_id: String, age: String, zone := "") -> String:
	if ZONES.has(zone):
		return ZONES[zone]
	return PLACES.get(scene_id, AGES.get(age, "child"))


## 变成好混的样子：[day, dusk, night 七个颜色（没写的是 null）, leaf, water, vivid, ratio]
static func tone(id: String) -> Dictionary:
	var t: Dictionary = TONES.get(id, TONES.child)
	var out := {"vivid": float(t.vivid), "ratio": float(t.ratio), "neon": float(t.get("neon", 0.0)), "lone": float(t.get("lone", 0.45)), "pool": float(t.get("pool", 1.0)), "duo": float(t.get("duo", 0.0))}
	var day: Array = t.day
	for part: String in ["day", "dusk", "night"]:
		var from: Array = t.get(part, day)
		var row: Array = []
		for k in 7:
			row.append(Color(str(from[k])) if k < from.size() else null)
		out[part] = row
	out["leaf"] = [Color(str(t.leaf[0])), Color(str(t.leaf[1]))] if t.has("leaf") else []
	out["water"] = Color(str(t.water)) if t.has("water") else null
	return out


## 两套之间走到 u。一头没写的颜色跟另一头
static func mix(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	if a.is_empty() or u >= 1.0:
		return b
	var out := {"vivid": lerpf(a.vivid, b.vivid, u), "ratio": lerpf(a.ratio, b.ratio, u), "neon": lerpf(a.neon, b.neon, u), "lone": lerpf(a.lone, b.lone, u), "pool": lerpf(a.pool, b.pool, u), "duo": lerpf(a.duo, b.duo, u)}
	for part: String in ["day", "dusk", "night"]:
		var row: Array = []
		for k in 7:
			row.append(_between(a[part][k], b[part][k], u))
		out[part] = row
	out["leaf"] = b.leaf if a.leaf.is_empty() or b.leaf.is_empty() else [a.leaf[0].lerp(b.leaf[0], u), a.leaf[1].lerp(b.leaf[1], u)]
	out["water"] = _between(a.water, b.water, u)
	return out


static func _between(a: Variant, b: Variant, u: float) -> Variant:
	if a == null or b == null:
		return b
	return (a as Color).lerp(b, u)


## palette_at 的七个颜色往这一套偏。主光和影只换颜色不换亮度（亮度归时辰和光比管），天连亮度一起偏一点
static func tint(pal: Array, t: Dictionary, dusk: float, night: float, wet: float) -> Array:
	var out: Array = []
	for k in 7:
		var c: Color = pal[k]
		var day: Color = _goal(t.day[k], c, k)
		var low: Color = _goal(t.dusk[k], c, k)
		var dark: Color = _goal(t.night[k], c, k)
		var goal := day.lerp(low, dusk).lerp(dark, night)
		var amt := lerpf(lerpf(BIAS, BIAS_DUSK, dusk) * (1.0 - 0.55 * wet), BIAS_NIGHT, night)
		out.append(c.lerp(goal, amt))
	return out


static func _goal(g: Variant, c: Color, k: int) -> Color:
	if g == null:
		return c
	return at_lum(g, c.get_luminance()) if k < 2 else g


## 成片那一层也跟着：太阳那一角染的颜色往主光偏，暗处往影色偏、亮处往主光偏（look3d.dress）
static func grade(g: Array, key: Color, shade: Color) -> void:
	g[3] = (g[3] as Color).lerp(at_lum(key, (g[3] as Color).get_luminance()), 0.6)
	g[5] = (g[5] as Color).lerp(_lean(shade, 0.30), 0.6)
	g[6] = (g[6] as Color).lerp(_lean(key, 0.16), 0.6)


## 灰底子上往这个颜色偏一点
static func _lean(c: Color, k: float) -> Color:
	var l := c.get_luminance()
	return Color(0.5 + (c.r - l) * k, 0.5 + (c.g - l) * k, 0.5 + (c.b - l) * k)


## 颜色不变，亮度调到 lum
static func at_lum(c: Color, lum: float) -> Color:
	var l := maxf(c.get_luminance(), 0.01)
	return c.lightened((lum - l) / maxf(1.0 - l, 0.01)) if lum > l else c.darkened(1.0 - lum / l)
