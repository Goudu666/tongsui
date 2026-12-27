extends RefCounted
## 自己攒回来的东西摆进屋里（content/nest.yaml，规则在 server/src/nest.ts，说明见 docs/HOME.md 第七节）。
## stage3d.nest 把 WORLD.part_home 递进来：谁的东西摆在哪张图、哪一边，墙上挂着哪几件作品。摆的没变就什么都不做。
## 每处家一张位子表（AT）：东西的位子（slot）→ [x, y, z, 转多少, 放几倍]，照左边青家那间写，梅家那间 x 翻过来。
## 每样东西一个小函数（_<id>），以落脚的那一点为原点，拿盒子、管子、道具库里的模型拼。不加灯。
## 添一样东西：yaml 里写一条，这儿写一个 _<id>，用了新位子就在 AT 里八处家都给个地方（unit_nest 数着）。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const P := preload("res://scripts/ui/palette.gd")
const Ink := preload("res://scripts/ui/ink_art.gd")
const WOOD := Color("#8a5a38")
const WOOD_D := Color("#5a3a28")
const WOOD_L := Color("#c0935c")
const STEEL := Color("#9aa2a8")
const DARK := Color("#2d2e36")
const CREAM := Color("#efe6d2")
const TEAL := Color("#2e8b7a")
const PLUM := Color("#d9485f")
const GOLD := Color("#d9a441")
const LEAF := Color("#4f8a4a")

## 架子上摆的几样，照这个次序从左往右排；架子先摆满 rows 里的头一块再摆第二块
## 同一个位子（slot）里个头不一样的几件，另有地方摆
const PLACE := {"shelfwall": "books", "sofa": "sofa", "rack": "rack", "glasshouse": "rack", "clockfloor": "tall"}
const SMALL := ["globe", "metro", "camera", "vase", "clock", "plaster", "ship", "coffee", "audio", "stove"]

## w 整张图多宽（梅家 x = w − x）；solo 一张图只一户，不翻；
## folk 街坊给的那块架子 [左头 x, 高, 墙面 z, 摆几样, 隔多宽]；rows 架子 [左头 x, 高, 墙面 z, 摆几样, 隔多宽]；hang 墙上挂作品的五处 [x, 正中多高, z, 多宽]
const AT := {
	"yard": {"w": 32.2, "folk": [5.95, 1.95, -2.30, 4, 0.28], "rows": [[2.50, 2.13, -2.30, 8, 0.42]],
		"hang": [[3.20, 1.78, -2.26, 0.52], [3.80, 1.80, -2.26, 0.42], [2.60, 1.55, -2.26, 0.40], [5.30, 1.65, -2.24, 0.48], [2.60, 1.05, -2.26, 0.40]],
		"chair": [4.35, 0.00, -1.15, -0.40], "shelf": [0.65, 1.50, -2.28], "lamp": [2.55, 0.00, -0.90], "board": [7.55, 1.75, -2.26], "guitar": [2.40, 0.00, -2.05], "huqin": [6.15, 1.10, -2.24], "stand": [2.95, 0.00, -0.70],
		"mic": [7.95, 0.00, -0.45], "easel": [6.10, 0.00, -0.60, 0.20], "shoes": [1.20, 0.00, 0.50], "ball": [3.20, 0.00, 0.62], "racket": [6.80, 1.50, -2.26], "weights": [3.90, 0.00, 0.66], "plants": [2.10, 0.00, 0.62],
		"chess": [7.15, 0.00, 0.62], "bed": [0.85, 0.62, -1.65], "bear": [0.35, 0.66, -1.50], "seat": [4.75, 0.00, -0.60, 0.35], "rug": [4.30, 0.00, 0.10], "lights": [0.40, 2.44, -2.24, 0.00, 7.00], "tank": [7.35, 0.00, -1.30],
		"cat": [4.75, 0.00, 0.60], "dog": [6.30, 0.00, 0.62], "bird": [5.60, 2.45, -1.00], "fan": [2.20, 0.00, -0.60], "aircon": [7.35, 2.36, -2.26], "chime": [4.90, 2.12, -2.00], "audio": [3.10, 0.79, -1.95], "stove": [5.50, 0.79, -1.55]},
	"tongzi": {"w": 34.0, "folk": [7.42, 1.30, -2.50, 4, 0.27], "rows": [[0.35, 2.33, -2.50, 5, 0.42], [5.35, 2.33, -2.50, 3, 0.42]],
		"hang": [[5.62, 1.98, -2.47, 0.62], [6.70, 1.48, -1.93, 0.40], [2.72, 1.86, -2.47, 0.36], [7.80, 1.92, -2.47, 0.52], [6.20, 1.98, -2.47, 0.40]],
		"chair": [4.82, 0.00, -1.30, -0.50], "shelf": [4.05, 2.62, -2.50], "lamp": [0.32, 0.00, -0.85], "board": [7.80, 2.48, -2.47], "guitar": [2.68, 0.00, -2.28], "huqin": [5.16, 1.12, -2.44], "stand": [2.86, 0.00, -0.95],
		"mic": [8.12, 0.00, -0.55], "easel": [4.95, 0.00, -0.62, 0.35], "shoes": [1.00, 0.00, 0.58], "ball": [3.92, 0.00, 0.62], "racket": [8.12, 1.72, -2.47], "weights": [4.55, 0.00, 0.66], "plants": [2.10, 0.00, 0.60],
		"chess": [6.62, 0.00, 0.62], "bed": [1.35, 0.60, -1.90], "bear": [0.95, 0.62, -1.62], "seat": [6.95, 0.00, -0.72, -0.35], "rug": [4.90, 0.00, 0.10], "lights": [0.60, 2.98, -2.46, 0.00, 3.00], "tank": [7.28, 0.00, -1.42],
		"cat": [5.35, 0.00, 0.62], "dog": [7.55, 0.00, 0.60], "bird": [5.05, 3.03, -1.10], "fan": [2.30, 0.00, -0.75], "aircon": [7.05, 2.66, -2.46], "chime": [4.62, 3.03, -1.90], "audio": [3.30, 0.78, -2.10], "stove": [5.98, 0.73, -1.42]},
	"building": {"w": 32.0, "folk": [4.60, 3.62, -2.60, 6, 0.34], "rows": [[2.30, 2.45, -2.60, 4, 0.42], [2.30, 1.80, -2.60, 4, 0.42]],
		"hang": [[0.70, 2.40, -2.54, 0.78], [1.60, 2.40, -2.54, 0.66], [1.15, 1.72, -2.54, 0.55], [1.80, 1.72, -2.54, 0.46], [10.50, 1.50, -2.54, 0.55]],
		"books": [10.50, 0.00, -2.58], "sofa": [9.85, 0.00, -0.98], "rack": [9.30, 0.00, -1.95], "piano": [3.20, 0.00, -1.75], "screen": [6.80, 0.00, -1.35], "scope": [11.50, 0.00, -0.55], "leaf": [11.35, 0.00, -1.90],
		"tea": [9.20, 0.00, 0.60], "bike": [15.30, 0.00, -1.70], "chair": [6.35, 0.00, -0.95, -0.40], "shelf": [1.10, 3.05, -2.60], "lamp": [2.60, 0.00, -1.70], "board": [9.45, 1.60, -2.56], "guitar": [6.35, 0.00, -2.35],
		"huqin": [6.55, 1.35, -2.55], "stand": [3.95, 0.00, -0.60], "mic": [7.10, 0.00, -0.55], "easel": [2.05, 0.00, -0.60, 0.30], "shoes": [1.90, 0.00, 0.55], "ball": [4.00, 0.00, 0.62], "racket": [2.00, 3.10, -2.55],
		"weights": [4.60, 0.00, 0.66], "plants": [3.00, 0.00, 0.62], "chess": [7.60, 0.00, 0.62], "bed": [0.95, 0.52, -1.50], "bear": [0.90, 0.75, -1.15], "seat": [9.10, 0.00, -0.70, 0.30], "rug": [5.60, 0.00, 0.10],
		"lights": [0.40, 3.45, -2.55, 0.00, 10.60], "tank": [10.50, 0.00, -1.95], "cat": [6.50, 0.00, 0.60], "dog": [5.45, 0.00, 0.66], "tall": [9.15, 0.00, -2.38], "bird": [6.50, 3.35, -2.20], "fan": [4.75, 0.00, -0.35], "aircon": [3.15, 3.35, -2.56], "chime": [8.00, 3.25, -2.30],
		"audio": [9.35, 0.77, -2.20], "stove": [9.95, 0.77, -2.20]},
	"compound": {"w": 46.0, "folk": [9.50, 2.88, -2.80, 4, 0.32], "rows": [[4.75, 2.68, -2.80, 5, 0.42], [0.30, 2.55, -2.80, 5, 0.42]],
		"hang": [[0.65, 1.95, -2.74, 0.62], [1.60, 2.00, -2.74, 0.75], [2.30, 1.95, -2.74, 0.42], [6.82, 2.00, -2.74, 0.48], [7.40, 1.75, -2.74, 0.50]],
		"books": [5.60, 0.00, -2.78], "sofa": [8.10, 0.00, -1.90], "rack": [14.30, 0.00, -2.20], "piano": [9.75, 0.00, -1.90], "screen": [3.30, 0.00, -1.35], "scope": [9.90, 0.00, -0.60], "leaf": [6.85, 0.00, -1.90],
		"tea": [11.00, 0.00, 0.60], "bike": [13.30, 0.00, -1.90], "chair": [6.55, 0.00, -1.40, -0.40], "shelf": [1.30, 1.42, -2.78], "lamp": [2.45, 0.00, -0.90], "board": [11.30, 2.75, -2.76], "guitar": [4.72, 0.00, -2.45],
		"huqin": [7.30, 1.30, -2.74], "stand": [4.65, 0.00, -0.90], "mic": [9.30, 0.00, -0.50], "easel": [6.50, 0.00, -0.60, 0.30], "shoes": [4.00, 0.00, 0.55], "ball": [5.70, 0.00, 0.62], "racket": [6.50, 1.55, -2.74],
		"weights": [6.30, 0.00, 0.66], "plants": [4.90, 0.00, 0.62], "chess": [9.50, 0.00, 0.62], "bed": [1.10, 0.62, -1.60], "bear": [0.60, 0.70, -1.40], "seat": [9.30, 0.00, -0.70, 0.30], "rug": [5.00, 0.00, 0.10],
		"lights": [0.30, 3.25, -2.74, 0.00, 11.40], "tank": [2.40, 0.00, -2.30], "cat": [10.20, 0.00, 0.60], "dog": [7.70, 0.00, 0.60], "tall": [10.90, 0.00, -2.55], "bird": [10.20, 2.62, -2.40], "fan": [5.35, 0.00, -0.80], "aircon": [3.20, 2.98, -2.76], "chime": [9.00, 2.62, -2.50]},
	"villa": {"w": 51.0, "folk": [1.15, 3.36, -3.30, 6, 0.36], "rows": [[10.25, 3.20, -3.30, 5, 0.42], [3.35, 2.65, -3.30, 2, 0.36], [3.35, 1.95, -3.30, 2, 0.36]],
		"hang": [[11.35, 2.35, -3.18, 1.30], [13.20, 2.55, -3.22, 0.66], [14.00, 3.00, -3.22, 0.66], [14.80, 3.45, -3.22, 0.62], [12.65, 2.50, -3.22, 0.46]],
		"books": [5.60, 0.00, -3.28], "sofa": [13.70, 0.00, -1.95], "rack": [17.40, 0.00, -2.00], "piano": [9.00, 0.00, -2.00], "screen": [3.90, 0.00, -1.00], "scope": [10.00, 0.00, -1.70], "leaf": [12.95, 0.00, -1.10],
		"tea": [13.40, 0.00, 0.60], "bike": [18.60, 0.00, -1.40], "chair": [6.30, 0.00, -0.70, -0.50], "shelf": [12.70, 1.60, -3.28], "lamp": [7.35, 0.00, -2.20], "board": [13.00, 1.55, -3.24], "guitar": [10.20, 0.00, -2.70],
		"huqin": [12.75, 1.30, -3.22], "stand": [7.55, 0.00, -0.55], "mic": [10.15, 0.00, -0.50], "easel": [9.20, 0.00, -0.55, 0.30], "shoes": [4.30, 0.00, 0.50], "ball": [6.20, 0.00, 0.62], "racket": [12.65, 1.75, -3.22],
		"weights": [6.80, 0.00, 0.66], "plants": [5.20, 0.00, 0.62], "chess": [9.40, 0.00, 0.62], "bed": [1.90, 0.75, -1.90], "bear": [1.10, 0.85, -1.70], "seat": [13.60, 0.00, -1.00, -0.30], "rug": [7.80, 0.00, 0.10],
		"lights": [0.40, 4.05, -3.22, 0.00, 15.00], "tank": [13.00, 0.00, -2.50], "cat": [8.20, 0.00, 0.60], "dog": [10.70, 0.00, 0.60], "tall": [7.25, 0.00, -2.95], "bird": [9.90, 3.40, -2.60], "fan": [6.75, 0.00, -0.65], "aircon": [12.90, 3.75, -3.26], "chime": [8.60, 3.30, -2.90],
		"stove": [12.40, 0.82, -1.30]},
	"nook": {"w": 25.6, "folk": [6.60, 1.95, -2.40, 4, 0.26], "rows": [[0.35, 2.24, -2.40, 5, 0.42], [5.10, 2.38, -2.40, 3, 0.42]],
		"hang": [[0.85, 1.45, -2.36, 0.50], [1.50, 1.45, -2.36, 0.44], [2.12, 1.45, -2.36, 0.44], [5.22, 2.12, -2.36, 0.36], [7.15, 1.35, -2.36, 0.42]],
		"chair": [4.40, 0.00, -1.20, -0.20], "shelf": [3.95, 2.62, -2.38], "lamp": [2.72, 0.00, -1.20], "board": [6.35, 1.42, -2.37], "guitar": [4.95, 0.00, -2.20], "huqin": [7.88, 1.20, -2.35], "stand": [2.95, 0.00, -0.70],
		"mic": [7.70, 0.00, -0.30], "easel": [7.30, 0.00, -0.75, -0.35], "shoes": [2.70, 0.00, 0.55], "ball": [3.30, 0.00, 0.62], "racket": [7.70, 1.75, -2.36], "weights": [3.90, 0.00, 0.68], "plants": [5.90, 0.00, 0.62],
		"chess": [4.75, 0.00, 0.62], "bed": [1.60, 0.74, -1.70], "bear": [0.70, 0.80, -1.50], "seat": [5.00, 0.00, -0.65, 0.35], "rug": [3.90, 0.00, 0.10], "lights": [0.50, 2.70, -2.36, 0.00, 6.60], "tank": [7.55, 0.00, -2.00],
		"cat": [6.95, 0.00, 0.60], "dog": [7.85, 0.00, 0.60], "bird": [4.85, 2.75, -1.20], "fan": [2.45, 0.00, -0.60], "aircon": [7.05, 2.45, -2.36], "chime": [4.30, 2.62, -1.90], "audio": [3.50, 0.79, -2.05], "stove": [6.20, 0.79, -1.60]},
	"newhome": {"w": 28.0, "solo": true, "folk": [0.80, 1.30, -2.70, 6, 0.30], "rows": [[6.55, 2.85, -2.70, 5, 0.42], [3.75, 2.95, -2.70, 5, 0.42]],
		"hang": [[1.20, 2.05, -2.62, 0.72], [1.95, 2.05, -2.62, 0.62], [2.60, 2.05, -2.62, 0.42], [1.20, 2.75, -2.62, 0.55], [1.90, 2.75, -2.62, 0.50]],
		"books": [8.90, 0.00, -2.68], "sofa": [6.50, 0.00, -0.98], "rack": [10.90, 0.00, -2.20], "piano": [9.00, 0.00, -1.60], "screen": [3.35, 0.00, -0.95], "scope": [11.60, 0.00, -0.90], "leaf": [9.80, 0.00, -0.90],
		"tea": [5.90, 0.00, 0.62], "bike": [11.30, 0.00, -0.40], "chair": [6.50, 0.00, -1.10, 0.50], "shelf": [1.60, 3.10, -2.68], "lamp": [4.35, 0.00, -1.25], "board": [9.30, 3.10, -2.66], "guitar": [6.50, 0.00, -2.40],
		"huqin": [8.25, 1.35, -2.64], "stand": [5.95, 0.00, -0.65], "mic": [8.62, 0.00, -0.45], "easel": [7.70, 0.00, -0.70, -0.20], "shoes": [3.50, 0.00, 0.55], "ball": [4.30, 0.00, 0.62], "racket": [9.60, 2.20, -2.64],
		"weights": [4.90, 0.00, 0.66], "plants": [2.80, 0.00, 0.62], "chess": [7.90, 0.00, 0.62], "bed": [1.75, 0.72, -1.50], "bear": [1.00, 0.82, -1.90], "seat": [6.40, 0.00, -0.75, 0.30], "rug": [5.20, 0.00, 0.10],
		"lights": [0.30, 3.45, -2.64, 0.00, 9.40], "tank": [8.35, 0.00, -2.20], "cat": [6.90, 0.00, 0.60], "dog": [8.95, 0.00, 0.60], "tall": [3.00, 0.00, -2.40], "bird": [10.60, 3.30, -1.20], "fan": [2.05, 0.00, -0.50], "aircon": [8.00, 3.50, -2.66], "chime": [11.40, 3.20, -1.60]},
	"rental": {"w": 19.2, "solo": true, "folk": [1.35, 2.86, -2.65, 6, 0.32], "rows": [[6.10, 2.05, -2.65, 5, 0.42], [3.95, 2.72, -2.65, 5, 0.42]],
		"hang": [[2.00, 2.05, -2.60, 0.62], [3.05, 2.02, -2.60, 0.66], [1.20, 2.15, -2.60, 0.46], [7.00, 1.60, -2.60, 0.46], [6.40, 1.60, -2.60, 0.40]],
		"chair": [7.95, 0.00, -1.15, -0.40], "shelf": [8.95, 2.50, -2.63], "lamp": [0.30, 0.00, -0.70], "board": [9.05, 2.10, -2.62], "guitar": [5.95, 0.00, -2.40], "huqin": [8.95, 1.15, -2.60], "stand": [3.85, 0.00, -0.85],
		"mic": [9.30, 0.00, -0.40], "easel": [5.75, 0.00, -0.65, 0.30], "shoes": [1.60, 0.00, 0.50], "ball": [3.60, 0.00, 0.62], "racket": [7.75, 1.60, -2.62], "weights": [5.30, 0.00, 0.66], "plants": [2.60, 0.00, 0.62],
		"chess": [7.10, 0.00, 0.62], "bed": [2.60, 0.62, -1.60], "bear": [1.60, 0.66, -1.50], "seat": [8.40, 0.00, -0.70, -0.35], "rug": [4.60, 0.00, 0.10], "lights": [4.00, 3.30, -2.60, 0.00, 5.40], "tank": [8.50, 0.00, -1.80],
		"cat": [6.20, 0.00, 0.60], "dog": [8.10, 0.00, 0.60], "bird": [6.00, 3.50, -1.20], "fan": [3.30, 0.00, -0.55], "aircon": [9.00, 2.90, -2.62], "chime": [5.00, 2.70, -2.45]},
}


## 画过的那张画长什么样：func(work) -> Texture2D。存画的在 pursuit/ 那边，由 parts/home.gd 递进来；没有就画色块
static var picture := Callable()

var s: Node3D        ## set3d
var root: Node3D
var o := Vector3.ZERO
var k := 1.0
var yaw := 0.0


# ---------------------------------------------------------------- 摆

## part 是 WORLD.part_home；me 是手机前这个人；fresh 是刚搬进来的那样，从上头落下来；main 拿来找作品（main.life.works）和画好的画
static func put(set3d: Node3D, id: String, part: Dictionary, me: String, main: Node, season: String, fresh := "") -> void:
	if set3d == null or not AT.has(id):
		return
	var homes: Array = []   # [哪一边, 摆什么, 挂什么]
	for r: String in ["qing", "mei"]:
		var v: Dictionary = part.get(r, {})
		if str(v.get("at", "")) != id or (bool(AT[id].get("solo", false)) and r != me and str((part.get(me, {}) as Dictionary).get("at", "")) == id):
			continue
		if part.get("shared", false) and r != "qing":   # 住在一块儿：东西服务器已经合好了，摆一回，作品两个人的都挂
			homes[0][2] = homes[0][2] + v.get("hang", [])
			continue
		homes.append([str(v.get("side", r)), v.get("put", []), v.get("hang", [])])
	var key := "%s %s" % [homes, season]
	if set3d.get_meta("nest", "") == key:
		return
	set3d.set_meta("nest", key)
	var old := set3d.get_node_or_null("nest")
	if old != null:
		set3d.remove_child(old)
		old.queue_free()
	var root3 := Node3D.new()
	root3.name = "nest"
	set3d.add_child(root3)
	var works := {}
	if main != null and "life" in main and main.life.get("works") is Array:
		for w: Dictionary in main.life.works:
			works[int(w.id)] = w
	for h: Array in homes:
		var one = new()
		one.s = set3d
		one.root = root3
		one._home(AT[id], h[0], h[1], h[2], works, main, fresh)


## 门上的春联换成自己写的：各家最近写的那一副，一人半副的两家都贴。没写过的还是原来那副
static func couplets(set3d: Node3D, main: Node) -> void:
	if set3d == null or not set3d.has_method("paste") or main == null or not "life" in main or not main.life.get("works") is Array:
		return
	var last := {}
	for w: Dictionary in main.life.works:
		if Ink.on_door(w):
			for r: String in (["qing", "mei"] if Ink.is_pair(w) else [str(w.get("by", ""))]):
				last[r] = w
	for r: String in last:
		var bits := Ink.text_of(main.content, last[r]).split("|")
		var kai: Font = load(Ink.FACES % "kai")
		var down: Font = load(Ink.FACES % "xing") if Ink.is_pair(last[r]) else kai
		if Ink.is_swapped(last[r]) and bits.size() == 3:
			bits = PackedStringArray([bits[1], bits[0], bits[2]])
		set3d.paste(r, bits, [kai, down, kai])


## 一块架子占哪几个位子：这处家里 slot 摆在哪。没写的给空的
static func spot(at: Dictionary, slot: String) -> Array:
	if slot.begins_with("folk"):   # 街坊给的自己有一块架子，先来的在左边（_home 里挪）
		var f: Array = at.get("folk", [])
		return [] if f.is_empty() else [float(f[0]) + float(f[4]) * 0.5, float(f[1]) + 0.03, float(f[2]) + 0.14]
	var i := SMALL.find(slot)
	if i < 0 or at.has(slot):
		return at.get(slot, [])
	for r: Array in at.rows:
		if i < int(r[3]):
			return [float(r[0]) + float(r[4]) * (0.5 + i), float(r[1]) + 0.03, float(r[2]) + 0.14]
		i -= int(r[3])
	return []


func _home(at: Dictionary, side: String, put_ids: Array, hang: Array, works: Dictionary, main: Node, fresh := "") -> void:
	var flip: bool = side == "mei" and not bool(at.get("solo", false))
	s._begin()
	var slots := {}
	var defs := {}
	if main != null and "content" in main:
		for d: Dictionary in main.content.get("nest", {}).get("items", []):
			defs[str(d.id)] = d
	if fresh in put_ids:   # 刚搬进来的最后摆，单独一批，好让它自己落下来
		put_ids = put_ids.filter(func(v: String) -> bool: return v != fresh) + [fresh]
	var gifts := put_ids.filter(func(v: String) -> bool: return defs.has(v) and defs[v].has("folk"))
	gifts = gifts.slice(maxi(0, gifts.size() - int(at.folk[3])))   # 架子就这么长，摆得下几样是几样
	for id: String in put_ids:
		if not defs.has(id) or not has_method("_" + id):
			continue
		if id == fresh:
			s._commit(root, true)
			s._begin()
		var slot := str(defs[id].slot)
		var p := spot(at, slot)
		if PLACE.has(id):
			p = at.get(PLACE[id], [])
		if p.is_empty() or (defs[id].has("folk") and not id in gifts):
			continue
		if id in gifts:
			p[0] += float(at.folk[4]) * gifts.find(id)
		slots[slot] = not PLACE.has(id)
		o = Vector3(float(at.w) - float(p[0]) if flip else float(p[0]), p[1], p[2])
		yaw = float(p[3]) * (-1.0 if flip else 1.0) if p.size() > 3 else 0.0
		k = float(p[4]) if p.size() > 4 and slot != "lights" else 1.0
		if slot == "lights":
			call("_" + id, float(p[4]) * (-1.0 if flip else 1.0))
		else:
			call("_" + id)
		if id == fresh:
			var node := Node3D.new()
			node.name = "fresh"
			root.add_child(node)
			s._commit(node, true)
			s._begin()
			if node.is_inside_tree():
				node.position.y = 0.9
				node.create_tween().tween_property(node, "position:y", 0.0, 0.62).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(0.35)
	var n := 0
	if not gifts.is_empty():     # 有几样，板子就多长
		_plank(at, flip, at.folk, maxf(3.0, gifts.size()) * float(at.folk[4]))
	for r: Array in at.rows:     # 架板：这一块上头摆了东西才钉
		var on := false
		for i in int(r[3]):
			on = on or (n + i < SMALL.size() and slots.get(SMALL[n + i], false) and not at.has(SMALL[n + i]))
		n += int(r[3])
		if on:
			_plank(at, flip, r, float(r[3]) * float(r[4]))
	for i in mini(hang.size(), (at.hang as Array).size()):
		var h: Array = at.hang[i]
		if works.has(int(hang[i])):
			o = Vector3(float(at.w) - float(h[0]) if flip else float(h[0]), h[1], h[2])
			yaw = 0.0
			k = float(h[3])
			_work(works[int(hang[i])], main)
	s._commit(root, true)


## 钉一块架板：r 是 [左头 x, 高, 墙面 z, …]，w 多长
func _plank(at: Dictionary, flip: bool, r: Array, w: float) -> void:
	var x := float(r[0]) + w * 0.5
	o = Vector3(float(at.w) - x if flip else x, r[1], r[2])
	yaw = 0.0
	k = 1.0
	bx(0, 0.0, 0.14, w, 0.035, 0.28, WOOD)
	for e in [-0.4, 0.4]:
		bx(w * e, -0.09, 0.06, 0.03, 0.14, 0.1, WOOD_D)


# ---------------------------------------------------------------- 画法：都从 o 量起，跟着 yaw 转、照 k 放大

func at3(v: Vector3) -> Vector3:
	return o + Basis(Vector3.UP, yaw) * (v * k)


## 盒子：正中 (x, y, z)，宽高深
func bx(x: float, y: float, z: float, w: float, h: float, d: float, col: Color, turn := 0.0, pitch := 0.0, key := "goods") -> void:
	s.bc(key, at3(Vector3(x, y, z)), Vector3(w, h, d) * k, yaw + turn, pitch, col)


## 圆柱：底面正中 (x, y, z)，底半径、顶半径、高
func cy(x: float, y: float, z: float, r0: float, r1: float, h: float, col: Color, seg := 14, key := "goods") -> void:
	s.cyl(key, at3(Vector3(x, y, z)), r0 * k, r1 * k, h * k, seg, col)


## 杆：从 a 到 b
func rod(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	line([a, b], r, col)


func line(pts: Array, r: float, col: Color, seg := 6, key := "goods") -> void:
	var p := PackedVector3Array()
	for v: Vector3 in pts:
		p.append(at3(v))
	Kit.tube_into(s._tool(key), p, r * k, seg, -1.0, col)
	if r * k > 0.01:
		Kit.tube_into(s._hull_tool(), p, r * k + 0.009, seg)


## 圆的：正中、半径
func orb(c: Vector3, r: Vector3, col: Color, seg := 14, rings := 8, key := "goods") -> void:
	for i in rings:
		var a := -PI * 0.5 + PI * i / rings
		var b := -PI * 0.5 + PI * (i + 1) / rings
		_ring(s._tool(key), c, r, a, b, seg, col, 0.0)
		_ring(s._hull_tool(), c, r, a, b, seg, Color.WHITE, 0.011)


## 圆饼：正中、半径、多厚，正面朝 dir（默认朝人）
func disc(c: Vector3, r: float, d: float, col: Color, dir := Vector3.BACK, seg := 20) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	for pass_i in 2:
		var g := 0.0 if pass_i == 0 else 0.010 / k
		var st: SurfaceTool = s._tool("goods") if pass_i == 0 else s._hull_tool()
		for i in seg:
			var a := side * cos(TAU * i / seg) + up * sin(TAU * i / seg)
			var b := side * cos(TAU * (i + 1) / seg) + up * sin(TAU * (i + 1) / seg)
			var f := c + dir * (d * 0.5 + g)
			var q := c - dir * (d * 0.5 + g)
			var tris := [[f, f + a * (r + g), f + b * (r + g), dir], [q, q + b * (r + g), q + a * (r + g), -dir],
				[f + a * (r + g), q + a * (r + g), q + b * (r + g), (a + b).normalized()], [f + a * (r + g), q + b * (r + g), f + b * (r + g), (a + b).normalized()]]
			for t: Array in tris:
				var n: Vector3 = t[3]
				var p0: Vector3 = t[0]
				var out: bool = ((t[1] as Vector3) - p0).cross((t[2] as Vector3) - p0).dot(n) < 0.0   # 引擎认顺时针是正面
				for v: Vector3 in ([t[0], t[1], t[2]] if out else [t[0], t[2], t[1]]):
					st.set_color(col)
					st.set_normal(Basis(Vector3.UP, yaw) * n)
					st.set_uv(Vector2.ZERO)
					st.add_vertex(at3(v))


func _ring(st: SurfaceTool, c: Vector3, r: Vector3, a: float, b: float, seg: int, col: Color, grow: float) -> void:
	var g := r * k + Vector3.ONE * grow
	for j in seg:
		var q := []
		for e: Array in [[a, j], [a, j + 1], [b, j + 1], [a, j], [b, j + 1], [b, j]]:
			var t := TAU * float(e[1]) / seg
			var n := Vector3(cos(e[0]) * cos(t), sin(e[0]), cos(e[0]) * sin(t))
			q.append([at3(c) + Basis(Vector3.UP, yaw) * (n * g), Basis(Vector3.UP, yaw) * n])
		for i in 6:
			st.set_color(col)
			st.set_normal(q[i][1])
			st.set_uv(Vector2.ZERO)
			st.add_vertex(q[i][0])


func prop(n: String, x := 0.0, y := 0.0, z := 0.0, turn := 0.0, size := 1.0) -> void:
	s.prop(n, at3(Vector3(x, y, z)), yaw + turn, size * k)


func text(t: String, x: float, y: float, z: float, px: float, col: Color) -> void:
	var l: Label3D = s._label(t, at3(Vector3(x, y, z)), px * k, col)
	l.rotation.y = yaw
	s.remove_child(l)
	root.add_child(l)


# ---------------------------------------------------------------- 房子（只给小图用，屋里不摆）

## 一排排窗：正面朝人
func _panes(x: float, y: float, z: float, nx: int, ny: int, dx: float, dy: float, w: float, h: float, col: Color) -> void:
	for i in nx:
		for j in ny:
			bx(x + (i - (nx - 1) * 0.5) * dx, y + j * dy, z, w, h, 0.04, col if (i * 3 + j * 5) % 4 != 0 else Color("#f6cf73"))


func _tree(x: float, z: float, h: float) -> void:
	rod(Vector3(x, 0.1, z), Vector3(x, h * 0.55, z), 0.05, WOOD)
	orb(Vector3(x, h * 0.75, z), Vector3(0.32, 0.36, 0.32) * h, LEAF, 10, 6)
	orb(Vector3(x + 0.16 * h, h * 0.58, z + 0.05), Vector3(0.2, 0.2, 0.2) * h, LEAF.lightened(0.12), 9, 5)


func _housefloor() -> void:
	bx(0, 0.05, 0, 3.4, 0.10, 2.0, Color("#b9b2a2"))
	bx(0, 1.35, 0, 2.9, 2.5, 1.3, Color("#c98d64"))
	for j in 3:
		bx(0, 0.92 + j * 0.80, 0.70, 3.0, 0.07, 0.16, CREAM)
	_panes(0, 0.55, 0.66, 5, 3, 0.55, 0.80, 0.30, 0.40, Color("#5b8a90"))
	bx(0, 0.36, 0.70, 0.36, 0.60, 0.08, TEAL.darkened(0.2))
	bx(0, 2.66, 0, 3.1, 0.14, 1.5, Color("#8f5b48"))
	for x in [-0.9, 0.9]:
		bx(x, 2.86, -0.1, 0.24, 0.32, 0.24, Color("#a86a50"))
	bx(0.55, 1.55, 0.76, 0.34, 0.40, 0.08, PLUM.lightened(0.1))   # 三楼晒着的被
	_tree(-1.45, 0.75, 1.2)


func _houseflat() -> void:
	bx(0, 0.05, 0, 3.0, 0.10, 2.0, Color("#aab2ae"))
	bx(-0.35, 2.0, 0, 1.5, 3.8, 1.2, CREAM)
	bx(0.75, 1.55, -0.05, 0.9, 2.9, 1.0, TEAL.lightened(0.25))
	_panes(-0.55, 0.62, 0.61, 2, 6, 0.42, 0.58, 0.28, 0.34, Color("#5d8fa6"))
	for j in 6:
		bx(0.16, 0.50 + j * 0.58, 0.72, 0.42, 0.18, 0.26, Color("#dcd3bf"))
	_panes(0.80, 0.60, 0.46, 2, 4, 0.38, 0.62, 0.24, 0.36, Color("#3f7280"))
	bx(-0.35, 3.96, 0, 1.6, 0.12, 1.3, TEAL.darkened(0.15))
	bx(-0.35, 4.16, -0.1, 0.5, 0.30, 0.5, CREAM.darkened(0.12))
	_tree(1.25, 0.75, 1.1)
	_tree(-1.30, 0.80, 0.9)


func _housecourt() -> void:
	bx(0, 0.05, 0.2, 4.0, 0.10, 3.0, Color("#b9ad93"))
	bx(-0.1, 1.05, -0.5, 3.2, 1.9, 1.0, Color("#b3553f"))
	_panes(-0.1, 0.62, 0.02, 6, 2, 0.50, 0.85, 0.28, 0.42, Color("#4f7a86"))
	bx(-0.1, 2.06, -0.5, 3.5, 0.12, 1.3, Color("#6d4638"))
	bx(-0.1, 2.22, -0.5, 2.6, 0.22, 0.7, Color("#7d5242"))
	for x in [-1.35, 1.35]:   # 围墙，当中是大门
		bx(x, 0.36, 1.45, 1.2, 0.55, 0.12, Color("#c9694c"))
		bx(x, 0.67, 1.45, 1.26, 0.08, 0.18, CREAM)
	for x in [-0.62, 0.62]:
		bx(x, 0.56, 1.45, 0.24, 0.95, 0.24, CREAM)
		orb(Vector3(x, 1.13, 1.45), Vector3.ONE * 0.12, PLUM, 10, 6)
	_tree(-1.35, 0.65, 1.7)
	_tree(1.45, 0.60, 1.4)


func _housevilla() -> void:
	bx(0, 0.05, 0.2, 4.2, 0.10, 2.8, Color("#8fa66a"))
	bx(-0.2, 1.10, -0.2, 2.7, 2.0, 1.3, CREAM)
	bx(1.15, 1.40, 0.05, 0.95, 2.6, 1.2, CREAM.lightened(0.15))
	_panes(-0.55, 0.62, 0.47, 3, 2, 0.58, 0.95, 0.32, 0.52, Color("#4f7a86"))
	_panes(1.15, 0.75, 0.67, 1, 2, 0.5, 1.05, 0.46, 0.62, Color("#5d8fa6"))
	for sgn in [-1.0, 1.0]:   # 坡屋顶
		bx(-0.2, 2.40, -0.2 + 0.42 * sgn, 3.0, 0.10, 1.05, PLUM.darkened(0.25), 0.0, 0.62 * sgn)
		bx(1.15, 3.02, 0.05 + 0.36 * sgn, 1.15, 0.10, 0.95, PLUM.darkened(0.15), 0.0, 0.68 * sgn)
	bx(-1.05, 2.75, -0.35, 0.26, 0.75, 0.26, Color("#a86a50"))
	for x in [-0.35, 0.40]:   # 门廊
		cy(x, 0.1, 0.95, 0.055, 0.055, 0.95, CREAM.lightened(0.3), 10)
	bx(0.02, 1.10, 0.80, 1.05, 0.10, 0.60, PLUM.darkened(0.2))
	bx(0.02, 0.50, 0.48, 0.42, 0.80, 0.06, WOOD_D)
	for i in 4:
		bx(0.02, 0.06, 1.15 + i * 0.16, 0.5, 0.06, 0.10, Color("#d8cfba"))
	_tree(-1.65, 0.55, 1.5)
	orb(Vector3(-0.95, 0.25, 0.75), Vector3(0.3, 0.2, 0.2), LEAF, 9, 5)
	orb(Vector3(1.75, 0.25, 0.95), Vector3(0.25, 0.2, 0.2), LEAF.darkened(0.1), 9, 5)


# ---------------------------------------------------------------- 念书看书

func _legs4(w: float, d: float, h: float, t: float, col: Color) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			bx(x * (w - t) * 0.5, h * 0.5, z * (d - t) * 0.5, t, h, t, col)


func _chairsoft() -> void:
	_legs4(0.46, 0.44, 0.50, 0.05, WOOD_L)
	bx(0, 0.52, 0, 0.50, 0.05, 0.48, WOOD_L)
	bx(0, 0.58, 0.01, 0.46, 0.08, 0.44, PLUM.lightened(0.15))
	for x in [-0.21, 0.21]:
		bx(x, 0.86, -0.21, 0.05, 0.68, 0.05, WOOD_L)
	for y in [0.86, 1.12]:
		bx(0, y, -0.21, 0.42, 0.13, 0.035, WOOD_L.lightened(0.1))
	for x in [-0.2, 0.2]:   # 垫子绑的带子
		bx(x, 0.50, 0.21, 0.04, 0.10, 0.03, PLUM)


func _chairgood() -> void:
	for i in 5:
		var a := TAU * i / 5.0
		rod(Vector3(0, 0.12, 0), Vector3(cos(a) * 0.34, 0.07, sin(a) * 0.34), 0.026, DARK)
		orb(Vector3(cos(a) * 0.34, 0.045, sin(a) * 0.34), Vector3.ONE * 0.045, DARK, 8, 5)
	cy(0, 0.1, 0, 0.035, 0.035, 0.42, STEEL)
	bx(0, 0.56, 0, 0.58, 0.11, 0.54, TEAL.darkened(0.15))
	bx(0, 1.12, -0.27, 0.54, 0.80, 0.09, TEAL.darkened(0.1), 0.0, -0.1)
	bx(0, 0.92, -0.20, 0.42, 0.16, 0.05, TEAL.lightened(0.15), 0.0, -0.1)
	bx(0, 1.62, -0.34, 0.34, 0.16, 0.08, TEAL.darkened(0.25), 0.0, -0.1)
	for x in [-0.33, 0.33]:
		bx(x, 0.70, -0.04, 0.05, 0.24, 0.06, DARK)
		bx(x, 0.83, 0.02, 0.08, 0.04, 0.34, DARK)


const SPINES := ["#a8493f", "#c98a3c", "#d9c79a", "#5f7f64", "#46688c", "#7a4f6f", "#2e8b7a", "#b7653f", "#8a8f6a"]

## 一排书：从左头 x 往右 w 宽
func _chairboss() -> void:
	var c := Color("#6a3527")
	for i in 5:
		var a := TAU * i / 5.0
		rod(Vector3(0, 0.12, 0), Vector3(cos(a) * 0.36, 0.06, sin(a) * 0.36), 0.032, WOOD_D)
		orb(Vector3(cos(a) * 0.36, 0.045, sin(a) * 0.36), Vector3.ONE * 0.045, GOLD.darkened(0.2), 8, 5)
	cy(0, 0.1, 0, 0.045, 0.045, 0.36, GOLD.darkened(0.25))
	bx(0, 0.54, 0.02, 0.70, 0.17, 0.62, c)
	bx(0, 1.10, -0.27, 0.70, 1.00, 0.16, c.darkened(0.08), 0.0, -0.1)
	for j in 3:      # 靠背上一颗颗铜钉似的扣子
		for i in 3:
			orb(Vector3(-0.19 + i * 0.19, 0.88 + j * 0.24, -0.155 - j * 0.024), Vector3(0.022, 0.022, 0.012), c.darkened(0.4), 8, 4)
	for x in [-0.36, 0.36]:
		bx(x, 0.74, 0.0, 0.13, 0.13, 0.56, c.lightened(0.06))
		disc(Vector3(x, 0.74, 0.29), 0.075, 0.05, c.lightened(0.1), Vector3.BACK, 14)
		bx(x, 1.38, -0.24, 0.09, 0.42, 0.20, c.lightened(0.04), 0.0, -0.1)


func _books(x: float, y: float, z: float, w: float, h: float, from := 0) -> void:
	var i := from
	var at := x
	while at < x + w - 0.03:
		var t := 0.045 + 0.012 * (i * 7 % 4)
		var tall := h * (0.78 + 0.055 * (i * 5 % 5))
		bx(at + t * 0.5, y + tall * 0.5, z, t * 0.94, tall, 0.17, Color(SPINES[i % SPINES.size()]))
		at += t + (0.05 if i % 9 == 8 else 0.0)
		i += 1


func _shelfbox() -> void:
	bx(0, 0.0, 0.12, 1.10, 0.035, 0.24, WOOD_L)
	for x in [-0.42, 0.42]:
		bx(x, -0.08, 0.06, 0.03, 0.13, 0.1, WOOD)
	_books(-0.52, 0.02, 0.12, 0.72, 0.28)
	bx(0.30, 0.10, 0.12, 0.05, 0.27, 0.17, Color(SPINES[4]), 0.0, 0.0)
	bx(0.44, 0.045, 0.12, 0.17, 0.05, 0.2, Color(SPINES[0]))
	bx(0.43, 0.095, 0.12, 0.15, 0.045, 0.18, Color(SPINES[2]))


func _shelfwall() -> void:
	var w := 2.3
	var h := 2.95
	bx(0, h * 0.5, 0.02, w, h, 0.03, WOOD_D)
	for i in 4:
		bx(-w * 0.5 + w / 3.0 * i, h * 0.5, 0.17, 0.05, h, 0.32, WOOD)
	for j in 8:
		bx(0, 0.08 + j * 0.40, 0.17, w, 0.045, 0.32, WOOD)
		if j == 7:
			break
		for i in 3:
			var x := -w * 0.5 + w / 3.0 * i + 0.05
			if (i + j) % 7 == 5:
				_books(x, 0.10 + j * 0.40, 0.18, 0.34, 0.32, i * 5 + j * 3)
				orb(Vector3(x + 0.50, 0.21 + j * 0.40, 0.2), Vector3(0.09, 0.11, 0.09), PLUM if j % 2 else TEAL)
			else:
				_books(x, 0.10 + j * 0.40, 0.18, 0.66, 0.32, i * 5 + j * 3)
	bx(0, h + 0.04, 0.18, w + 0.1, 0.08, 0.38, WOOD_D)


func _lampfloor() -> void:
	prop("floor_lamp", 0, 0, 0, 0.0, 1.15)


func _lampglass() -> void:
	cy(0, 0, 0, 0.20, 0.16, 0.04, GOLD.darkened(0.35), 18)
	line([Vector3(0, 0.03, 0), Vector3(0.02, 0.8, 0), Vector3(0, 1.50, 0)], 0.022, GOLD.darkened(0.3))
	for i in 3:      # 灯柱上缠着的铜叶子
		orb(Vector3(0.05 if i % 2 else -0.05, 0.40 + i * 0.32, 0.01), Vector3(0.06, 0.03, 0.02), GOLD.darkened(0.15), 8, 4)
	var cols := [PLUM, GOLD, TEAL, Color("#e08a4a"), Color("#5f86a8"), LEAF]
	for ring in 3:   # 灯罩：三圈一片片的玻璃，夜里自己亮
		var r0 := 0.34 - ring * 0.085
		var r1 := r0 - 0.085
		var y := 1.42 + ring * 0.095
		for i in 12:
			var a := TAU * (i + 0.5 * ring) / 12.0
			var c := Vector3(cos(a) * (r0 + r1) * 0.5, y + 0.05, sin(a) * (r0 + r1) * 0.5)
			orb(c, Vector3(0.075 - ring * 0.012, 0.055, 0.075 - ring * 0.012), cols[(i * (ring + 1) + ring) % cols.size()], 7, 4, "lamp" if i % 3 == 0 else "goods")
	orb(Vector3(0, 1.74, 0), Vector3(0.05, 0.04, 0.05), GOLD.darkened(0.2), 10, 5)
	rod(Vector3(0.10, 1.42, 0.10), Vector3(0.10, 1.16, 0.10), 0.005, GOLD)
	orb(Vector3(0.10, 1.15, 0.10), Vector3.ONE * 0.016, PLUM, 8, 4)


func _board() -> void:
	bx(0, 0, 0.02, 0.86, 0.56, 0.03, WOOD_L)
	bx(0, 0, 0.037, 0.79, 0.49, 0.01, Color("#2f4a40"), 0.0, 0.0, "mark")
	bx(0, -0.28, 0.05, 0.6, 0.02, 0.05, WOOD_L)
	bx(-0.1, -0.26, 0.05, 0.07, 0.018, 0.02, Color.WHITE)
	text("今天的事\n1+1=2", 0, 0.02, 0.05, 0.0021, Color("#f2efe4"))


func _globe() -> void:
	cy(0, 0, 0, 0.09, 0.07, 0.03, WOOD_D)
	cy(0, 0.03, 0, 0.014, 0.014, 0.07, GOLD)
	orb(Vector3(0, 0.23, 0), Vector3.ONE * 0.135, Color("#3f86a8"))
	for p: Array in [[-0.05, 0.27, 0.115, 0.08, 0.07], [0.06, 0.22, 0.11, 0.06, 0.09], [0.0, 0.14, 0.095, 0.07, 0.04]]:
		orb(Vector3(p[0], p[1], p[2]), Vector3(p[3], p[4], 0.03), Color("#b9a24e"), 8, 5)
	var arc := []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		arc.append(Vector3(cos(a) * 0.165, 0.23 + sin(a) * 0.165, 0))
	line(arc, 0.011, GOLD)


func _scope() -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		rod(Vector3(0, 1.12, 0), Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.30), 0.024, WOOD_L)
	orb(Vector3(0, 1.16, 0), Vector3.ONE * 0.07, DARK, 10, 6)
	var d := Vector3(0.74, 0.60, -0.10).normalized()
	var c := Vector3(0.02, 1.28, 0.02)
	line([c - d * 0.55, c + d * 0.62], 0.085, CREAM, 14)
	line([c + d * 0.60, c + d * 0.80], 0.105, TEAL, 14)
	disc(c + d * 0.79, 0.100, 0.02, Color("#5f86a8"), d, 14)
	line([c - d * 0.70, c - d * 0.52], 0.045, DARK, 10)
	disc(c - d * 0.70, 0.045, 0.01, DARK, -d, 10)
	line([c + d * -0.35 + Vector3(-0.05, 0.12, 0), c + d * 0.05 + Vector3(-0.05, 0.12, 0)], 0.024, DARK, 8)


# ---------------------------------------------------------------- 弹琴听歌

func _guitar_on(col: Color, stand: bool) -> void:
	if stand:   # 琴架
		rod(Vector3(-0.16, 0.0, 0.14), Vector3(0, 0.55, -0.03), 0.016, DARK)
		rod(Vector3(0.16, 0.0, 0.14), Vector3(0, 0.55, -0.03), 0.016, DARK)
		rod(Vector3(0, 0.0, -0.16), Vector3(0, 0.75, -0.04), 0.016, DARK)
	var y := 0.12 if stand else 0.02
	var lean := 0.09
	for e: Array in [[0.21, 0.20, 0.17], [0.45, 0.155, 0.14]]:   # 琴身两个圆
		orb(Vector3(0, y + float(e[0]), 0.02 - float(e[0]) * lean), Vector3(e[1], e[2], 0.055), col, 18, 8)
	orb(Vector3(0, y + 0.36, 0.045), Vector3(0.055, 0.055, 0.03), DARK, 12, 6)
	bx(0, y + 0.17, 0.06, 0.16, 0.025, 0.02, DARK)
	bx(0, y + 0.86, -0.045, 0.05, 0.62, 0.035, WOOD_D, 0.0, -lean)
	bx(0, y + 1.22, -0.08, 0.085, 0.16, 0.03, col.darkened(0.45), 0.0, -lean)
	for i in 3:
		for x in [-0.055, 0.055]:
			bx(x, y + 1.17 + i * 0.045, -0.08, 0.03, 0.015, 0.02, STEEL)


func _guitarold() -> void:
	_guitar_on(Color("#c07a3a"), false)
	bx(0.09, 0.14, 0.062, 0.07, 0.05, 0.008, CREAM, 0.0, 0.0, "mark")   # 贴了块胶布


func _guitargood() -> void:
	_guitar_on(Color("#8a3b26"), true)
	orb(Vector3(0.07, 0.40, 0.055), Vector3(0.05, 0.07, 0.012), Color("#e6cf9c"), 10, 5)


func _guitarmade() -> void:
	_guitar_on(Color("#e0a85a"), true)
	for i in 12:     # 音孔边上嵌的一圈贝壳
		var a := TAU * i / 12.0
		orb(Vector3(cos(a) * 0.075, 0.48 + sin(a) * 0.075, 0.062), Vector3(0.012, 0.012, 0.006), CREAM if i % 2 else TEAL, 6, 3)
	bx(0.0, 0.70, 0.022, 0.030, 0.010, 0.012, CREAM)
	for i in 4:
		bx(0.0, 0.80 + i * 0.11, -0.012 - i * 0.0095, 0.014, 0.014, 0.012, CREAM, PI / 4)
	bx(0.05, 0.99, -0.02, 0.05, 0.10, 0.006, PLUM, 0.2, 0.0)   # 拴着的一小条红布


func _erhu() -> void:
	bx(0, 0.95, 0.02, 0.05, 0.03, 0.05, STEEL)
	cy(0, 0.0, 0.07, 0.062, 0.062, 0.15, Color("#6a2a22"), 8)
	bx(0, 0.075, 0.13, 0.085, 0.085, 0.01, Color("#d8cfa8"))
	rod(Vector3(0, 0.12, 0.06), Vector3(0, 0.98, 0.05), 0.013, Color("#6a2a22"))
	for y in [0.80, 0.89]:
		rod(Vector3(-0.02, y, 0.05), Vector3(0.11, y + 0.01, 0.05), 0.012, WOOD_D)
	rod(Vector3(0.10, 0.06, 0.09), Vector3(0.08, 0.80, 0.06), 0.008, WOOD_L)
	rod(Vector3(0.115, 0.08, 0.09), Vector3(0.095, 0.78, 0.06), 0.006, CREAM)


func _piano() -> void:
	var c := Color("#30262a")
	bx(0, 0.62, -0.10, 1.50, 1.24, 0.34, c)
	bx(0, 1.26, -0.08, 1.56, 0.045, 0.42, c.lightened(0.12))
	bx(0, 0.70, 0.17, 1.50, 0.12, 0.30, c)
	bx(0, 0.775, 0.20, 1.36, 0.03, 0.17, CREAM)
	for i in 25:
		if i % 7 != 2 and i % 7 != 6:
			bx(-0.63 + i * 0.052, 0.80, 0.165, 0.024, 0.02, 0.10, DARK)
	for x in [-0.72, 0.72]:
		bx(x, 0.33, 0.26, 0.07, 0.66, 0.07, c.lightened(0.08))
	bx(0, 0.98, 0.085, 0.56, 0.24, 0.02, c.lightened(0.15))
	bx(-0.13, 1.0, 0.11, 0.22, 0.28, 0.01, CREAM, 0.0, -0.12)
	bx(0.11, 1.0, 0.11, 0.22, 0.28, 0.01, CREAM, 0.0, -0.12)
	bx(0, 0.10, 0.10, 0.18, 0.02, 0.10, GOLD)
	bx(0, 0.49, 0.66, 0.62, 0.09, 0.32, PLUM.darkened(0.25))   # 琴凳
	for x in [-0.26, 0.26]:
		for z in [0.55, 0.77]:
			bx(x, 0.22, z, 0.05, 0.45, 0.05, c)
	cy(0.52, 1.28, -0.08, 0.05, 0.07, 0.14, TEAL)
	for i in 3:
		rod(Vector3(0.52, 1.40, -0.08), Vector3(0.44 + i * 0.08, 1.62, -0.06), 0.008, LEAF)
		orb(Vector3(0.44 + i * 0.08, 1.64, -0.06), Vector3.ONE * 0.035, PLUM.lightened(0.1 * i), 8, 5)


func _pianogrand() -> void:
	yaw -= 0.62   # 侧过来一点，看得见掀开的盖子
	var c := Color("#241f26")
	var w := 1.46
	for e: Array in [[-0.60, 0.30], [0.60, 0.30], [0.0, -0.95]]:
		cy(e[0], 0.0, e[1], 0.035, 0.055, 0.64, c.lightened(0.08), 10)
	bx(0, 0.75, 0.12, w, 0.24, 0.62, c)
	bx(-0.13, 0.75, -0.48, w - 0.26, 0.24, 0.62, c)
	bx(-0.33, 0.75, -0.95, w - 0.66, 0.24, 0.40, c)
	bx(0, 0.80, 0.53, w, 0.12, 0.24, c)
	bx(0, 0.872, 0.54, w - 0.14, 0.025, 0.17, CREAM)
	for i in 25:
		if i % 7 != 2 and i % 7 != 6:
			bx(-0.62 + i * 0.052, 0.892, 0.505, 0.024, 0.02, 0.10, DARK)
	bx(0, 0.965, 0.40, w, 0.20, 0.03, c.lightened(0.06))
	bx(-0.10, 0.885, -0.35, w - 0.36, 0.01, 0.98, GOLD.darkened(0.15))   # 里头那块铁板
	for i in 9:
		rod(Vector3(-0.62 + i * 0.12, 0.90, 0.28), Vector3(-0.58 + i * 0.075, 0.90, -1.0 + i * 0.06), 0.004, STEEL)
	# 支起来的盖子：左边一条轴，往上掀
	var lid := []
	for e: Array in [[0.24, 1.40], [-0.10, 1.36], [-0.45, 1.24], [-0.78, 1.05], [-1.04, 0.82]]:
		lid.append(e)
	for e: Array in lid:
		var len_ := float(e[1])
		var mid := Vector3(-0.73, 0.89, e[0]) + Vector3(cos(0.72), sin(0.72), 0) * len_ * 0.5
		rod(mid - Vector3(cos(0.72), sin(0.72), 0) * len_ * 0.5, mid + Vector3(cos(0.72), sin(0.72), 0) * len_ * 0.5, 0.012, c.lightened(0.12))
	for i in lid.size() - 1:
		var a: Array = lid[i]
		var b: Array = lid[i + 1]
		_sheet([Vector3(-0.73, 0.89, a[0]), Vector3(-0.73, 0.89, a[0]) + Vector3(cos(0.72), sin(0.72), 0) * float(a[1]), Vector3(-0.73, 0.89, b[0]) + Vector3(cos(0.72), sin(0.72), 0) * float(b[1]), Vector3(-0.73, 0.89, b[0])], c.lightened(0.05))
	rod(Vector3(0.55, 0.87, -0.10), Vector3(0.16, 1.66, -0.10), 0.012, c.lightened(0.2))
	bx(-0.12, 1.10, 0.34, 0.22, 0.28, 0.01, CREAM, 0.0, -0.2)
	bx(0.12, 1.10, 0.34, 0.22, 0.28, 0.01, CREAM, 0.0, -0.2)
	bx(0, 0.49, 0.98, 0.70, 0.10, 0.32, PLUM.darkened(0.25))   # 琴凳
	for x in [-0.29, 0.29]:
		for z in [0.87, 1.09]:
			bx(x, 0.22, z, 0.05, 0.45, 0.05, c)
	for x in [-0.05, 0.05]:
		bx(x, 0.08, 0.36, 0.05, 0.02, 0.14, GOLD)


## 一片平的，四个角，两面都看得见
func _sheet(q: Array, col: Color) -> void:
	var st: SurfaceTool = s._tool("goods")
	var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized()
	for side: float in [1.0, -1.0]:
		var off := n * 0.008 * side
		for i: int in ([0, 1, 2, 0, 2, 3] if side < 0.0 else [0, 2, 1, 0, 3, 2]):
			st.set_color(col)
			st.set_normal(Basis(Vector3.UP, yaw) * (n * side))
			st.set_uv(Vector2.ZERO)
			st.add_vertex(at3((q[i] as Vector3) + off))


func _stand() -> void:
	for i in 3:
		var a := TAU * i / 3.0 + PI / 6
		rod(Vector3(0, 0.26, 0), Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.24), 0.014, DARK)
	rod(Vector3(0, 0.12, 0), Vector3(0, 1.10, 0), 0.017, DARK)
	bx(0, 1.25, 0.01, 0.52, 0.36, 0.02, DARK, 0.0, -0.25)
	bx(0, 1.08, 0.09, 0.52, 0.02, 0.07, DARK)
	for x in [-0.115, 0.115]:
		bx(x, 1.26, 0.04, 0.22, 0.31, 0.008, CREAM, 0.0, -0.25)
		for i in 4:
			bx(x, 1.36 - i * 0.065, 0.02 + i * 0.016, 0.17, 0.010, 0.012, DARK, 0.0, -0.25, "mark")


func _mic() -> void:
	cy(0, 0, 0, 0.17, 0.15, 0.03, DARK)
	rod(Vector3(0, 0.02, 0), Vector3(0, 1.42, 0), 0.016, STEEL)
	rod(Vector3(0, 1.42, 0), Vector3(0.05, 1.56, 0.08), 0.022, DARK)
	orb(Vector3(0.065, 1.62, 0.105), Vector3(0.055, 0.065, 0.055), STEEL, 12, 7)
	var wire := []
	for i in 9:
		wire.append(Vector3(0.02 + sin(i * 0.9) * 0.10 + i * 0.02, 1.38 - i * 0.170 if i < 8 else 0.015, 0.05 + 0.02 * i))
	line(wire, 0.008, PLUM.darkened(0.2))


func _metro() -> void:
	cy(0, 0, 0, 0.115, 0.045, 0.28, WOOD, 4)
	bx(0, 0.14, 0.066, 0.05, 0.17, 0.02, CREAM, 0.0, -0.2)
	rod(Vector3(0, 0.04, 0.10), Vector3(0.08, 0.27, 0.06), 0.006, STEEL)
	bx(0.055, 0.20, 0.072, 0.03, 0.03, 0.02, GOLD, 0.0, 0.0)


func _cassette() -> void:
	prop("boombox", 0, 0, 0, 0.0, 0.62)


func _record() -> void:
	bx(0, 0.055, 0, 0.42, 0.11, 0.25, WOOD)
	cy(-0.05, 0.11, 0.0, 0.115, 0.115, 0.012, DARK, 22)
	cy(-0.05, 0.122, 0.0, 0.038, 0.038, 0.004, PLUM, 14)
	rod(Vector3(0.13, 0.13, -0.07), Vector3(0.02, 0.135, 0.05), 0.008, STEEL)
	# 喇叭花
	line([Vector3(0.15, 0.11, -0.08), Vector3(0.18, 0.28, -0.10), Vector3(0.08, 0.36, -0.04)], 0.022, GOLD, 8)
	for i in 4:
		var c := Vector3(0.08, 0.36, -0.04).lerp(Vector3(-0.04, 0.44, 0.06), i / 3.0)
		orb(c, Vector3.ONE * (0.03 + 0.030 * i), GOLD.lightened(0.05 * i), 12, 6)
	orb(Vector3(-0.055, 0.45, 0.085), Vector3(0.09, 0.09, 0.07), Color("#6b3f24"), 12, 6)


func _tube() -> void:
	bx(0, 0.045, 0, 0.42, 0.09, 0.24, WOOD)
	bx(0, 0.045, 0.122, 0.36, 0.05, 0.006, GOLD.darkened(0.1))
	for x in [-0.12, 0.0, 0.12]:
		disc(Vector3(x, 0.045, 0.13), 0.018, 0.02, DARK, Vector3.BACK, 10)
	for i in 4:      # 四根胆，灯丝红着
		var x := -0.135 + i * 0.09
		cy(x, 0.09, 0.03, 0.030, 0.030, 0.02, DARK, 10)
		orb(Vector3(x, 0.175, 0.03), Vector3(0.030, 0.070, 0.030), Color("#f3b36a"), 10, 6, "lamp")
		orb(Vector3(x, 0.245, 0.03), Vector3(0.014, 0.012, 0.014), STEEL, 6, 3)
	for x in [-0.12, 0.12]:
		bx(x, 0.17, -0.07, 0.14, 0.16, 0.09, DARK.lightened(0.1))
	for x in [-0.26, 0.26]:   # 一左一右两只小箱子
		bx(x, 0.17, 0, 0.11, 0.34, 0.20, WOOD_D)
		disc(Vector3(x, 0.12, 0.104), 0.042, 0.012, CREAM.darkened(0.15), Vector3.BACK, 14)
		disc(Vector3(x, 0.25, 0.104), 0.022, 0.012, GOLD, Vector3.BACK, 10)


# ---------------------------------------------------------------- 画画照相

func _easel_legs() -> void:
	rod(Vector3(-0.30, 0, 0.18), Vector3(-0.05, 1.68, -0.04), 0.021, WOOD_L)
	rod(Vector3(0.30, 0, 0.18), Vector3(0.05, 1.68, -0.04), 0.021, WOOD_L)
	rod(Vector3(0, 0, -0.36), Vector3(0, 1.60, -0.05), 0.021, WOOD_L)
	bx(0, 0.68, 0.12, 0.66, 0.04, 0.10, WOOD_L)


func _easel() -> void:
	_easel_legs()
	bx(0, 1.05, 0.07, 0.62, 0.72, 0.025, CREAM, 0.0, -0.13)
	bx(-0.06, 1.12, 0.085, 0.26, 0.20, 0.01, Color("#7fb0b8"), 0.0, -0.13, "mark")
	bx(0.05, 0.95, 0.108, 0.40, 0.09, 0.01, Color("#c7a05c"), 0.0, -0.13, "mark")


func _oils() -> void:
	_easel_legs()
	bx(0, 1.12, 0.06, 0.78, 0.86, 0.035, CREAM, 0.0, -0.13)
	for i in 6:
		bx(-0.02 + 0.02 * (i % 3), 0.80 + i * 0.115, 0.128 - i * 0.0152, 0.70, 0.11, 0.012, [Color("#3f5f4a"), Color("#6f8f4a"), Color("#d9a441"), Color("#d9785f"), Color("#7f8fb8"), Color("#4a6f9a")][i], 0.0, -0.13, "mark")
	orb(Vector3(0.18, 1.32, 0.075), Vector3(0.07, 0.07, 0.02), Color("#f0d98a"), 10, 5)
	# 边上一张小凳，凳上颜料盒、笔筒
	bx(0.62, 0.42, 0.10, 0.40, 0.04, 0.34, WOOD)
	for x in [0.46, 0.78]:
		for z in [-0.03, 0.23]:
			bx(x, 0.2, z, 0.04, 0.4, 0.04, WOOD_D)
	bx(0.58, 0.47, 0.12, 0.26, 0.05, 0.18, DARK)
	for i in 8:
		bx(0.485 + (i % 4) * 0.062, 0.50, 0.08 + (i / 4) * 0.08, 0.045, 0.02, 0.06, Color.from_hsv(i / 8.0, 0.65, 0.85))
	cy(0.76, 0.44, 0.02, 0.04, 0.045, 0.12, TEAL)
	for i in 4:
		rod(Vector3(0.75 + i * 0.008, 0.5, 0.02), Vector3(0.70 + i * 0.045, 0.74, 0.03), 0.007, WOOD_L)


func _canvasbig() -> void:
	for x in [-0.42, 0.42]:
		rod(Vector3(x, 0, 0.20), Vector3(x * 0.72, 1.98, -0.10), 0.026, WOOD)
		rod(Vector3(x, 0, -0.34), Vector3(x * 0.72, 1.62, -0.10), 0.022, WOOD)
	bx(0, 0.34, 0.20, 1.10, 0.05, 0.12, WOOD)
	bx(0, 1.13, 0.10, 1.16, 1.50, 0.045, CREAM, 0.0, -0.13)
	# 画了一半：天、远山、河、岸，右下角还是白的
	var rows := [[0.52, 0.30, "#2f5a4a", -0.14, 0.86], [0.76, 0.18, "#4f8f98", -0.02, 1.08], [0.93, 0.16, "#7fb0b8", 0.0, 1.10], [1.10, 0.20, "#6f7fa8", 0.0, 1.10], [1.32, 0.26, "#d98a6a", 0.0, 1.10], [1.60, 0.32, "#e9b872", 0.0, 1.10]]
	for e: Array in rows:
		var y: float = e[0]
		bx(e[3], y, 0.128 - (y - 1.13) * 0.131, e[4], e[1], 0.008, Color(str(e[2])), 0.0, -0.13, "mark")
	orb(Vector3(0.22, 1.52, 0.086), Vector3(0.10, 0.10, 0.016), Color("#f6dc93"), 14, 6)
	for i in 5:
		bx(0.18 - 0.03 * i, 1.0 - i * 0.055, 0.158 + i * 0.007, 0.20 - i * 0.03, 0.018, 0.006, Color("#f6dc93"), 0.0, -0.13, "mark")
	cy(0.78, 0, 0.10, 0.13, 0.15, 0.34, TEAL.darkened(0.2), 14)
	for i in 6:
		rod(Vector3(0.74 + i * 0.016, 0.3, 0.10), Vector3(0.62 + i * 0.065, 0.66 + 0.04 * (i % 3), 0.08), 0.010, WOOD_L)
		orb(Vector3(0.62 + i * 0.065, 0.68 + 0.04 * (i % 3), 0.08), Vector3(0.018, 0.04, 0.018), Color.from_hsv(i / 6.0, 0.6, 0.85), 6, 4)


func _plaster() -> void:
	var c := Color("#eae6dc")
	bx(0, 0.03, 0, 0.17, 0.06, 0.15, c)
	cy(0, 0.06, 0, 0.055, 0.04, 0.05, c)
	orb(Vector3(0, 0.15, 0), Vector3(0.13, 0.07, 0.07), c)
	cy(0, 0.18, 0, 0.045, 0.04, 0.08, c)
	orb(Vector3(0, 0.33, 0.005), Vector3(0.068, 0.092, 0.078), c)
	orb(Vector3(0, 0.375, -0.02), Vector3(0.082, 0.07, 0.085), c.darkened(0.08), 12, 6)
	bx(0, 0.325, 0.085, 0.02, 0.045, 0.02, c)


func _camera() -> void:
	bx(0, 0.085, 0, 0.23, 0.13, 0.08, DARK)
	bx(0, 0.16, 0, 0.09, 0.05, 0.07, DARK.lightened(0.1))
	bx(0, 0.125, 0.0, 0.235, 0.03, 0.085, STEEL)
	disc(Vector3(0, 0.085, 0.08), 0.054, 0.10, DARK.lightened(0.08))
	disc(Vector3(0, 0.085, 0.132), 0.038, 0.008, Color("#5f86a8"))
	bx(0.08, 0.165, 0, 0.035, 0.02, 0.035, PLUM)
	line([Vector3(-0.115, 0.13, 0), Vector3(-0.17, 0.02, 0.07), Vector3(-0.10, 0.005, 0.12), Vector3(0.05, 0.005, 0.15), Vector3(0.115, 0.13, 0)], 0.008, WOOD)


func _bellows() -> void:
	bx(0, 0.02, 0.02, 0.20, 0.03, 0.32, WOOD)
	bx(0, 0.18, -0.10, 0.28, 0.30, 0.05, WOOD)
	bx(0, 0.18, -0.13, 0.23, 0.24, 0.02, DARK)
	for i in 6:      # 皮腔一折一折往前收
		var w := 0.23 - i * 0.017
		bx(0, 0.18, -0.065 + i * 0.030, w, w, 0.016, PLUM.darkened(0.45 if i % 2 else 0.3))
	bx(0, 0.18, 0.125, 0.17, 0.20, 0.025, WOOD)
	disc(Vector3(0, 0.18, 0.165), 0.052, 0.06, GOLD.darkened(0.1))
	disc(Vector3(0, 0.18, 0.198), 0.038, 0.008, Color("#5f86a8"))
	for x in [-0.10, 0.10]:
		disc(Vector3(x, 0.05, 0.05), 0.018, 0.02, GOLD, Vector3(signf(x), 0, 0), 10)
	bx(0, 0.35, -0.12, 0.30, 0.03, 0.10, DARK)
	bx(0.15, 0.24, -0.14, 0.02, 0.24, 0.10, DARK)


# ---------------------------------------------------------------- 跑跳打球

func _shoes() -> void:
	for x in [-0.09, 0.09]:
		var t := 0.12 if x > 0 else -0.05
		bx(x, 0.025, 0, 0.105, 0.035, 0.32, Color.WHITE, t)
		bx(x, 0.075, -0.01, 0.095, 0.07, 0.28, TEAL, t)
		bx(x, 0.125, -0.07, 0.09, 0.06, 0.14, TEAL.darkened(0.1), t)
		bx(x, 0.115, 0.05, 0.05, 0.015, 0.11, Color.WHITE, t)
		bx(x, 0.07, 0.0, 0.102, 0.03, 0.09, PLUM, t)


func _shoeslight() -> void:
	for x in [-0.10, 0.10]:
		var t := 0.12 if x > 0 else -0.05
		bx(x, 0.035, 0.0, 0.110, 0.05, 0.35, Color.WHITE, t)
		bx(x, 0.035, -0.12, 0.114, 0.03, 0.10, GOLD, t)
		bx(x, 0.090, 0.0, 0.098, 0.07, 0.30, PLUM, t)
		bx(x, 0.145, -0.07, 0.090, 0.06, 0.14, PLUM.darkened(0.12), t)
		bx(x, 0.130, 0.05, 0.05, 0.015, 0.12, Color.WHITE, t)
		for i in 3:
			bx(x, 0.09, -0.06 + i * 0.05, 0.103, 0.04, 0.014, CREAM, t + 0.25)


func _ball() -> void:
	orb(Vector3(0, 0.15, 0), Vector3.ONE * 0.15, Color("#d0703a"), 18, 10)
	for a: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0)]:
		var ring := []
		for i in 17:
			var t := TAU * i / 16.0
			ring.append(Vector3(0, 0.15, 0) + (a * cos(t) + Vector3.UP * sin(t)) * 0.152)
		line(ring, 0.006, DARK)


func _racket() -> void:
	for e: Array in [[-0.12, 0.35, PLUM.darkened(0.1)], [0.14, -0.3, DARK]]:
		var x: float = e[0]
		var tilt: float = e[1]
		var up := Vector3(sin(tilt), cos(tilt), 0)
		var c := Vector3(x, 0.10, 0.03)
		disc(c, 0.108, 0.02, e[2])
		line([c - up * 0.09, c - up * 0.22], 0.018, WOOD_L)
	bx(0, 0.26, 0.02, 0.05, 0.02, 0.04, STEEL)
	orb(Vector3(0.02, -0.20, 0.04), Vector3.ONE * 0.026, Color.WHITE, 10, 6)


func _weights() -> void:
	for z in [-0.09, 0.10]:
		var x0 := -0.02 if z > 0 else 0.04
		line([Vector3(x0 - 0.13, 0.075, z), Vector3(x0 + 0.13, 0.075, z)], 0.017, STEEL)
		for sx in [-1.0, 1.0]:
			disc(Vector3(x0 + sx * 0.10, 0.075, z), 0.075, 0.045, TEAL.darkened(0.2), Vector3(sx, 0, 0), 6)
			disc(Vector3(x0 + sx * 0.137, 0.075, z), 0.055, 0.035, TEAL.darkened(0.35), Vector3(sx, 0, 0), 6)


func _bike() -> void:
	prop("bicycle", 0, 0, 0, 0.0, 0.95)


func _bikeroad() -> void:
	var c := PLUM
	for x in [-0.52, 0.52]:
		var rim := []
		for i in 25:
			var a := TAU * i / 24.0
			rim.append(Vector3(x + cos(a) * 0.335, 0.345 + sin(a) * 0.335, 0))
		line(rim, 0.016, DARK, 6)
		disc(Vector3(x, 0.345, 0), 0.03, 0.06, STEEL, Vector3.BACK, 10)
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			rod(Vector3(x, 0.345, 0), Vector3(x + cos(a) * 0.32, 0.345 + sin(a) * 0.32, 0), 0.0035, STEEL)
	var seat := Vector3(-0.20, 0.86, 0)
	var crank := Vector3(-0.06, 0.33, 0)
	var head := Vector3(0.36, 0.84, 0)
	for e: Array in [[seat, crank], [seat, head], [crank, head + Vector3(0.02, -0.10, 0)]]:
		rod(e[0], e[1], 0.020, c)
	for e: Array in [[seat, Vector3(-0.52, 0.345, 0)], [crank, Vector3(-0.52, 0.345, 0)], [head, Vector3(0.52, 0.345, 0)]]:
		rod(e[0], e[1], 0.013, c.darkened(0.15))
	rod(seat, seat + Vector3(-0.03, 0.13, 0), 0.012, DARK)
	orb(seat + Vector3(-0.02, 0.15, 0), Vector3(0.13, 0.025, 0.05), DARK, 10, 5)
	rod(head, head + Vector3(-0.01, 0.10, 0), 0.014, DARK)
	for z in [-0.17, 0.17]:   # 往下弯的把
		line([head + Vector3(0, 0.10, 0), head + Vector3(0.02, 0.10, z), head + Vector3(0.13, 0.08, z), head + Vector3(0.14, 0.0, z), head + Vector3(0.04, -0.05, z)], 0.015, CREAM, 6)
	disc(crank, 0.085, 0.015, STEEL, Vector3.BACK, 16)
	rod(crank, crank + Vector3(0.10, -0.14, 0.05), 0.010, STEEL)
	rod(crank, crank + Vector3(-0.10, 0.14, -0.05), 0.010, STEEL)


# ---------------------------------------------------------------- 吃饭养花下棋

func _wok() -> void:
	bx(0, 0.025, 0, 0.24, 0.03, 0.2, DARK)
	cy(0, 0.04, 0, 0.09, 0.185, 0.105, DARK, 18)
	cy(0, 0.142, 0, 0.17, 0.17, 0.004, Color("#6f8f4a"), 16)
	rod(Vector3(0.17, 0.13, 0), Vector3(0.36, 0.20, 0.05), 0.017, WOOD)
	orb(Vector3(0.05, 0.155, 0.04), Vector3(0.04, 0.02, 0.04), PLUM, 8, 4)
	orb(Vector3(-0.06, 0.155, -0.02), Vector3(0.05, 0.02, 0.04), GOLD, 8, 4)


func _oven() -> void:
	bx(0, 0.155, 0, 0.44, 0.28, 0.26, PLUM.darkened(0.05))
	bx(-0.05, 0.155, 0.133, 0.29, 0.20, 0.01, Color("#4a3230"))
	bx(-0.05, 0.12, 0.14, 0.22, 0.05, 0.004, GOLD, 0.0, 0.0, "mark")
	bx(-0.05, 0.265, 0.15, 0.26, 0.018, 0.02, STEEL)
	for i in 3:
		disc(Vector3(0.165, 0.09 + i * 0.065, 0.142), 0.022, 0.02, CREAM, Vector3.BACK, 10)


func _coffee() -> void:
	bx(0, 0.03, 0, 0.22, 0.06, 0.2, DARK)
	bx(0, 0.17, -0.065, 0.20, 0.28, 0.07, DARK)
	bx(0, 0.31, 0.0, 0.22, 0.07, 0.2, PLUM.darkened(0.1))
	cy(0, 0.065, 0.025, 0.068, 0.062, 0.12, Color("#5a3a28"))
	cy(0, 0.185, 0.025, 0.062, 0.045, 0.03, Color("#b9c9cc"))
	line([Vector3(0.065, 0.16, 0.03), Vector3(0.115, 0.14, 0.035), Vector3(0.068, 0.085, 0.03)], 0.011, DARK)


func _espresso() -> void:
	bx(0, 0.03, 0, 0.36, 0.06, 0.24, DARK)
	bx(0, 0.20, -0.06, 0.36, 0.28, 0.12, PLUM.darkened(0.12))
	bx(0, 0.31, 0.0, 0.38, 0.09, 0.24, PLUM)
	bx(0, 0.31, 0.122, 0.34, 0.02, 0.006, GOLD)
	for x in [-0.08, 0.08]:   # 两个手柄，底下各一只杯
		cy(x, 0.215, 0.055, 0.034, 0.036, 0.045, STEEL, 12)
		rod(Vector3(x, 0.235, 0.09), Vector3(x, 0.215, 0.19), 0.014, WOOD_D)
		cy(x, 0.06, 0.055, 0.026, 0.034, 0.05, CREAM, 12)
	disc(Vector3(0, 0.31, 0.13), 0.028, 0.02, CREAM, Vector3.BACK, 14)
	line([Vector3(0.175, 0.28, 0.08), Vector3(0.20, 0.20, 0.11), Vector3(0.19, 0.11, 0.12)], 0.008, STEEL)
	cy(0, 0.355, -0.01, 0.07, 0.07, 0.08, GOLD.darkened(0.05), 14)      # 铜顶子和一只鹰似的小把
	orb(Vector3(0, 0.45, -0.01), Vector3(0.05, 0.03, 0.05), GOLD, 10, 5)
	for x in [-0.12, 0.13]:
		cy(x, 0.355, 0.03, 0.028, 0.034, 0.045, CREAM, 10)


func _pot(x: float, y: float, z: float, r: float, kind: int, col := Color("#b5643c")) -> void:
	cy(x, y, z, r * 0.72, r, r * 1.5, col)
	cy(x, y + r * 1.42, z, r * 1.1, r * 1.1, r * 0.22, col.lightened(0.1))
	var top := y + r * 1.6
	for i in 7:
		var a := TAU * i / 7.0 + kind
		var tip := Vector3(x + cos(a) * r * 1.3, top + r * (1.5 + 0.3 * (i % 3)), z + sin(a) * r * 0.9)
		rod(Vector3(x, top, z), tip, 0.010, LEAF.darkened(0.2))
		if kind % 3 == 0:
			orb(tip, Vector3(0.05, 0.04, 0.05), [PLUM, GOLD, CREAM][i % 3], 8, 5)
		else:
			orb(tip, Vector3(0.075, 0.035, 0.05) if kind % 3 == 1 else Vector3(0.04, 0.09, 0.03), LEAF.lightened(0.06 * (i % 3)), 8, 5)


func _pots() -> void:
	for i in 3:
		_pot(-0.34 + i * 0.34, 0.0, 0.03 * (i % 2), 0.115, i, [Color("#b5643c"), TEAL, Color("#c7a05c")][i])


func _rack() -> void:
	for j in 3:
		var y := 0.18 + j * 0.46
		var w := 1.05 - j * 0.12
		bx(0, y, -j * 0.09, w, 0.03, 0.28, WOOD_L)
		for i in 3 - (j / 2):
			_pot(-w * 0.32 + i * w * 0.32 + (0.16 if j == 2 else 0.0), y + 0.015, -j * 0.09, 0.095, i + j, [Color("#b5643c"), CREAM, TEAL, PLUM.darkened(0.2)][(i + j * 2) % 4])
	for x in [-0.5, 0.5]:
		rod(Vector3(x, 0, 0.13), Vector3(x * 0.82, 1.15, -0.28), 0.018, WOOD)
		rod(Vector3(x, 0, -0.30), Vector3(x * 0.82, 1.15, -0.30), 0.018, WOOD)


func _glasshouse() -> void:
	var w := 1.10
	var h := 1.72
	for x in [-0.5, 0.5]:
		for z in [-0.20, 0.20]:
			bx(x * w, h * 0.5, z, 0.04, h, 0.04, TEAL.darkened(0.25))
	for j in 3:
		bx(0, 0.16 + j * 0.52, 0, w, 0.035, 0.42, WOOD_L)
		for i in 3:
			_pot(-0.34 + i * 0.34, 0.18 + j * 0.52, 0.0, 0.080, (i + j * 2) % 3 * (0 if (i + j) % 2 == 0 else 1), [Color("#b5643c"), CREAM, TEAL, PLUM.darkened(0.2)][(i + j) % 4])
	bx(0, h, 0, w + 0.06, 0.05, 0.48, TEAL.darkened(0.25))
	bx(0, 0.05, 0, w, 0.08, 0.44, TEAL.darkened(0.35))
	for x in [-0.27, 0.27]:   # 两扇玻璃门
		bx(x, h * 0.52, 0.215, 0.50, h - 0.20, 0.004, Color.WHITE, 0.0, 0.0, "vitrine")
	bx(0, h * 0.52, 0.222, 0.035, h - 0.16, 0.02, TEAL.darkened(0.25))
	for x in [-0.05, 0.05]:
		orb(Vector3(x, h * 0.52, 0.24), Vector3.ONE * 0.018, GOLD, 8, 4)
	for x in [-0.3, 0.0, 0.3]:   # 顶上一排小灯，花照着才肯开
		orb(Vector3(x, h - 0.06, 0.05), Vector3(0.05, 0.02, 0.03), Color("#ffe2a0"), 8, 4, "lamp")


func _leaf() -> void:
	prop("monstera", 0, 0, 0, 0.0, 0.95)


func _chessset() -> void:
	_legs4(0.50, 0.40, 0.30, 0.045, WOOD)
	bx(0, 0.32, 0, 0.56, 0.04, 0.44, WOOD_L)
	bx(0, 0.342, 0, 0.44, 0.008, 0.36, Color("#dcb678"))
	for i in 6:
		bx(-0.18 + i * 0.072, 0.348, 0, 0.007, 0.004, 0.32, DARK, 0.0, 0.0, "mark")
	for i in 5:
		bx(0, 0.348, -0.14 + i * 0.07, 0.38, 0.004, 0.007, DARK, 0.0, 0.0, "mark")
	for e: Array in [[-0.18, -0.14, 1], [-0.036, -0.07, 1], [0.108, -0.14, 1], [-0.108, 0.07, 0], [0.036, 0.0, 0], [0.18, 0.14, 0], [0.108, 0.07, 1]]:
		cy(e[0], 0.35, e[1], 0.028, 0.028, 0.026, PLUM.darkened(0.15) if e[2] else DARK, 12)


func _chessstone() -> void:
	var c := Color("#a7a597")
	cy(0, 0, 0, 0.17, 0.13, 0.10, c.darkened(0.15), 8)
	cy(0, 0.10, 0, 0.10, 0.12, 0.26, c.darkened(0.05), 8)
	cy(0, 0.36, 0, 0.36, 0.37, 0.07, c, 8)
	bx(0, 0.432, 0, 0.44, 0.006, 0.38, Color("#d8d2bd"))
	for i in 6:
		bx(-0.18 + i * 0.072, 0.437, 0, 0.007, 0.004, 0.34, DARK, 0.0, 0.0, "mark")
	for i in 5:
		bx(0, 0.437, -0.14 + i * 0.07, 0.40, 0.004, 0.007, DARK, 0.0, 0.0, "mark")
	for e: Array in [[-0.18, -0.14, 1], [-0.036, -0.07, 1], [0.108, -0.14, 1], [-0.108, 0.07, 0], [0.036, 0.0, 0], [0.18, 0.14, 0]]:
		cy(e[0], 0.438, e[1], 0.028, 0.028, 0.026, PLUM.darkened(0.15) if e[2] else DARK, 12)
	for x in [-0.56, 0.56]:   # 两只鼓凳
		cy(x, 0, 0, 0.11, 0.15, 0.13, c.lightened(0.05), 12)
		cy(x, 0.13, 0, 0.15, 0.11, 0.13, c.lightened(0.05), 12)


func _tea() -> void:
	prop("tea_table_old", 0, 0, 0, 0.0, 0.85)
	var y := 0.44
	orb(Vector3(-0.10, y + 0.075, 0.02), Vector3(0.095, 0.075, 0.085), Color("#7a3f2c"))
	line([Vector3(-0.02, y + 0.07, 0.03), Vector3(0.06, y + 0.12, 0.05)], 0.015, Color("#7a3f2c"))
	orb(Vector3(-0.10, y + 0.155, 0.02), Vector3(0.022, 0.018, 0.022), Color("#7a3f2c"), 8, 5)
	for i in 3:
		cy(0.10 + (i % 2) * 0.10, y, 0.10 - i * 0.09, 0.028, 0.036, 0.045, CREAM)


# ---------------------------------------------------------------- 住着舒坦

func _quilt() -> void:
	# 叠好的一床花被，压在床尾
	for i in 3:
		bx(0, 0.06 + i * 0.095, 0, 0.62 - i * 0.03, 0.09, 0.50 - i * 0.03, [PLUM, CREAM, PLUM.lightened(0.2)][i])
	for i in 5:
		orb(Vector3(-0.22 + i * 0.11, 0.30, 0.02 - 0.05 * (i % 2)), Vector3(0.035, 0.008, 0.035), GOLD if i % 2 else TEAL, 8, 4)


func _mattress() -> void:
	bx(0, 0.07, 0, 1.55, 0.15, 0.92, Color("#e9e2d2"))
	bx(0, 0.16, 0, 1.57, 0.03, 0.94, TEAL.lightened(0.35))
	bx(0.28, 0.185, 0, 1.0, 0.03, 0.96, TEAL)
	bx(0.28, 0.12, 0.475, 1.0, 0.16, 0.02, TEAL.darkened(0.1))
	for z in [-0.2, 0.2]:
		orb(Vector3(-0.56, 0.24, z), Vector3(0.17, 0.07, 0.19), Color.WHITE, 12, 6)


func _silk() -> void:
	_mattress()
	var c := Color("#e7cfa6")
	bx(0.10, 0.215, 0, 1.30, 0.09, 1.00, c)
	bx(0.10, 0.17, 0.505, 1.30, 0.20, 0.03, c.darkened(0.06))
	bx(-0.47, 0.268, 0, 0.18, 0.03, 1.01, PLUM.darkened(0.05))
	for i in 4:
		for j in 3:
			orb(Vector3(-0.22 + i * 0.27, 0.262, -0.30 + j * 0.30), Vector3(0.055, 0.008, 0.045), GOLD.lightened(0.15) if (i + j) % 2 else PLUM.lightened(0.3), 8, 4)


func _rocker() -> void:
	var c := Color("#b98a4e")
	for x in [-0.27, 0.27]:
		var arc := []
		for i in 9:
			var a := lerpf(-0.62, 0.62, i / 8.0)
			arc.append(Vector3(x, 0.78 - cos(a) * 0.75, sin(a) * 0.80))
		line(arc, 0.022, c.darkened(0.25))
		rod(Vector3(x, 0.07, 0.25), Vector3(x, 0.66, 0.28), 0.02, c)
		rod(Vector3(x, 0.07, -0.22), Vector3(x, 0.72, -0.24), 0.02, c)
		rod(Vector3(x, 0.66, 0.30), Vector3(x, 0.74, -0.26), 0.026, c)
	for i in 7:   # 座
		bx(0, 0.42 - i * 0.012, 0.25 - i * 0.08, 0.54, 0.03, 0.07, c.lightened(0.05 * (i % 2)))
	for i in 9:   # 靠背
		bx(0, 0.46 + i * 0.088, -0.25 - i * 0.035, 0.54, 0.075, 0.03, c.lightened(0.05 * (i % 2)), 0.0, -0.35)
	bx(0, 0.47, 0.03, 0.44, 0.07, 0.42, PLUM.darkened(0.1))


func _sofa() -> void:
	prop("sofa", 0, 0, 0, 0.0, 1.0)


func _rug() -> void:
	bx(0, 0.008, 0, 2.3, 0.016, 0.86, PLUM.darkened(0.25))
	bx(0, 0.018, 0, 2.12, 0.004, 0.70, Color("#e3cf9f"), 0.0, 0.0, "mark")
	bx(0, 0.0205, 0, 1.96, 0.004, 0.58, TEAL.darkened(0.2), 0.0, 0.0, "mark")
	for i in 5:
		bx(-0.76 + i * 0.38, 0.023, 0, 0.19, 0.004, 0.19, GOLD, PI / 4, 0.0, "mark")
		bx(-0.76 + i * 0.38, 0.0255, 0, 0.09, 0.004, 0.09, PLUM, PI / 4, 0.0, "mark")


func _rugwool() -> void:
	bx(0, 0.010, 0, 2.7, 0.020, 1.02, Color("#3a3550"))
	bx(0, 0.0215, 0, 2.54, 0.004, 0.88, Color("#b5483f"), 0.0, 0.0, "mark")
	bx(0, 0.0240, 0, 2.26, 0.004, 0.64, Color("#f0dcae"), 0.0, 0.0, "mark")
	bx(0, 0.0265, 0, 2.16, 0.004, 0.56, Color("#2f6f73"), 0.0, 0.0, "mark")
	for i in 3:      # 当中三朵大花
		var x := -0.68 + i * 0.68
		for e: Array in [[0.40, "#f0dcae", 0.029], [0.31, "#d9785f", 0.0315], [0.20, "#3a3550", 0.034], [0.11, "#e9b84f", 0.0365]]:
			bx(x, e[2], 0, e[0], 0.004, e[0], Color(str(e[1])), PI / 4, 0.0, "mark")
			bx(x, float(e[2]) + 0.001, 0, float(e[0]) * 0.86, 0.004, float(e[0]) * 0.86, Color(str(e[1])), 0.0, 0.0, "mark")
	for i in 13:     # 边上一圈小菱角
		for z in [-0.38, 0.38]:
			bx(-1.14 + i * 0.19, 0.0245, z, 0.06, 0.004, 0.06, Color("#e9b84f"), PI / 4, 0.0, "mark")
	for x in [-1.38, 1.38]:   # 两头的穗子
		for i in 14:
			bx(x, 0.006, -0.47 + i * 0.0725, 0.09, 0.008, 0.018, CREAM)


func _lights(span: float) -> void:
	# 几个弯的灯串，灯泡夜里自己亮
	var n := maxi(3, roundi(absf(span) / 1.1))
	var pts := []
	for i in n * 6 + 1:
		var u := float(i) / (n * 6)
		var sag := absf(sin(u * n * PI)) * 0.17
		pts.append(Vector3(span * u, -sag, 0.03))
	line(pts, 0.007, DARK)
	for i in range(1, pts.size(), 2):
		var c: Vector3 = pts[i] - Vector3(0, 0.045, 0)
		orb(c, Vector3(0.026, 0.036, 0.026), Color("#ffd98a"), 8, 5, "lamp")


func _bigtv() -> void:
	bx(0, 0.27, 0, 1.75, 0.50, 0.40, WOOD)
	for x in [-0.43, 0.43]:
		bx(x, 0.27, 0.205, 0.80, 0.40, 0.01, WOOD_L)
		bx(x, 0.27, 0.215, 0.14, 0.02, 0.02, DARK)
	bx(0, 0.55, 0.0, 0.5, 0.05, 0.22, DARK)
	bx(0, 1.06, 0.0, 1.62, 0.95, 0.06, DARK)
	bx(0, 1.07, 0.034, 1.54, 0.86, 0.006, Color("#3f6f86"), 0.0, 0.0, "mark")
	for i in 4:
		bx(-0.1 + i * 0.13, 0.80 + i * 0.045, 0.040, 1.2 - i * 0.26, 0.09, 0.004, [Color("#2f5a4a"), Color("#4f8a5a"), Color("#d9a441"), Color("#e9c98a")][i], 0.0, 0.0, "mark")


func _fish() -> void:
	bx(0, 0.36, 0, 0.72, 0.68, 0.34, WOOD_D)
	bx(0, 0.36, 0.172, 0.62, 0.56, 0.01, WOOD)
	var y := 0.72
	bx(0, y + 0.02, 0, 0.72, 0.04, 0.34, DARK)
	bx(0, y + 0.21, -0.14, 0.68, 0.34, 0.02, Color("#4f9ab0"))
	bx(0, y + 0.065, 0, 0.68, 0.05, 0.30, Color("#d9c08a"))
	for x in [-0.22, 0.02, 0.24]:
		for i in 3:
			rod(Vector3(x + i * 0.02, y + 0.08, -0.06), Vector3(x - 0.03 + i * 0.045, y + 0.24 + 0.04 * i, -0.06), 0.010, LEAF)
	for e: Array in [[-0.18, 0.20, 1.0], [0.05, 0.27, -1.0], [0.20, 0.17, 1.0], [-0.04, 0.13, 1.0]]:
		var c := Vector3(e[0], y + float(e[1]), 0.06)
		orb(c, Vector3(0.045, 0.026, 0.014), Color("#f07a35"), 10, 5)
		bx(c.x - float(e[2]) * 0.055, c.y, c.z, 0.035, 0.045, 0.006, Color("#f07a35"), 0.0, 0.0, "mark")
	for x in [-0.35, 0.35]:
		for z in [-0.16, 0.16]:
			bx(x, y + 0.21, z, 0.018, 0.38, 0.018, STEEL)
	bx(0, y + 0.41, 0, 0.74, 0.045, 0.35, DARK)
	bx(0, y + 0.21, 0.16, 0.68, 0.34, 0.003, Color.WHITE, 0.0, 0.0, "vitrine")


func _tankbig() -> void:
	bx(0, 0.30, 0, 1.16, 0.56, 0.40, DARK.lightened(0.08))
	for x in [-0.28, 0.28]:
		bx(x, 0.30, 0.203, 0.52, 0.46, 0.01, DARK.lightened(0.16))
		bx(x * 0.2, 0.30, 0.212, 0.02, 0.12, 0.02, GOLD)
	var y := 0.60
	bx(0, y + 0.28, -0.17, 1.10, 0.54, 0.02, Color("#3f8f94"))
	bx(0, y + 0.05, 0, 1.10, 0.08, 0.36, Color("#7a5a3c"))
	for e: Array in [[-0.36, 0.10, 0.15], [-0.18, 0.13, 0.10], [0.30, 0.12, 0.17]]:   # 沉木和石头
		orb(Vector3(e[0], y + float(e[1]), -0.02), Vector3(e[2], 0.07, 0.09), Color("#6b5a4a"), 9, 5)
	line([Vector3(0.02, y + 0.08, -0.04), Vector3(0.12, y + 0.24, -0.02), Vector3(0.30, y + 0.33, -0.05)], 0.022, WOOD_D)
	for i in 15:     # 一丛一丛的水草
		var x := -0.50 + i * 0.071
		var h := 0.16 + 0.055 * (i * 5 % 5)
		var c: Color = [LEAF, LEAF.lightened(0.2), Color("#9a4a4a"), LEAF.darkened(0.15)][i % 4]
		line([Vector3(x, y + 0.08, -0.09), Vector3(x + 0.02, y + 0.08 + h * 0.5, -0.08), Vector3(x - 0.01, y + 0.08 + h, -0.09)], 0.014, c, 5)
	for i in 9:      # 一群小鱼，朝一边游
		orb(Vector3(-0.30 + i * 0.075, y + 0.30 + 0.05 * sin(i * 1.9), 0.06), Vector3(0.026, 0.011, 0.008), Color("#f0603a") if i % 3 else Color("#7fd0e0"), 8, 4)
	for x in [-0.55, 0.55]:
		for z in [-0.18, 0.18]:
			bx(x, y + 0.28, z, 0.016, 0.54, 0.016, STEEL)
	bx(0, y + 0.60, 0, 1.0, 0.03, 0.12, DARK)
	bx(0, y + 0.578, 0, 0.92, 0.012, 0.08, Color("#fff0c8"), 0.0, 0.0, "lamp")
	bx(0, y + 0.28, 0.18, 1.10, 0.54, 0.003, Color.WHITE, 0.0, 0.0, "vitrine")


func _cat() -> void:
	# 一块垫子，猫团在上头
	cy(0, 0.0, 0, 0.30, 0.28, 0.05, TEAL.darkened(0.1), 18)
	prop("cat_sleep", 0, 0.05, 0, 0.0, 1.0)


func _dog() -> void:
	# 蹲坐着，脸朝人，尾巴翘在边上，跟前一只鞋
	var c := Color("#d29a55")
	var l := CREAM
	orb(Vector3(0, 0.17, -0.06), Vector3(0.135, 0.17, 0.15), c)
	orb(Vector3(0, 0.25, 0.02), Vector3(0.105, 0.15, 0.10), c.lightened(0.06))
	orb(Vector3(0, 0.23, 0.075), Vector3(0.065, 0.12, 0.06), l)
	orb(Vector3(0, 0.45, 0.05), Vector3(0.105, 0.095, 0.10), c)
	orb(Vector3(0, 0.425, 0.135), Vector3(0.055, 0.045, 0.065), l, 12, 6)
	orb(Vector3(0, 0.445, 0.195), Vector3(0.020, 0.015, 0.014), DARK, 8, 4)
	bx(0, 0.395, 0.185, 0.030, 0.035, 0.012, PLUM.lightened(0.2))
	for x in [-1.0, 1.0]:
		orb(Vector3(x * 0.044, 0.475, 0.135), Vector3(0.014, 0.016, 0.012), DARK, 8, 4)
		orb(Vector3(x * 0.095, 0.47, 0.02), Vector3(0.032, 0.075, 0.045), c.darkened(0.25), 8, 5)
		rod(Vector3(x * 0.06, 0.20, 0.07), Vector3(x * 0.065, 0.03, 0.12), 0.032, c)
		orb(Vector3(x * 0.065, 0.025, 0.145), Vector3(0.038, 0.025, 0.05), l, 8, 4)
		orb(Vector3(x * 0.125, 0.07, 0.0), Vector3(0.055, 0.07, 0.10), c.darkened(0.06), 8, 5)
	line([Vector3(0.10, 0.08, -0.16), Vector3(0.22, 0.14, -0.16), Vector3(0.25, 0.27, -0.13)], 0.030, c.darkened(0.08), 8)
	orb(Vector3(0.25, 0.29, -0.13), Vector3(0.035, 0.045, 0.035), l, 8, 5)
	bx(0, 0.355, 0.045, 0.165, 0.028, 0.155, TEAL)
	disc(Vector3(0, 0.335, 0.130), 0.018, 0.008, GOLD, Vector3.BACK, 10)
	bx(0.26, 0.03, 0.12, 0.09, 0.045, 0.24, PLUM.darkened(0.1), 0.5)
	bx(0.235, 0.07, 0.08, 0.08, 0.05, 0.11, PLUM.darkened(0.2), 0.5)


func _bird() -> void:
	rod(Vector3(0, 0, 0), Vector3(0, -0.45, 0), 0.007, DARK)
	prop("bird_cage", 0, -0.42, 0, 0.0, 1.1)
	orb(Vector3(0.0, -0.76, 0.03), Vector3(0.045, 0.05, 0.07), GOLD.darkened(0.15), 10, 6)


func _fan() -> void:
	prop("fan_stand", 0, 0, 0, 0.0, 1.05)


func _aircon() -> void:
	bx(0, 0, 0.11, 0.98, 0.30, 0.21, Color("#efece4"))
	bx(0, -0.11, 0.20, 0.90, 0.05, 0.05, Color("#c9c6bd"), 0.0, 0.4)
	bx(0.38, 0.06, 0.218, 0.09, 0.025, 0.006, TEAL, 0.0, 0.0, "mark")
	for i in 3:
		bx(-0.28 + i * 0.28, -0.20, 0.21, 0.012, 0.13, 0.004, PLUM.lightened(0.2), 0.0, 0.25, "mark")   # 出风口系的布条


func _clock() -> void:
	cy(0, 0.0, 0, 0.12, 0.11, 0.025, WOOD_D, 4)
	bx(0, 0.15, 0, 0.20, 0.26, 0.11, WOOD)
	disc(Vector3(0, 0.28, 0), 0.100, 0.11, WOOD)
	disc(Vector3(0, 0.265, 0.060), 0.076, 0.012, CREAM)
	bx(0.0, 0.290, 0.068, 0.010, 0.050, 0.004, DARK)
	bx(0.020, 0.265, 0.068, 0.045, 0.010, 0.004, DARK)
	bx(0, 0.10, 0.058, 0.09, 0.10, 0.004, DARK, 0.0, 0.0, "mark")
	disc(Vector3(0, 0.095, 0.062), 0.024, 0.008, GOLD, Vector3.BACK, 12)


func _clockfloor() -> void:
	var c := Color("#6e3f28")
	bx(0, 0.16, 0, 0.52, 0.32, 0.30, c.darkened(0.1))
	bx(0, 0.95, 0, 0.40, 1.30, 0.24, c)
	bx(0, 0.95, 0.122, 0.28, 1.10, 0.006, DARK)
	bx(0, 1.84, 0, 0.52, 0.50, 0.30, c.lightened(0.05))
	disc(Vector3(0, 1.84, 0.155), 0.195, 0.02, GOLD, Vector3.BACK, 24)
	disc(Vector3(0, 1.84, 0.168), 0.170, 0.012, CREAM, Vector3.BACK, 24)
	for i in 12:
		var a := TAU * i / 12.0
		bx(sin(a) * 0.14, 1.84 + cos(a) * 0.14, 0.177, 0.016, 0.016, 0.004, DARK, 0.0, 0.0, "mark")
	bx(0.0, 1.885, 0.180, 0.014, 0.10, 0.004, DARK)
	bx(0.035, 1.84, 0.180, 0.075, 0.014, 0.004, DARK)
	rod(Vector3(0, 1.52, 0.13), Vector3(0.05, 0.80, 0.13), 0.008, GOLD)       # 摆锤
	disc(Vector3(0.053, 0.74, 0.14), 0.072, 0.02, GOLD, Vector3.BACK, 18)
	for x in [-0.075, 0.095]:
		rod(Vector3(x, 1.48, 0.128), Vector3(x, 1.12, 0.128), 0.004, GOLD)
		cy(x, 0.98, 0.13, 0.020, 0.020, 0.15, GOLD.darkened(0.1), 8)
	bx(0, 2.12, 0, 0.58, 0.06, 0.34, c.darkened(0.15))
	for e: Array in [[-0.17, 0.10], [0.0, 0.17], [0.17, 0.10]]:
		orb(Vector3(e[0], 2.15 + float(e[1]) * 0.4, 0.04), Vector3(0.09, e[1], 0.06), c, 10, 5)


func _bear() -> void:
	var c := Color("#a56a3c")
	orb(Vector3(0, 0.12, 0), Vector3(0.11, 0.12, 0.10), c)
	orb(Vector3(0, 0.12, 0.05), Vector3(0.07, 0.08, 0.06), c.lightened(0.3))
	orb(Vector3(0, 0.30, 0.01), Vector3(0.10, 0.09, 0.09), c)
	orb(Vector3(0, 0.28, 0.085), Vector3(0.045, 0.035, 0.03), c.lightened(0.35), 10, 6)
	orb(Vector3(0, 0.293, 0.113), Vector3(0.014, 0.011, 0.01), DARK, 8, 4)
	for x in [-1.0, 1.0]:
		orb(Vector3(x * 0.075, 0.375, 0), Vector3(0.035, 0.035, 0.022), c, 8, 5)
		orb(Vector3(x * 0.036, 0.322, 0.085), Vector3.ONE * (0.016 if x > 0 else 0.011), DARK, 8, 4)
		orb(Vector3(x * 0.115, 0.15, 0.05), Vector3(0.035, 0.07, 0.04), c, 8, 5)
		orb(Vector3(x * 0.07, 0.035, 0.12), Vector3(0.042, 0.04, 0.075), c, 8, 5)
	bx(0, 0.215, 0.075, 0.09, 0.035, 0.03, PLUM)


func _chime() -> void:
	rod(Vector3(0, 0, 0), Vector3(0, -0.30, 0), 0.005, DARK)
	orb(Vector3(0, -0.36, 0), Vector3(0.08, 0.07, 0.08), Color("#8fc3c9"))
	for i in 5:
		var a := TAU * i / 5.0
		rod(Vector3(cos(a) * 0.05, -0.40, sin(a) * 0.05), Vector3(cos(a) * 0.05, -0.55 - 0.03 * (i % 3), sin(a) * 0.05), 0.011, [TEAL, GOLD, PLUM, STEEL, CREAM][i])
	bx(0, -0.70, 0, 0.055, 0.15, 0.004, PLUM.lightened(0.15))


func _ship() -> void:
	for x in [-0.09, 0.09]:
		bx(x, 0.02, 0, 0.03, 0.04, 0.10, WOOD_D)
	bx(0, 0.07, 0, 0.26, 0.05, 0.075, WOOD)
	bx(0, 0.105, 0, 0.32, 0.025, 0.09, WOOD_L)
	bx(-0.13, 0.135, 0, 0.08, 0.05, 0.08, WOOD)
	rod(Vector3(0.14, 0.11, 0), Vector3(0.23, 0.17, 0), 0.007, WOOD_D)
	for e: Array in [[-0.08, 0.36], [0.01, 0.43], [0.10, 0.36]]:
		var h: float = e[1]
		rod(Vector3(e[0], 0.11, 0), Vector3(e[0], h, 0), 0.007, WOOD_D)
		for i in 2:
			var y := 0.17 + i * (h - 0.20) * 0.52
			bx(float(e[0]) + 0.006, y + 0.045, 0.012, 0.082 - i * 0.02, (h - 0.2) * 0.44, 0.012, CREAM)
	bx(0.03, 0.445, 0, 0.045, 0.026, 0.004, PLUM)


func _vase() -> void:
	cy(0, 0, 0, 0.042, 0.042, 0.13, Color("#6fae9a"))
	cy(0, 0.13, 0, 0.042, 0.018, 0.04, Color("#6fae9a"))
	cy(0, 0.17, 0, 0.018, 0.02, 0.04, Color("#6fae9a"))
	for e: Array in [[-0.08, 0.40, PLUM], [0.01, 0.46, GOLD], [0.09, 0.38, CREAM]]:
		rod(Vector3(0, 0.2, 0), Vector3(e[0], e[1], 0.01), 0.007, LEAF)
		orb(Vector3(e[0], e[1], 0.015), Vector3(0.045, 0.04, 0.045), e[2], 10, 6)
		orb(Vector3(e[0], float(e[1]) + 0.005, 0.055), Vector3(0.016, 0.016, 0.010), Color("#7a4a24"), 8, 4)
	orb(Vector3(0.05, 0.27, 0.01), Vector3(0.05, 0.015, 0.025), LEAF, 8, 4)


func _vaseblue() -> void:
	var w := Color("#eef0ea")
	var b := Color("#2f5f9a")
	cy(0, 0, 0, 0.055, 0.06, 0.03, w)
	orb(Vector3(0, 0.15, 0), Vector3(0.105, 0.13, 0.105), w, 18, 10)
	cy(0, 0.25, 0, 0.055, 0.034, 0.08, w, 16)
	cy(0, 0.33, 0, 0.034, 0.055, 0.04, w, 16)
	for e: Array in [[0.055, 0.082], [0.232, 0.078], [0.325, 0.038]]:   # 几道青圈
		cy(0, e[0], 0, e[1], e[1], 0.010, b, 18)
	for i in 7:      # 一圈缠枝花：一朵大的，两边各一片叶，花在当中，枝子连着
		var a := TAU * i / 7.0 + PI * 0.5
		orb(Vector3(cos(a) * 0.101, 0.155, sin(a) * 0.101), Vector3(0.024, 0.024, 0.024), b, 8, 5)
		orb(Vector3(cos(a) * 0.112, 0.155, sin(a) * 0.112), Vector3(0.012, 0.012, 0.020), w, 6, 4)
		for e: float in [-0.24, 0.24]:
			orb(Vector3(cos(a + e) * 0.099, 0.155 + e * 0.12, sin(a + e) * 0.099), Vector3(0.012, 0.022, 0.012), b.lightened(0.1), 6, 4)
	for i in 10:     # 底下一圈莲瓣
		var a := TAU * i / 10.0 + PI * 0.5
		orb(Vector3(cos(a) * 0.080, 0.080, sin(a) * 0.080), Vector3(0.012, 0.022, 0.012), b, 6, 4)


# ---------------------------------------------------------------- 街坊给的：都不大，一样一格，摆在自己那块架子上

## 铝饭盒，盖子斜靠着，露出那个田字
func _tinbox() -> void:
	var tin := Color("#c3cad0")
	bx(0.02, 0.04, -0.01, 0.21, 0.08, 0.13, tin)
	bx(0.02, 0.082, -0.01, 0.19, 0.006, 0.11, tin.darkened(0.35), 0.0, 0.0, "mark")
	bx(-0.03, 0.115, 0.055, 0.20, 0.13, 0.016, tin.lightened(0.12), 0.0, -0.28)
	for e: Array in [[0, 0.155, 0.10, 0.012], [0, 0.120, 0.10, 0.010], [0, 0.085, 0.10, 0.012]]:
		bx(-0.03, e[1], 0.063 - (e[1] - 0.115) * 0.28, e[2], e[3], 0.006, PLUM, 0.0, -0.28, "mark")
	for x: float in [-0.076, -0.03, 0.016]:
		bx(x, 0.12, 0.066, 0.012, 0.078, 0.006, PLUM, 0.0, -0.28, "mark")


## 一摞本子，最上头那本竖着靠墙，贴着一条条日期签
func _errata() -> void:
	for i in 3:
		bx(0.03, 0.016 + 0.026 * i, 0, 0.20, 0.024, 0.15, [TEAL, CREAM, PLUM][i], 0.10 * (i - 1))
	bx(-0.02, 0.175, -0.015, 0.16, 0.21, 0.022, Color("#4c6fa5"), 0.12, -0.16)
	bx(-0.02, 0.205, 0.002, 0.10, 0.055, 0.006, CREAM, 0.12, -0.16, "mark")
	for i in 3:
		bx(0.063, 0.135 + 0.042 * i, 0.002, 0.030, 0.018, 0.010, [GOLD, PLUM, LEAF][i], 0.12)


## 名片盒：翻开的盖，里头冒出来几张
func _cardcase() -> void:
	bx(0, 0.045, 0.0, 0.20, 0.09, 0.10, Color("#23262f"))
	bx(0, 0.150, -0.055, 0.20, 0.12, 0.014, Color("#3a3f4d"), 0.0, -0.25)
	bx(0, 0.045, 0.053, 0.20, 0.014, 0.006, GOLD, 0.0, 0.0, "mark")
	for i in 4:
		bx(-0.012 + 0.010 * i, 0.105 + 0.008 * (3 - i), 0.030 - 0.020 * i, 0.155, 0.09, 0.005, CREAM.darkened(0.04 * i), 0.02 * (i - 1))
	bx(-0.030, 0.145, 0.035, 0.07, 0.010, 0.004, DARK, 0.0, 0.0, "mark")
	bx(-0.012, 0.125, 0.035, 0.10, 0.006, 0.004, STEEL, 0.0, 0.0, "mark")


## 磁带立在开着的盒子前头，两个轮子
func _demotape() -> void:
	bx(0.02, 0.095, -0.045, 0.23, 0.18, 0.030, Color("#a9c4c9"), -0.08, -0.12)
	bx(-0.01, 0.080, 0.030, 0.22, 0.145, 0.026, DARK, 0.06, -0.16)
	bx(-0.01, 0.095, 0.046, 0.18, 0.080, 0.006, CREAM, 0.06, -0.16, "mark")
	bx(-0.01, 0.120, 0.052, 0.18, 0.016, 0.004, PLUM, 0.06, -0.16, "mark")
	for x: float in [-0.055, 0.035]:
		disc(Vector3(x, 0.086, 0.055), 0.022, 0.008, DARK, Vector3.BACK, 12)
		disc(Vector3(x, 0.086, 0.061), 0.009, 0.006, CREAM, Vector3.BACK, 8)


## 老棋：木匣开着，几颗圆子摞着，顶上那个是瓶盖
func _oldchess() -> void:
	bx(0.01, 0.035, -0.03, 0.24, 0.07, 0.13, WOOD_D)
	bx(0.01, 0.072, -0.03, 0.21, 0.006, 0.10, WOOD_L, 0.0, 0.0, "mark")
	for e: Array in [[-0.05, -0.05], [0.02, -0.02], [0.08, -0.055]]:
		cy(e[0], 0.074, e[1], 0.030, 0.030, 0.022, WOOD_L, 14)
	disc(Vector3(-0.055, 0.085, 0.062), 0.082, 0.032, WOOD_L)
	disc(Vector3(-0.055, 0.085, 0.080), 0.064, 0.004, PLUM)
	disc(Vector3(-0.055, 0.085, 0.083), 0.056, 0.004, WOOD_L.lightened(0.12))
	text("马", -0.055, 0.087, 0.090, 0.0024, PLUM)
	cy(0.080, 0.0, 0.065, 0.040, 0.034, 0.024, Color("#3f86a8"), 12)
	cy(0.080, 0.024, 0.065, 0.020, 0.020, 0.003, CREAM, 10)


## 半块松香搁在布上，琥珀色
func _rosin() -> void:
	bx(0, 0.008, 0.01, 0.24, 0.014, 0.17, Color("#6f4a72"), 0.12)
	bx(0, 0.016, 0.01, 0.20, 0.004, 0.13, Color("#8a6390"), 0.12, 0.0, "mark")
	cy(-0.02, 0.018, 0.0, 0.082, 0.072, 0.085, Color("#d98a2b"), 9)
	cy(-0.02, 0.103, 0.0, 0.052, 0.046, 0.006, Color("#f3c46a"), 9)
	bx(0.075, 0.040, 0.045, 0.055, 0.045, 0.045, Color("#e8a544"), 0.6, 0.3)
	bx(-0.045, 0.060, 0.070, 0.030, 0.045, 0.006, Color("#fbe2a2"), 0.0, -0.1, "mark")


## 合影：木框，三排小人，头一排蹲着
func _classpic() -> void:
	bx(0, 0.105, 0.0, 0.27, 0.20, 0.022, WOOD, 0.0, -0.14)
	bx(0, 0.105, 0.014, 0.235, 0.165, 0.006, Color("#c9bfa6"), 0.0, -0.14, "mark")
	for r in 3:
		for i in 6 - r % 2:
			var x := (float(i) - (5 - r % 2) * 0.5) * 0.036
			var y := 0.062 + 0.036 * r
			var z := 0.026 - (y - 0.105) * 0.14
			bx(x, y - 0.006, z, 0.028, 0.026, 0.006, [Color("#4a5b6a"), Color("#6b6a5c"), Color("#54605a")][(i + r) % 3], 0.0, 0.0, "mark")
			disc(Vector3(x, y + 0.014, z + 0.004), 0.010, 0.005, Color("#ead2b4"), Vector3.BACK, 8)
	bx(0, 0.175, 0.008, 0.20, 0.012, 0.006, PLUM, 0.0, -0.14, "mark")


## 纸盒糊的房子：红顶，门开着，窗里有人
func _paperhouse() -> void:
	var card := Color("#d9b98a")
	bx(0, 0.075, -0.01, 0.19, 0.15, 0.14, card)
	for e: float in [-1.0, 1.0]:
		bx(0, 0.183, -0.01 + 0.046 * e, 0.225, 0.012, 0.120, PLUM, 0.0, 0.62 * e)
	for i in 4:
		bx(-0.075 + 0.05 * i, 0.182, 0.040, 0.006, 0.016, 0.110, PLUM.darkened(0.25), 0.0, 0.62, "mark")
	bx(-0.035, 0.048, 0.062, 0.056, 0.096, 0.006, Color("#3a2c28"), 0.0, 0.0, "mark")
	bx(-0.078, 0.048, 0.085, 0.050, 0.096, 0.008, TEAL, 0.9)
	bx(0.048, 0.088, 0.062, 0.054, 0.050, 0.006, Color("#f7e3a0"), 0.0, 0.0, "mark")
	disc(Vector3(0.048, 0.082, 0.068), 0.013, 0.004, DARK, Vector3.BACK, 8)
	cy(0.060, 0.195, -0.03, 0.016, 0.016, 0.05, card.darkened(0.2), 8)


## 车铃：一个亮盖，边上一根拨片，卡在一截车把上
func _bikebell() -> void:
	rod(Vector3(-0.12, 0.035, 0), Vector3(0.12, 0.035, 0), 0.020, STEEL.darkened(0.2))
	rod(Vector3(0.075, 0.035, 0), Vector3(0.125, 0.035, 0), 0.028, DARK)
	cy(0, 0.052, 0, 0.030, 0.030, 0.03, STEEL, 10)
	orb(Vector3(0, 0.082, 0), Vector3(0.088, 0.070, 0.088), Color("#d5dade"), 18, 8)
	orb(Vector3(0, 0.156, 0), Vector3(0.014, 0.012, 0.014), GOLD, 8, 5)
	orb(Vector3(-0.030, 0.112, 0.062), Vector3(0.020, 0.013, 0.008), Color.WHITE, 8, 5)
	rod(Vector3(0.05, 0.06, 0.05), Vector3(0.115, 0.085, 0.085), 0.009, STEEL)
	orb(Vector3(0.115, 0.085, 0.085), Vector3.ONE * 0.016, PLUM, 8, 5)


## 巴掌大一张像：一个人半身，照着记性画的
func _portrait() -> void:
	bx(0, 0.125, 0.0, 0.20, 0.25, 0.022, GOLD.darkened(0.30), 0.0, -0.14)
	bx(0, 0.125, 0.014, 0.165, 0.215, 0.006, Color("#e9d9b8"), 0.0, -0.14, "mark")
	bx(0, 0.055, 0.030, 0.110, 0.060, 0.006, TEAL, 0.0, -0.14, "mark")
	bx(0, 0.092, 0.026, 0.030, 0.030, 0.006, Color("#e2b894"), 0.0, -0.14, "mark")
	disc(Vector3(0, 0.150, 0.012), 0.046, 0.010, Color("#4a3230"), Vector3.BACK, 16)
	disc(Vector3(0, 0.138, 0.019), 0.036, 0.008, Color("#e9c3a0"), Vector3.BACK, 16)
	for x: float in [-0.013, 0.013]:
		bx(x, 0.140, 0.026, 0.007, 0.009, 0.004, DARK, 0.0, 0.0, "mark")
	bx(0, 0.122, 0.027, 0.016, 0.005, 0.004, PLUM, 0.0, 0.0, "mark")


## 铜牌挂在一个小木架上，红绸带
func _medal() -> void:
	bx(0, 0.012, 0, 0.18, 0.024, 0.10, WOOD_D)
	rod(Vector3(0, 0.02, -0.03), Vector3(0, 0.25, -0.03), 0.010, WOOD)
	rod(Vector3(-0.055, 0.25, -0.03), Vector3(0.055, 0.25, -0.03), 0.010, WOOD)
	for e: float in [-1.0, 1.0]:
		line([Vector3(0.045 * e, 0.255, -0.015), Vector3(0.008 * e, 0.145, 0.018)], 0.012, PLUM)
	disc(Vector3(0, 0.095, 0.022), 0.066, 0.016, Color("#b8733c"), Vector3.BACK, 22)
	disc(Vector3(0, 0.095, 0.033), 0.052, 0.006, Color("#d8945a"), Vector3.BACK, 22)
	for i in 3:
		bx(-0.016 + 0.016 * i, 0.095, 0.039, 0.007, 0.046, 0.004, Color("#6b3b1e"), 0.0, 0.0, "mark")


## 冬冬修的旧闹钟：两个铃，多出来的那个齿轮搁在边上
func _fixedclock() -> void:
	var c := Color("#4f9aa0")
	disc(Vector3(-0.02, 0.115, 0.0), 0.092, 0.07, c)
	disc(Vector3(-0.02, 0.115, 0.038), 0.074, 0.006, CREAM)
	for e: float in [-1.0, 1.0]:
		orb(Vector3(-0.02 + 0.058 * e, 0.212, 0.0), Vector3(0.036, 0.026, 0.030), GOLD, 10, 5)
		rod(Vector3(-0.02 + 0.045 * e, 0.045, 0.0), Vector3(-0.02 + 0.070 * e, 0.004, 0.01), 0.010, c.darkened(0.3))
	bx(-0.02, 0.137, 0.044, 0.010, 0.050, 0.004, DARK, 0.0, 0.0, "mark")
	bx(0.002, 0.115, 0.044, 0.046, 0.009, 0.004, DARK, 0.0, 0.0, "mark")
	bx(-0.055, 0.070, 0.044, 0.050, 0.016, 0.005, Color("#e7d3a0"), 0.0, 0.0, "mark")
	disc(Vector3(0.100, 0.036, 0.045), 0.028, 0.010, GOLD, Vector3.BACK, 10)
	disc(Vector3(0.100, 0.036, 0.052), 0.010, 0.006, DARK, Vector3.BACK, 8)
	for i in 8:
		var a := TAU * i / 8.0
		orb(Vector3(0.100 + cos(a) * 0.031, 0.036 + sin(a) * 0.031, 0.045), Vector3(0.006, 0.006, 0.005), GOLD, 5, 4)


# ---------------------------------------------------------------- 墙上挂的：自己做出来的作品。k 是多宽

## work 是 LifeState.works 里的一件。画：画出来的那张；相片：一张小相；奖状；海报；写的那一页
func _work(w: Dictionary, main: Node) -> void:
	var line := str(w.p)
	if main != null and "content" in main:
		for d: Dictionary in main.content.get("pursuits", {}).get("list", []):
			if str(d.id) == str(w.p):
				line = str(d.line)
	var t := str(w.get("title", ""))
	if str(w.p) == "ink":
		_scroll(w, main)
	elif str(w.p) in ["paint", "photo"]:
		bx(0, 0, 0.015, 1.10, 0.86, 0.045, GOLD.darkened(0.25) if str(w.p) == "paint" else DARK)
		bx(0, 0, 0.040, 1.00, 0.76, 0.012, CREAM, 0.0, 0.0, "paper")
		_canvas(w)
	elif line in ["sport", "study"]:
		bx(0, 0, 0.012, 1.0, 0.72, 0.03, PLUM)
		bx(0, 0, 0.030, 0.92, 0.64, 0.008, Color("#fbf0cf"), 0.0, 0.0, "paper")
		text("奖 状", 0, 0.17, 0.045, 0.0042, PLUM)
		text(t.left(8), 0, -0.05, 0.045, 0.0028, DARK)
		orb(Vector3(0.32, -0.19, 0.03), Vector3(0.07, 0.07, 0.012), PLUM, 12, 5)
	elif line == "music":
		var c := Color.from_hsv(fposmod(float(int(w.id)) * 0.37, 1.0), 0.55, 0.62)
		bx(0, 0, 0.010, 0.86, 1.16, 0.014, c, 0.0, 0.0, "goods")
		orb(Vector3(0.10, 0.12, 0.014), Vector3(0.27, 0.27, 0.010), GOLD, 18, 5)
		bx(-0.08, 0.05, 0.026, 0.05, 0.56, 0.008, DARK, 0.0, 0.0, "mark")
		bx(0, -0.40, 0.021, 0.86, 0.24, 0.008, CREAM, 0.0, 0.0, "mark")
		text(t.left(6), 0, -0.40, 0.032, 0.0034, DARK)
	else:
		bx(0, 0, 0.012, 0.74, 0.96, 0.02, WOOD)
		bx(0, 0, 0.026, 0.66, 0.88, 0.008, CREAM, 0.0, 0.0, "paper")
		text(t.left(7), 0, 0.33, 0.040, 0.0030, DARK)
		for i in 7:
			bx(-0.02 - 0.05 * (i % 3), 0.20 - i * 0.085, 0.032, 0.50 - 0.08 * (i % 3), 0.014, 0.004, Color("#8a8478"), 0.0, 0.0, "mark")


## 写的字：条幅带轴挂着，福字斜着贴，春联两长一横，匾是黑底金字，扇面、田字格装在框里。
## 这台手机上写过的贴写出来的那张，没有的拿毛笔字的字体写一张
func _scroll(w: Dictionary, main: Node) -> void:
	var tag := Ink.tag_of(w)
	var say := Ink.text_of(main.content if main != null and "content" in main else {}, w)
	var tex: Texture2D = picture.call(w) if picture.is_valid() else null
	var red := Color("#b3261e")
	match tag:
		"fu":
			# 斗方是斜的：图上那块红纸也是斜的，纸片转四十五度，图再转回来
			if tex != null:
				_diamond(tex)
			else:
				bx(0, 0, 0.014, 0.74, 0.74, 0.010, red, 0.0, 0.0, "paper")
				_brush(say, 0, 0, 0.022, 0.56, DARK)
		"couplet":
			var bits := say.split("|")
			for i in 3:
				var at := [Vector2(-0.36, -0.08), Vector2(0.36, -0.08), Vector2(0, 0.56)][i] as Vector2
				var size := [Vector2(0.20, 1.0), Vector2(0.20, 1.0), Vector2(0.60, 0.156)][i] as Vector2
				bx(at.x, at.y, 0.012, size.x + 0.012, size.y + 0.012, 0.008, red.darkened(0.12), 0.0, 0.0, "paper")
				if tex != null:
					_print(tex, Vector3(at.x, at.y, 0.019), size, [Rect2(40, 196, 104, 548), Rect2(496, 196, 104, 548), Rect2(126, 44, 388, 96)][i])
				elif i < bits.size():
					for n in bits[i].length():
						var d: float = (n + 0.5) / (bits[i] as String).length() - 0.5
						_brush(bits[i][n], at.x + (d * size.x if i == 2 else 0.0), at.y - (d * size.y if i < 2 else 0.0), 0.020, 0.13, DARK)
		"board":
			bx(0, 0, 0.022, 1.16, 0.46, 0.045, Color("#8a5a2b"))
			bx(0, 0, 0.040, 1.08, 0.38, 0.020, Color("#1d1512"))
			if tex != null:
				_print(tex, Vector3(0, 0, 0.053), Vector2(1.08, 0.38), Rect2(74, 78, 812, 276))
			else:
				_brush(say, 0, 0, 0.055, 0.98 / maxf(3.0, say.length()), GOLD)
		"scroll":
			bx(0, 0, 0.012, 0.56, 1.10, 0.010, Color("#8d9a86"), 0.0, 0.0, "paper")
			for y: float in [0.56, -0.56]:
				rod(Vector3(-0.31, y, 0.022), Vector3(0.31, y, 0.022), 0.018, WOOD_D)
			line([Vector3(-0.18, 0.57, 0.02), Vector3(0, 0.70, 0.01), Vector3(0.18, 0.57, 0.02)], 0.004, WOOD_D)
			if tex != null:
				_print(tex, Vector3(0, 0, 0.019), Vector2(0.54, 1.08), Rect2(56, 48, 408, 750))
			else:
				bx(0, 0, 0.018, 0.42, 0.84, 0.004, CREAM, 0.0, 0.0, "paper")
				var n := mini(say.length(), 7)
				for i in n:
					_brush(say[i], 0, 0.38 - 0.76 * (i + 0.5) / n, 0.022, minf(0.34, 0.74 / n), DARK)
		_:   # 田字格、临的帖、扇面、地上的水字：装在框里
			var s := Vector2(Ink.size_of(w))
			s *= 0.84 / maxf(s.x, s.y)
			bx(0, 0, 0.015, s.x + 0.12, s.y + 0.12, 0.030, WOOD)
			bx(0, 0, 0.031, s.x + 0.05, s.y + 0.05, 0.006, CREAM, 0.0, 0.0, "paper")
			if tex != null:
				_print(tex, Vector3(0, 0, 0.036), s)
			else:
				_brush(say.left(4), 0, 0, 0.038, s.x / 4.6, DARK)


## 毛笔字：size 是一个字多高
func _brush(t: String, x: float, y: float, z: float, size: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = load(Ink.FACES % "kai")
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size * k / 96.0
	l.modulate = col
	l.shaded = true
	l.position = at3(Vector3(x, y, z))
	l.rotation.y = yaw
	root.add_child(l)


## 斜着的方纸：四个角正好是图上那块红纸的四个尖
func _diamond(tex: Texture2D) -> void:
	var r := 0.52
	var u := 0.455
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0)]:
		st.set_normal(Basis(Vector3.UP, yaw) * Vector3(0, 0, 1))
		st.set_uv(Vector2(0.5 + v.x * u * 0.985, 0.5 - v.y * u * 0.985))
		st.add_vertex(at3(Vector3(v.x * r, v.y * r, 0.014)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## 画框里那张：这台手机上画过、存着的就贴那一张，没有的给一张色块拼的
func _canvas(w: Dictionary) -> void:
	var tex: Texture2D = picture.call(w) if picture.is_valid() and str(w.p) == "paint" else null
	if tex == null:
		var h := fposmod(float(int(w.id)) * 0.29 + 0.52, 1.0)
		var far := Color.from_hsv(h, 0.35, 0.80)
		bx(0, 0.10, 0.048, 0.88, 0.44, 0.004, far, 0.0, 0.0, "mark")
		bx(0, -0.20, 0.048, 0.88, 0.22, 0.004, Color.from_hsv(fposmod(h + 0.42, 1.0), 0.45, 0.45), 0.0, 0.0, "mark")
		orb(Vector3(-0.2 + 0.1 * (int(w.id) % 5), 0.14, 0.046), Vector3(0.09, 0.09, 0.008), Color("#f3d58a"), 14, 5)
		bx(-0.22 + 0.13 * (int(w.id) % 4), -0.06, 0.052, 0.10, 0.22, 0.004, DARK, 0.0, 0.0, "mark")
		return
	_print(tex, Vector3(0, 0, 0.052), Vector2(0.88, 0.66))


## 一张贴着图的纸片。cut 是取图上的哪一块（像素），turn 是贴歪了多少
func _print(tex: Texture2D, at: Vector3, size: Vector2, cut := Rect2(), turn := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size * k
	mi.mesh = q
	mi.position = at3(at)
	mi.rotation = Vector3(0, yaw, turn)
	var m := StandardMaterial3D.new()
	if cut.has_area():
		m.uv1_scale = Vector3(cut.size.x / tex.get_width(), cut.size.y / tex.get_height(), 1)
		m.uv1_offset = Vector3(cut.position.x / tex.get_width(), cut.position.y / tex.get_height(), 0)
	m.albedo_texture = tex
	m.roughness = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
