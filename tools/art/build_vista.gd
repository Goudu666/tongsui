extends SceneTree
## 远山：算好一整片山、山上的树、盘在山脊上的城墙，竖着切成一条条存起来（client/art3d/vista/<名字>.res，一个 MeshLibrary），游戏里直接读，手机上不用现算。
##   godot --headless --path client -s ../tools/art/build_vista.gd [-- --only=greatwall]
## 每片山写成几道山脊（一串 [x, z, 高]，米；镜头在 z = 10 朝 -z 看），中间是谷，谷底交给云海。
## 顶点颜色是给着色器的数（vista_land.gdshader）：r 树有多密，g 岩石几成，b 沟里暗几成，a 是山 1 / 城墙 0.5 / 树 0。

const PLACES := {
	"greatwall": {
		"x": [-150.0, 190.0], "z": [-3.2, -225.0], "cols": 150, "rows": 84, "floor": -17.0, "slope": 0.62, "rough": 1.0,
		"ridges": [
			# 左边那道带着城墙，从墙根下头钻出来，绕一个大弯往天边走；右边一道隔着云对着它
			[[-46, -20, -1.5], [-34, -34, 1.6], [-14, -44, 0.2], [-2, -58, 2.6], [-12, -76, 4.4], [-30, -90, 7.6], [-22, -110, 8.6], [2, -126, 9.4], [10, -146, 13.6], [-8, -166, 17.5]],
			[[92, -24, 2.0], [74, -40, 4.6], [56, -52, 3.0], [47, -68, 5.6], [55, -86, 8.8], [72, -102, 10.0], [66, -124, 13.4], [46, -142, 15.0], [54, -166, 19.5]],
			[[-90, -44, 6.0], [-108, -78, 11.0], [-96, -120, 13.0], [-126, -160, 19.0]],
			[[116, -60, 9.0], [136, -100, 14.0], [120, -150, 18.0]],
			[[26, -186, 17.0], [58, -204, 24.0], [96, -212, 20.0], [150, -216, 25.0]],
			[[-140, -196, 22.0], [-84, -206, 25.0], [-36, -210, 21.0], [12, -218, 24.0]],
			# 云里露个尖的小山头
			[[17, -72, -2.4], [23, -84, -1.0], [20, -98, -0.6]],
			[[29, -112, 1.2], [34, -130, 3.4]],
			[[12, -40, -6.6], [22, -52, -5.6]],
		],
		"walls": [0, 1], "wall_k": 0.62, "trees": 1100,
	},
	# 雪乡：村子躺在谷底，谷底往里慢慢抬（valley：从 z 多远开始抬、一米抬多少），两边的山往后收成一个口子
	"snowtown": {
		"x": [-130.0, 165.0], "z": [-11.0, -215.0], "cols": 140, "rows": 80, "floor": -3.0, "slope": 0.46, "rough": 0.62,
		"valley": [-11.0, 0.12],
		"ridges": [
			[[-34, -26, 5.5], [-26, -44, 9.0], [-14, -66, 11.5], [-20, -92, 15.0], [-4, -120, 16.0], [-14, -160, 23.0]],
			[[62, -24, 6.0], [52, -46, 9.5], [44, -68, 11.0], [54, -96, 16.0], [40, -126, 17.0], [56, -166, 25.0]],
			[[-80, -50, 13.0], [-92, -90, 20.0], [-80, -150, 26.0]], [[104, -56, 14.0], [112, -100, 21.0], [96, -156, 27.0]],
			[[-60, -200, 30.0], [-10, -206, 26.0], [22, -210, 32.0], [60, -206, 27.0], [110, -206, 33.0]],
		],
		"walls": [], "trees": 1500, "tree": "pine", "bare": [[-2.0, -46.0, 36.0]],
	},
	# 花堤：平平的一片，远处几道矮坡，坡上一团团的树跟着季节开花、变黄
	"blossom": {
		"x": [-150.0, 180.0], "z": [-13.0, -190.0], "cols": 110, "rows": 60, "floor": -3.0, "slope": 0.17, "round": 0.12, "rough": 0.22,
		"valley": [-26.0, 0.035],
		"ridges": [
			[[-120, -80, 7.0], [-60, -92, 9.5], [-14, -86, 5.0]], [[20, -92, 5.6], [70, -84, 9.0], [140, -96, 11.0]],
			[[-140, -140, 15.0], [-50, -150, 13.0], [10, -146, 17.0], [80, -152, 13.5], [170, -140, 18.0]],
		],
		"walls": [], "trees": 620, "bare": [[-10.0, -58.0, 60.0]],
	},
	# 草原：一面缓坡往天边抬上去，一条河拐着弯从坡上下来（river：河心一串 [x, z] 和半边多宽，那一溜压平、略低，水面由 steppe3d.gd 铺）
	"steppe": {
		"x": [-150.0, 190.0], "z": [-13.6, -205.0], "cols": 170, "rows": 96, "floor": -3.0, "slope": 0.15, "round": 0.11, "rough": 0.10,
		"valley": [-14.0, 0.085], "ease": [52.0, 150.0],
		"river": [[70, -15.5], [48, -17.0], [32, -17.5], [20, -20.0], [12, -24.5], [12, -30.0], [21, -34.5], [32, -39.0], [34, -45.0], [25, -51.0], [12, -56.5], [5, -64.0], [10, -73.0], [24, -80.0], [32, -90.0], [26, -102.0], [12, -112.0], [8, -124.0]], "half": 1.9,
		"ridges": [
			[[-96, -36, 9.0], [-62, -58, 12.0], [-46, -92, 16.0], [-20, -122, 17.0]], [[118, -40, 11.0], [84, -66, 14.0], [70, -100, 17.0], [44, -126, 17.5]],
			[[-140, -150, 27.0], [-60, -158, 23.0], [0, -168, 28.0], [60, -160, 24.0], [176, -156, 30.0]],
		],
		"walls": [], "trees": 15, "bare": [[-90.0, -62.0, 130.0]],
	},
	# 漓江：两岸是低平的滩和竹林，山一座一座从平地上拔起来（towers：[x, z, 底半径, 高]），江从当中拐到山后头去。
	# 江面由 lijiang3d.gd 铺在 -0.62；floor 比它低，没有岸的地方就是水
	"lijiang": {
		"x": [-150.0, 190.0], "z": [-20.0, -205.0], "cols": 90, "rows": 44, "floor": -1.6, "slope": 0.14, "round": 0.0, "rough": 0.05,
		"ridges": [
			[[-150, -44, 0.5], [-40, -42, 0.3], [-14, -46, 0.2], [-4, -58, 0.4], [-2, -80, 0.8]], [[-60, -62, 1.2], [-20, -70, 1.0]],
			[[190, -40, 0.6], [60, -38, 0.4], [38, -42, 0.2], [30, -54, 0.4], [34, -74, 0.7], [52, -90, 1.0]], [[90, -60, 1.2], [50, -66, 1.0]],
			[[-150, -112, 2.0], [0, -114, 1.6], [60, -116, 1.6], [190, -112, 2.0]], [[-150, -160, 3.0], [190, -160, 3.0]],
		],
		"towers": [
			[-12, -56, 6.6, 17.0], [-22, -54, 6.0, 12.5], [-31, -62, 9.0, 22.0], [-46, -58, 8.0, 16.0], [-60, -66, 11.0, 24.0], [-76, -60, 9.0, 17.0], [-3, -72, 6.4, 20.5],
			[37, -53, 5.6, 13.5], [45, -58, 7.4, 21.0], [55, -54, 6.0, 14.0], [64, -64, 10.0, 25.0], [80, -60, 9.0, 18.0], [96, -66, 10.0, 23.0],
			[2, -112, 9.0, 23.0], [10, -122, 8.5, 34.0], [31, -118, 8.0, 27.0], [40, -124, 9.5, 39.0], [50, -114, 7.0, 21.0], [62, -124, 12.0, 34.0], [82, -118, 10.0, 24.0], [96, -126, 13.0, 41.0], [118, -120, 12.0, 28.0],
			[-14, -124, 10.5, 29.0], [-27, -116, 8.0, 40.0], [-38, -124, 12.0, 25.0], [-58, -120, 11.0, 36.0], [-78, -126, 14.0, 27.0], [-100, -118, 12.0, 38.0],
			[-4, -170, 16.0, 40.0], [17, -186, 13.0, 30.0], [27, -176, 12.0, 47.0], [52, -170, 17.0, 34.0], [74, -180, 15.0, 56.0], [104, -174, 20.0, 38.0], [-30, -180, 15.0, 54.0], [-56, -172, 19.0, 36.0], [-88, -180, 18.0, 52.0], [-116, -172, 18.0, 38.0], [134, -178, 18.0, 52.0],
		],
		"walls": [], "trees": 170, "tree": "bamboo", "belt": [-41.0, -60.0], "dry": -0.5,
	},
	# 月牙泉：三面沙山围着一弯水。沙山是一道道刀刃一样的脊（curve：把 ridges 的点连成弯的），水面由 dunes3d.gd 铺在 -0.42；
	# river 每个点第三个数是那儿水面有几成宽（两头收成尖，才是月牙），deep 挖多深
	"dunes": {
		"x": [-150.0, 190.0], "z": [-4.8, -205.0], "cols": 200, "rows": 120, "floor": -4.0, "slope": 0.52, "round": 0.18, "rough": 0.0, "curve": 8, "hole": -0.75,
		"valley": [-4.8, 0.0], "deep": 1.25,
		"river": [[-9, -6.6, 0.05], [-3, -8.6, 0.5], [5, -10.6, 0.9], [13, -11.4, 1.0], [21, -10.6, 0.9], [29, -8.6, 0.5], [35, -6.6, 0.05]], "half": 3.4,
		"ridges": [
			# 左边一座：尖在后头，脊拧着往泉边下来
			[[-20, -74, 20.0], [-11, -66, 17.5], [-13, -56, 13.5], [-4, -48, 10.0], [-6, -39, 6.0], [2, -33, 2.0]],
			[[-20, -74, 20.0], [-38, -66, 17.0], [-50, -50, 14.0], [-64, -40, 11.0]],
			# 右边一座高的：S 形的脊一直伸到木梯子后头
			[[56, -80, 27.0], [45, -70, 23.0], [47, -58, 18.0], [36, -49, 13.5], [38, -39, 8.5], [29, -32, 3.0]],
			[[56, -80, 27.0], [72, -66, 23.0], [80, -50, 18.0], [96, -38, 14.0]],
			# 当中远处一道，矮下去一截，天从这儿露出来
			[[-20, -74, 20.0], [-2, -96, 17.0], [16, -104, 21.0], [34, -98, 18.0], [56, -80, 27.0]],
			[[16, -104, 21.0], [10, -90, 15.0], [16, -78, 9.0], [11, -66, 4.0]],
			[[-150, -120, 34.0], [-100, -130, 30.0], [-60, -122, 36.0], [-34, -140, 30.0], [0, -150, 35.0], [40, -146, 31.0], [80, -136, 40.0], [130, -150, 46.0], [190, -140, 40.0]],
		],
		"walls": [], "trees": 0,
	},
	# 灯塔岛：一道岬角伸进海里，上头平、边上是崖（mesa：脊两边平的那一截多宽），灯塔立在尖上（beacon3d.gd）。
	# surf：海面多高；贴着岸线另烘一圈浅水，浪花画在上头（art3d/vista/beacon_surf.res）
	"beacon": {
		"x": [-150.0, 190.0], "z": [-5.0, -205.0], "cols": 220, "rows": 128, "floor": -4.6, "slope": 2.7, "round": 0.0, "rough": 0.32, "mesa": 4.6, "surf": -0.9,
		"ridges": [
			[[10, -35, 4.2], [15, -36, 4.7], [22, -38, 5.3], [32, -41, 6.2], [44, -38, 7.4], [57, -33, 8.4], [70, -30, 9.5], [100, -30, 11.0], [190, -34, 12.0]],
			[[64, -28, 8.6], [57, -20, 5.2], [52, -12, 2.2], [50, -5, 0.2]],
			[[-150, -1.6, 0.0], [190, -1.6, 0.0]],
			[[-60, -30, 4.6], [-40, -27, 3.0], [-27, -30, 1.8]],
			[[-96, -150, 11.0], [-70, -156, 17.0], [-46, -150, 9.0]], [[-10, -186, 7.0], [14, -190, 12.0], [34, -186, 6.0]], [[66, -176, 13.0], [104, -184, 22.0], [140, -176, 14.0]],
		],
		"towers": [[-9, -46, 2.5, 6.2], [-14, -52, 3.6, 10.5], [-5.5, -53, 1.7, 3.6], [-23, -64, 4.2, 8.0], [3.6, -40.5, 1.5, 2.6]],
		"walls": [], "trees": 90, "dry": 3.0, "bare": [[2.0, -48.0, 29.0]],
	},
	# 公园湖对岸：三层山，一层比一层高、一层比一层淡；头一层的山头上一座八面七层的塔（pagodas：[x, z, 底半径, 高]）
	"park": {
		"x": [-120.0, 155.0], "z": [-37.0, -180.0], "cols": 62, "rows": 30, "floor": -0.6, "slope": 0.52, "round": 0.10, "rough": 0.34,
		"valley": [-37.0, 0.02],
		"ridges": [
			[[-70, -58, 7.0], [-34, -62, 8.6], [-12, -58, 6.4], [2, -60, 3.6]], [[12, -62, 4.2], [25, -60, 8.8], [34, -62, 7.2], [44, -58, 4.6]], [[56, -60, 7.4], [76, -56, 9.6], [120, -62, 11.0]],
			[[-110, -96, 17.0], [-56, -100, 15.0], [-22, -96, 19.5], [4, -102, 14.0], [36, -98, 18.5], [66, -104, 15.0], [112, -98, 21.0]],
			[[-120, -156, 27.0], [-60, -160, 23.0], [-30, -154, 29.0], [6, -162, 23.0], [30, -158, 31.0], [70, -160, 25.0], [104, -156, 33.0], [155, -160, 28.0]],
		],
		"walls": [], "trees": 170, "pagodas": [[25.0, -60.0, 1.15, 8.2]], "dry": -0.2, "woods": [-46.0, -100.0],
	},
	# 乡下：地那头的坡上一级级梯田（vista_land 的 terrace 照高度切），再往后是两道青山
	"village": {
		"x": [-125.0, 160.0], "z": [-27.0, -185.0], "cols": 66, "rows": 34, "floor": -0.4, "slope": 0.48, "round": 0.08, "rough": 0.22,
		"valley": [-29.0, 0.05],
		"ridges": [
			[[-70, -50, 9.0], [-30, -56, 11.5], [-8, -60, 8.0], [6, -66, 5.0]], [[24, -64, 6.4], [40, -56, 11.0], [58, -52, 12.0], [110, -50, 10.0]],
			[[-120, -98, 21.0], [-50, -104, 24.0], [-14, -98, 18.0], [16, -106, 23.0], [52, -100, 19.0], [96, -102, 26.0], [160, -98, 23.0]],
			[[-125, -166, 34.0], [-52, -170, 28.0], [-16, -164, 36.0], [22, -172, 29.0], [58, -166, 39.0], [108, -170, 31.0], [160, -166, 36.0]],
		],
		"walls": [], "trees": 120, "dry": 0.4, "copse": 0.12, "woods": [-36.0, -96.0],
	},
	# 海边：右手一道长长的岬角伸到灯塔底下，左手另一道；海面在 -0.38
	"seaside": {
		"x": [-150.0, 190.0], "z": [-54.0, -150.0], "cols": 124, "rows": 42, "floor": -3.4, "slope": 1.7, "round": 0.0, "rough": 0.30, "mesa": 3.4, "hole": -1.4,
		"ridges": [
			[[41, -64, 1.6], [49, -66.5, 2.7], [58, -68, 4.4], [70, -74, 7.2], [92, -78, 9.0], [190, -84, 13.0]],
			[[-150, -66, 13.0], [-78, -70, 10.0], [-54, -72, 7.6], [-38, -70, 4.6], [-28, -66, 2.2]],
			[[-150, -120, 24.0], [-96, -126, 20.0], [-56, -128, 15.0], [-30, -124, 7.0]], [[96, -130, 15.0], [130, -134, 22.0], [190, -130, 26.0]],
		],
		"towers": [[33.5, -61.5, 1.5, 3.4], [-19.5, -68, 2.6, 6.8], [-14.0, -64, 1.3, 2.6]],
		"walls": [], "trees": 80, "dry": 2.4, "bare": [[40.0, -75.0, 55.0]], "woods": [-60.0, -90.0],
	},
}
const TILE := 47.0      ## 一条多宽（米）：整片山是一件的话，镜头外的那大半也得交给显卡算
var fbm := FastNoiseLite.new()
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.trim_prefix("--only=")
	fbm.seed = 1368
	fbm.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fbm.frequency = 0.028
	fbm.fractal_octaves = 5
	for id: String in PLACES:
		if only == "" or only == id:
			_bake(id, PLACES[id])
	quit()


## 山脊那几串点。写了 curve 的（沙山）先连成弯的：每两点之间补这么多个
var _bent := {}
func _ridges(p: Dictionary) -> Array:
	var n := int(p.get("curve", 0))
	if n == 0:
		return p.ridges
	if not _bent.has(p):
		var all: Array = []
		for r: Array in p.ridges:
			var line: Array = []
			for i in r.size() - 1:
				var v := func(k: int) -> Vector3:
					var g: Array = r[clampi(k, 0, r.size() - 1)]
					return Vector3(g[0], g[2], g[1])
				for j in n:
					var q: Vector3 = v.call(i).cubic_interpolate(v.call(i + 1), v.call(i - 1), v.call(i + 2), float(j) / n)
					line.append([q.x, q.z, q.y])
			line.append(r[-1])
			all.append(line)
		_bent[p] = all
	return _bent[p]


## 离最近那道山脊多远，脊上那点多高
func _height(p: Dictionary, x: float, z: float) -> float:
	var best := -1e9
	var at := Vector2(x, z)
	for r: Array in _ridges(p):
		for i in r.size() - 1:
			var a := Vector2(r[i][0], r[i][1])
			var b := Vector2(r[i + 1][0], r[i + 1][1])
			var t := clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			var d := at.distance_to(a.lerp(b, t))
			var top := lerpf(r[i][2], r[i + 1][2], t)
			# 近脊陡、远了缓：山是尖的，谷是圆的
			var e := minf(d, 60.0)
			if p.has("mesa"):      # 岬角：上头平平的一截，到边上一下子落下去
				var w := float(p.mesa) * (1.0 + 0.45 * fbm.get_noise_2d(x * 2.2 + 90.0, z * 2.2))
				best = maxf(best, top - 0.10 * minf(d, w) - p.slope * maxf(d - w, 0.0))
				continue
			best = maxf(best, top - p.slope * d * (1.0 + 4.0 / (d + 6.0)) + 0.0048 * float(p.get("round", 1.0)) * e * e)
	var far := clampf(-z / 160.0, 0.0, 1.0)
	var rib := 1.0 - absf(fbm.get_noise_2d(x * 1.6 + 40.0, z * 1.6))   # 一道道的山筋
	var h := maxf(best, p.floor)
	var off := clampf((_ridge_gap(p, at) - 1.6) / 6.0, 0.0, 1.0)            # 脊上留平：城墙要站得住
	var up := 0.0
	if p.has("valley"):   # 谷底：平着往里抬；山脚和它接圆
		up = maxf(p.valley[0] - z, 0.0) * float(p.valley[1])
		if p.has("ease"):   # 坡很缓的地方，天边那道岗的山脚会一路拖到跟前来：近处按谷底算，走远了才是岗
			h = lerpf(up - 2.6, maxf(h, up), smoothstep(float(p.ease[0]), float(p.ease[1]), -z))
		var k := clampf((h - up) / 5.0 + 0.5, 0.0, 1.0)
		h = lerpf(up, h, k) + 5.0 * k * (1.0 - k) * 0.5
		off *= k
	h += (fbm.get_noise_2d(x, z) * lerpf(3.4, 7.0, far) + (rib * rib - 0.55) * lerpf(2.6, 6.0, far)) * off * p.rough
	if p.has("valley"):
		h += fbm.get_noise_2d(x * 2.0, z * 2.0) * 0.5 * clampf((p.valley[0] - z) / 10.0, 0.0, 1.0)
	if p.has("river"):   # 河道：压到比坡面低一点，两边慢慢接上去
		var gap := 1e9
		for i in p.river.size() - 1:
			var a := Vector2(p.river[i][0], p.river[i][1])
			var b := Vector2(p.river[i + 1][0], p.river[i + 1][1])
			var q := Geometry2D.get_closest_point_to_segment(at, a, b)
			var wide := 1.0
			if p.river[i].size() > 2:
				wide = lerpf(p.river[i][2], p.river[i + 1][2], a.distance_to(q) / a.distance_to(b))
			gap = minf(gap, at.distance_to(q) + float(p.half) * (1.0 - wide))
		h = lerpf(up - float(p.get("deep", 0.30)), h, smoothstep(float(p.half), float(p.half) + 3.4, gap))
	return maxf(h, p.floor)


func _ridge_gap(p: Dictionary, at: Vector2) -> float:
	var best := 1e9
	for r: Array in _ridges(p):
		for i in r.size() - 1:
			best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(r[i][0], r[i][1]), Vector2(r[i + 1][0], r[i + 1][1]))))
	return best


func _bake(id: String, p: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# 山：近处格子密、远处稀
	var pos := PackedVector3Array()
	var rows: int = p.rows
	var cols: int = p.cols
	for j in rows + 1:
		var v := float(j) / rows
		var z := lerpf(p.z[0], p.z[1], pow(v, 1.7))
		for i in cols + 1:
			var u := float(i) / cols * 2.0 - 1.0
			var x: float = lerpf(p.x[0], p.x[1], 0.5) + signf(u) * pow(absf(u), 1.35) * (p.x[1] - p.x[0]) * 0.5
			pos.append(Vector3(x, _height(p, x, z), z))
	# 沙山的脊要一刀切：离脊不到半格的点挪到脊上去，明暗、天边那道线才不锯齿
	var on := {}
	if p.has("curve"):
		var grid := pos.duplicate()
		for j in range(1, rows):
			for i in range(1, cols):
				var k := j * (cols + 1) + i
				var g := Vector2(grid[k].x, grid[k].z)
				var cell := Vector2(grid[k + 1].x - grid[k - 1].x, grid[k - cols - 1].z - grid[k + cols + 1].z) * 0.5
				var near := 1e9
				for r: Array in _ridges(p):
					for s in r.size() - 1:
						var q := Geometry2D.get_closest_point_to_segment(g, Vector2(r[s][0], r[s][1]), Vector2(r[s + 1][0], r[s + 1][1]))
						var off := (q - g) / cell
						var far := maxf(absf(off.x), absf(off.y))
						if far < 0.52 and far < near:
							near = far
							pos[k] = Vector3(q.x, _height(p, q.x, q.y), q.y)
							on[k] = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in rows + 1:
		for i in cols + 1:
			var k := j * (cols + 1) + i
			var q := pos[k]
			var l := pos[k - 1] if i > 0 else q
			var r := pos[k + 1] if i < cols else q
			var n := pos[k - cols - 1] if j > 0 else q
			var f := pos[k + cols + 1] if j < rows else q
			var nor := (r - l).cross(n - f).normalized() if j > 0 or i > 0 else Vector3.UP
			if nor.y < 0.0:
				nor = -nor
			var dip := clampf(((l.y + r.y + n.y + f.y) * 0.25 - q.y) * 0.9, 0.0, 1.0)
			var steep := 1.0 - nor.y
			var stone := smoothstep(0.34, 0.58, steep)
			if p.has("mesa"):      # 崖：一过坡沿就是石头
				stone = smoothstep(0.16, 0.34, steep)
			if p.has("curve"):   # 沙山：法线照坡面算、不跨着脊抹平；g 记离脊多远（vista_land.gdshader 的 crest）
				var gap := _ridge_gap(p, Vector2(q.x, q.z))
				var e := clampf(gap * 0.6, 0.04, 4.0)      # 离脊越远看得越宽，坡面上不会一小块一小块地翻
				nor = Vector3(_height(p, q.x - e, q.z) - _height(p, q.x + e, q.z), 2.0 * e, _height(p, q.x, q.z - e) - _height(p, q.x, q.z + e)).normalized()
				stone = clampf(gap / 2.5, 0.0, 1.0)
			st.set_normal(nor)
			st.set_color(Color(clampf(1.15 - steep * 1.6, 0.0, 1.0), stone, dip, 1.0))
			st.add_vertex(q)
	for j in rows:
		for i in cols:
			var k := j * (cols + 1) + i
			var cut := [[k, k + cols + 1, k + 1], [k + 1, k + cols + 1, k + cols + 2]]
			if on.has(k) and on.has(k + cols + 2) and not (on.has(k + 1) and on.has(k + cols + 1)):   # 脊斜着过这一格：对角线顺着它切
				cut = [[k, k + cols + 1, k + cols + 2], [k, k + cols + 2, k + 1]]
			for t: Array in cut:
				# 照得出倒影的水：水底下那块不铺，不然挡住翻在底下的那份山
				if p.has("hole") and maxf(pos[t[0]].y, maxf(pos[t[1]].y, pos[t[2]].y)) < float(p.hole):
					continue
				for q: int in t:
					st.add_index(q)
	mesh = st.commit(mesh)
	mesh.surface_set_name(0, "land")
	if p.has("towers"):
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: Array in p.towers:
			_tower(st, Vector3(t[0], -1.2, t[1]), t[2], float(t[3]) + 1.2, rng, 26 if t[1] > -90.0 else 18, 18 if t[1] > -90.0 else 12)
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "towers")
	# 近处山坡上的树：一团团的冠，越近越大
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := 0
	var tries := 0
	while made < int(p.trees) and tries < 20000:
		tries += 1
		var z := -14.0 - pow(rng.randf(), 1.3) * 84.0
		if p.has("woods"):   # 从多远长到多远（湖对岸、地那头）
			z = lerpf(p.woods[0], p.woods[1], pow(rng.randf(), 1.3))
		if p.has("belt"):    # 只长在这一溜（江岸上的竹林）
			z = lerpf(p.belt[0], p.belt[1], rng.randf())
		var half := 20.0 - z * 0.75
		var x := rng.randf_range(15.0 - half, 15.0 + half)
		if _ridge_gap(p, Vector2(x, z)) < 1.9:
			continue
		var y := _height(p, x, z)
		if y < float(p.get("dry", -6.5)):
			continue
		var held := false
		for q: Array in p.get("bare", []):   # 村子、场院那块不长树：[左, 远, 右]
			held = held or (x > q[0] and x < q[2] and z > q[1])
		if held:
			continue
		if p.has("copse") and fbm.get_noise_2d(x * 1.7 + 11.0, z * 1.7) < float(p.copse):   # 成林子长，田里空着
			continue
		var s := rng.randf_range(0.8, 1.6) * lerpf(1.0, 1.35, clampf(-z / 70.0, 0.0, 1.0))
		if str(p.get("tree", "")) == "pine":
			_pine(st, Vector3(x, y - 0.1, z), s * 0.85, rng)
		elif str(p.get("tree", "")) == "bamboo":
			_bamboo(st, Vector3(x, y - 0.1, z), s, rng)
		else:
			_blob(st, Vector3(x, y + s * 0.55, z), Vector3(s, s * rng.randf_range(0.9, 1.35), s), rng, rng.randf())
		made += 1
	st.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count() - 1, "trees")
	if not (p.walls as Array).is_empty():
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for w: int in p.walls:
			_wall(st, p, p.ridges[w], p.wall_k)
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_name(2, "wall")
	if p.has("pagodas"):
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: Array in p.pagodas:
			_pagoda(st, Vector3(t[0], _height(p, t[0], t[1]) - 0.3, t[1]), t[2], t[3])
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "pagodas")
	if p.has("surf"):
		_surf(id, p)
	var path := "res://art3d/vista/%s.res" % id
	DirAccess.make_dir_recursive_absolute("res://art3d/vista")
	ResourceSaver.save(_tiles(mesh), path, ResourceSaver.FLAG_COMPRESS)
	var tris := 0
	for i in mesh.get_surface_count():
		tris += mesh.surface_get_array_index_len(i) / 3 if mesh.surface_get_array_index_len(i) > 0 else mesh.surface_get_array_len(i) / 3
	print("✓ %s：%d 面，%d 棵树，%d KB" % [id, tris, made, FileAccess.get_file_as_bytes(path).size() / 1024])


## 岸边那圈浅水：贴着海面的一层格子，顶点颜色 r 记那儿多深（0 岸线、1 两米多），浪花照着它一圈圈往岸上推（surf.gdshader）
func _surf(id: String, p: Dictionary) -> void:
	var y := float(p.surf)
	var cell := 0.55
	var wide := 2.4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep := func(x: float, z: float) -> float:
		var d := y - _height(p, x, z)
		for t: Array in p.get("towers", []):
			d = minf(d, (Vector2(x - t[0], z - t[1]).length() - float(t[2]) * 1.12) * 0.9)
		return d
	var nx := int(118.0 / cell)
	var nz := int(66.0 / cell)
	var grid := PackedFloat32Array()
	for j in nz + 1:
		for i in nx + 1:
			grid.append(deep.call(-44.0 + i * cell, -5.0 - j * cell))
	var tris := 0
	for j in nz:
		for i in nx:
			var k := j * (nx + 1) + i
			var four := [grid[k], grid[k + 1], grid[k + nx + 1], grid[k + nx + 2]]
			if four.min() > wide or four.max() < -0.25:
				continue
			for c: Array in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
				st.set_color(Color(clampf(grid[k + c[1] * (nx + 1) + c[0]] / wide, 0.0, 1.0), 0, 0))
				st.add_vertex(Vector3(-44.0 + (i + c[0]) * cell, y + 0.03, -5.0 - (j + c[1]) * cell))
			tris += 2
	st.index()
	var path := "res://art3d/vista/%s_surf.res" % id
	ResourceSaver.save(st.commit(), path, ResourceSaver.FLAG_COMPRESS)
	print("✓ %s 的浪花：%d 面，%d KB" % [id, tris, FileAccess.get_file_as_bytes(path).size() / 1024])


## 一座石灰岩的山：平地上拔起来，身子直、头圆、脚底往外撇一点；朝哪边歪、哪一面是崖都随机。崖上露石头，别处盖着树
func _tower(st: SurfaceTool, at: Vector3, r: float, h: float, rng: RandomNumberGenerator, seg: int, rings: int) -> void:
	var seed_at := Vector2(rng.randf() * 200.0, rng.randf() * 200.0)
	var lean := Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.1, 0.1)) * r
	var flat := rng.randf_range(0.80, 1.0)
	var bluff := rng.randf() * TAU            # 崖朝哪边
	var blunt := rng.randf_range(2.2, 4.2)    # 头有多圆
	var pts: Array = []
	for j in rings + 1:
		var t := 1.0 - pow(1.0 - float(j) / rings, 1.7)      # 山头那儿圈密些：圆的，不是一个尖
		var w := pow(maxf(1.0 - pow(t, blunt), 0.0), 0.62) * 0.92 + 0.30 * pow(maxf(1.0 - t / 0.20, 0.0), 2.0)
		var row: Array = []
		for i in seg:
			var a := TAU * i / seg
			var c := Vector2(cos(a), sin(a))
			var rough := fbm.get_noise_2d(seed_at.x + c.x * 26.0 + t * 30.0, seed_at.y + c.y * 26.0) * 0.55 + fbm.get_noise_2d(seed_at.x + a * 40.0, t * 60.0) * 0.10
			var cut := smoothstep(0.55, 0.95, cos(a - bluff)) * smoothstep(0.16, 0.30, t) * (1.0 - smoothstep(0.62, 0.86, t))    # 崖：削进去一块
			var k := r * maxf(w * (1.0 + rough) - cut * 0.16, 0.0)
			row.append(at + Vector3(c.x * k + lean.x * t * t, h * t + (fbm.get_noise_2d(seed_at.x + c.x * 18.0, seed_at.y + c.y * 18.0 + 70.0) * h * 0.07 * (1.0 - t * t)), c.y * k * flat + lean.y * t * t))
		pts.append(row)
	var nor := func(j: int, i: int) -> Vector3:
		var u: Vector3 = pts[j][(i + 1) % seg] - pts[j][(i + seg - 1) % seg]
		var v: Vector3 = pts[mini(j + 1, rings)][i] - pts[maxi(j - 1, 0)][i]
		var n := v.cross(u).normalized()
		var out: Vector3 = pts[j][i] - at - Vector3(0, h * 0.3, 0)
		return Vector3.UP if j == rings else (n if n.dot(out) > 0.0 else -n)
	var put := func(j: int, i: int) -> void:
		var q: Vector3 = pts[j][i % seg]
		var n: Vector3 = nor.call(j, i % seg)
		var a := TAU * (i % seg) / seg
		var t := (q.y - at.y) / h
		var bare := smoothstep(0.35, 0.85, cos(a - bluff)) * smoothstep(0.12, 0.26, t) * (1.0 - smoothstep(0.66, 0.90, t))
		bare = maxf(bare, smoothstep(0.10, 0.30, fbm.get_noise_2d(seed_at.x + a * 22.0, q.y * 1.4)) * 0.75 * (1.0 - smoothstep(0.75, 0.95, t)))
		st.set_normal(n)
		st.set_color(Color(1.0, bare * (1.0 - smoothstep(0.45, 0.75, n.y)), 0.35 * (1.0 - smoothstep(0.0, 0.22, t)), 1.0))
		st.add_vertex(q)
	for j in rings:
		for i in seg:
			for c: Array in [[j, i], [j + 1, i], [j, i + 1], [j, i + 1], [j + 1, i], [j + 1, i + 1]]:
				put.call(c[0], c[1])


## 八面七层的塔，瘦长的（照西湖边的保俶塔）：每层往里收，出一圈檐，四面开窗，顶上一根铁刹
func _pagoda(st: SurfaceTool, at: Vector3, r: float, tall: float) -> void:
	var drum := func(y0: float, y1: float, r0: float, r1: float, tone: float) -> void:
		st.set_color(Color(tone, 0.0, 0.0, 0.5))
		st.set_smooth_group(-1)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			var c := TAU * (i + 1.5) / 8.0
			var p0 := at + Vector3(cos(a) * r0, y0, sin(a) * r0)
			var p1 := at + Vector3(cos(c) * r0, y0, sin(c) * r0)
			var q0 := at + Vector3(cos(a) * r1, y1, sin(a) * r1)
			var q1 := at + Vector3(cos(c) * r1, y1, sin(c) * r1)
			for v: Vector3 in [p0, p1, q0, q0, p1, q1]:
				st.add_vertex(v)
	var body := tall * 0.80
	var y := 0.0
	for k in 7:
		var h := body / 7.0 * lerpf(1.16, 0.84, k / 6.0)
		var a := r * lerpf(1.0, 0.56, k / 7.0)
		var c := r * lerpf(1.0, 0.56, (k + 0.8) / 7.0)
		drum.call(y, y + h * 0.80, a, c, 0.1)
		drum.call(y + h * 0.74, y + h * 0.84, c, c * 1.30, 0.6)     # 檐：往外挑，再收回来
		drum.call(y + h * 0.84, y + h, c * 1.30, c * 0.94, 0.75)
		for i in 8:
			var t := TAU * i / 8.0
			_box(st, at + Vector3(cos(t), 0, sin(t)) * (a + c) * 0.47 + Vector3(0, y + h * 0.40, 0), Vector3(0.10, h * 0.34, a * 0.26), Basis(Vector3.UP, -t), 0.0, 1.0)
		y += h
	drum.call(y, y + tall * 0.05, r * 0.52, r * 0.10, 0.75)
	drum.call(y + tall * 0.05, tall, r * 0.09, 0.0, 0.8)


## 一丛凤尾竹：十来根从一处冒出来，往外弯、梢头垂着
func _bamboo(st: SurfaceTool, at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var tone := rng.randf()
	var n := 9
	for k in n:
		var a := TAU * k / n + rng.randf() * 0.5
		var out := Vector3(cos(a), 0, sin(a)) * s * rng.randf_range(0.9, 1.7)
		var tall := s * rng.randf_range(2.6, 4.0)
		var side := Vector3(-sin(a), 0, cos(a))
		var line := [at, at + out * 0.40 + Vector3(0, tall * 0.52, 0), at + out * 0.72 + Vector3(0, tall * 0.96, 0), at + out * 1.15 + Vector3(0, tall * 0.86, 0)]
		var wide := [0.34 * s, 0.52 * s, 0.46 * s, 0.02 * s]
		for j in 3:
			for e: float in [-1.0, 1.0]:      # 一根是屋脊一样的两片，中间高两边垂
				var p0: Vector3 = line[j]
				var p1: Vector3 = line[j + 1]
				var q0: Vector3 = p0 + side * e * wide[j] - Vector3(0, wide[j] * 0.8, 0)
				var q1: Vector3 = p1 + side * e * wide[j + 1] - Vector3(0, wide[j + 1] * 0.8, 0)
				var nn := (side * e * 0.5 + out.normalized() * 0.45 + Vector3(0, 0.75, 0)).normalized()
				for tri: Array in [[p0, q0, p1], [q0, q1, p1]]:
					var f: Vector3 = ((tri[1] as Vector3) - tri[0]).cross((tri[2] as Vector3) - tri[0])
					for v: Vector3 in (tri if f.dot(nn) < 0.0 else [tri[0], tri[2], tri[1]]):
						st.set_normal(nn)
						st.set_color(Color(tone, 0.0, clampf(0.62 - (v.y - at.y) / tall * 0.6, 0.0, 1.0), 0.0))
						st.add_vertex(v)


## 一团树冠：低面数的疙瘩球，法线往外撇，亮暗自己成团
func _blob(st: SurfaceTool, c: Vector3, r: Vector3, rng: RandomNumberGenerator, tone: float) -> void:
	var seg := 7
	var rings := [0.95, 0.35, -0.45]
	var tip := c + Vector3(0, r.y, 0)
	var pts: Array = []
	var turn := rng.randf() * TAU
	for h: float in rings:
		var row: Array = []
		var w := sqrt(maxf(1.0 - h * h * 0.8, 0.05))
		for i in seg:
			var a := turn + TAU * i / seg + h
			var k := w * rng.randf_range(0.82, 1.12)
			row.append(c + Vector3(cos(a) * r.x * k, h * r.y * 0.8, sin(a) * r.z * k))
		pts.append(row)
	var put := func(v: Vector3) -> void:
		st.set_normal(((v - c) / r + Vector3(0, 0.25, 0)).normalized())
		st.set_color(Color(tone, 0.0, clampf(0.55 - (v.y - c.y) / r.y * 0.6, 0.0, 1.0), 0.0))
		st.add_vertex(v)
	for i in seg:
		var n := (i + 1) % seg
		for v: Vector3 in [tip, pts[0][i], pts[0][n]]:
			put.call(v)
		for k in 2:
			for v: Vector3 in [pts[k][i], pts[k + 1][i], pts[k][n], pts[k][n], pts[k + 1][i], pts[k + 1][n]]:
				put.call(v)


## 一棵松：三层裙摆，一层比一层小，边上参差；朝上的面落得住雪
func _pine(st: SurfaceTool, at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var tone := rng.randf()
	var tall := r * rng.randf_range(3.0, 4.2)
	for k in 3:
		var y0: float = tall * [0.10, 0.36, 0.62][k]
		var y1: float = tall * [0.56, 0.80, 1.0][k]
		var w: float = r * [1.0, 0.76, 0.5][k]
		var turn := rng.randf() * TAU
		var rim: Array = []
		for i in 8:
			var a := turn + TAU * i / 8.0
			rim.append(at + Vector3(cos(a) * w * (1.0 if i % 2 == 0 else 0.74), y0 + (0.0 if i % 2 == 0 else 0.10 * r), sin(a) * w * (1.0 if i % 2 == 0 else 0.74)))
		var tip := at + Vector3(0, y1, 0)
		for i in 8:
			var a: Vector3 = rim[i]
			var c: Vector3 = rim[(i + 1) % 8]
			for v: Vector3 in [tip, a, c]:
				var out := Vector3(v.x - at.x, 0, v.z - at.z).normalized() if v != tip else ((a + c) * 0.5 - at) * Vector3(1, 0, 1)
				st.set_normal((out.normalized() * 0.75 + Vector3.UP * 0.66).normalized())
				st.set_color(Color(tone, 0.0, 0.05 if v == tip else 0.5, 0.0))
				st.add_vertex(v)


## 盘在山脊上的城墙：一小段一小段的墙身，两边一个个垛子，拐弯和高处一座敌楼
func _wall(st: SurfaceTool, p: Dictionary, ridge: Array, g: float) -> void:
	var curve := Curve3D.new()
	for i in ridge.size():
		var a := Vector3(ridge[i][0], ridge[i][2], ridge[i][1])
		var prev: Array = ridge[maxi(i - 1, 0)]
		var next: Array = ridge[mini(i + 1, ridge.size() - 1)]
		var t := (Vector3(next[0], next[2], next[1]) - Vector3(prev[0], prev[2], prev[1])) / 6.0
		curve.add_point(a, -t, t)
	var len := curve.get_baked_length()
	var at := 0.0
	var wide := 1.7 * g
	var last := Vector3.INF
	while at < len:
		var q := curve.sample_baked(at)
		q.y = maxf(_height(p, q.x, q.z), q.y - 0.5) + 0.2
		var far := clampf(-q.z / 150.0, 0.0, 1.0)
		var step := lerpf(1.2, 2.6, far)
		if last.is_finite():
			var d := q - last
			var flat := Vector3(d.x, 0, d.z)
			var b := Basis(Vector3.UP, atan2(-d.z, d.x))
			var run := flat.length()
			var mid := (last + q) * 0.5
			var skew := d.y
			_box(st, mid + Vector3(0, -0.9, 0) * g, Vector3(run + 0.12, 3.4 * g, wide * 2.0), b, skew, 0.0)
			for s: float in [-1.0, 1.0]:
				_box(st, mid + b.z * s * (wide - 0.15 * g) + Vector3(0, 0.98, 0) * g, Vector3(run + 0.1, 0.45 * g, 0.32 * g), b, skew, 0.15)
				_box(st, mid + b.z * s * (wide - 0.15 * g) + Vector3(0, 1.45, 0) * g, Vector3(run * 0.52, 0.55 * g, 0.32 * g), b, skew * 0.52, 0.25)
		last = q
		at += step
	# 敌楼
	for i in range(1, ridge.size()):
		if i % 2 == 0 and i < ridge.size() - 1:   # 隔一个弯一座
			continue
		var c := curve.get_closest_point(Vector3(ridge[i][0], ridge[i][2], ridge[i][1]))
		c.y = maxf(_height(p, c.x, c.z), c.y - 0.4)
		var o := curve.get_closest_offset(c)
		var dir := curve.sample_baked(minf(o + 1.0, len)) - curve.sample_baked(maxf(o - 1.0, 0.0))
		var b := Basis(Vector3.UP, atan2(-dir.z, dir.x))
		var k := g * lerpf(1.0, 1.35, clampf(-c.z / 120.0, 0.0, 1.0))
		_box(st, c + Vector3(0, 1.0 * k, 0), Vector3(5.4, 6.4, 5.0) * k, b, 0.0, 0.05)
		_box(st, c + Vector3(0, 4.35 * k, 0), Vector3(5.8, 0.3, 5.4) * k, b, 0.0, 0.35)
		for x in 3:
			for s: float in [-1.0, 1.0]:
				_box(st, c + b * (Vector3((x - 1) * 1.5, 2.6, s * 2.5) * k), Vector3(0.62, 1.1, 0.12) * k, b, 0.0, 1.0)
		for x in 5:
			for s: float in [-1.0, 1.0]:
				_box(st, c + b * (Vector3((x - 2) * 1.25, 4.95, s * 2.5) * k), Vector3(0.7, 0.9, 0.32) * k, b, 0.0, 0.2)
				if x in [1, 2, 3]:
					_box(st, c + b * (Vector3(s * 2.72, 4.95, (x - 2) * 1.35) * k), Vector3(0.32, 0.9, 0.7) * k, b, 0.0, 0.2)


## 一个盒子；skew 是右头比左头高多少（顺着坡走）；tone 记进颜色：砖的深浅，1 是黑洞洞的箭窗
func _box(st: SurfaceTool, c: Vector3, size: Vector3, b: Basis, skew: float, tone: float) -> void:
	var h := size * 0.5
	var v: Array = []
	for i in 8:
		var sx := 1.0 if i & 1 else -1.0
		var q := Vector3(sx * h.x, (1.0 if i & 2 else -1.0) * h.y, (1.0 if i & 4 else -1.0) * h.z)
		v.append(c + b * q + Vector3(0, sx * skew * 0.5, 0))
	st.set_color(Color(tone, 0.0, 0.0, 0.5))
	st.set_smooth_group(-1)
	for f: Array in [[4, 6, 7, 5], [1, 3, 2, 0], [5, 7, 3, 1], [0, 2, 6, 4], [6, 2, 3, 7]]:
		for k: int in [f[0], f[1], f[2], f[0], f[2], f[3]]:
			st.add_vertex(v[k])


## 竖着切：一个三角归它中心所在的那一条。山、树、城墙是同一种料，一条里并成一件，重合的点并掉
static func _tiles(mesh: ArrayMesh) -> MeshLibrary:
	var cut := {}
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, idx.size(), 3):
			var k := floori((v[idx[t]].x + v[idx[t + 1]].x + v[idx[t + 2]].x) / 3.0 / TILE)
			if not cut.has(k):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				cut[k] = st
			for i in 3:
				cut[k].set_normal(n[idx[t + i]])
				cut[k].set_color(c[idx[t + i]])
				cut[k].add_vertex(v[idx[t + i]])
	var lib := MeshLibrary.new()
	var keys := cut.keys()
	keys.sort()
	for k: int in keys:
		(cut[k] as SurfaceTool).index()
		lib.create_item(lib.get_item_list().size())
		lib.set_item_mesh(lib.get_item_list().size() - 1, (cut[k] as SurfaceTool).commit())
	return lib
