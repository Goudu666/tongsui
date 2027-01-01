extends "res://scripts/world3d/motion3d.gd"
## 实时 3D 人物。模型由 tools/art/figures 用 Blender 脚本捏好（client/art3d/figures/*.glb），这里装起来、上色、摆姿势。
## 关节是一串 Node3D（j），每帧按「在干什么」算出各关节的角度（程序动画），骨架逐节照抄：
##   走（按走过的距离推步子，脚底不打滑）、站着喘气眨眼、坐、睡、招手、高兴、泄气、击掌、不好意思，
##   和 actor.gd ACT_LOOP 的二十一套专属动作（写字、看书、吃饭、颠球、对踢、修车、做饭、钓鱼……）。
## 一个人只有三四张网格：身子（一张蒙皮，颜色按格子从 pal 取）、脸、头发、辫子。
## 人朝 +Z（对着镜头）是 0；侧着走时转到六十度（脸还看得见），停下来转回三分之一。
## 画风见 docs/ART_DIRECTION.md。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const Build := preload("res://scripts/world3d/build3d.gd")
const Pack := preload("res://scripts/world3d/person_pack.gd")
const Friend := preload("res://scripts/world3d/friend3d.gd")
const BODY := preload("res://shaders/3d/figure.gdshader")
const FACE := preload("res://shaders/3d/figure_face.gdshader")
const HAIR := preload("res://shaders/3d/figure_hair.gdshader")
const Goggles := preload("res://scripts/world3d/goggles3d.gd")
const Tiles := preload("res://scripts/world3d/tiles3d.gd")
const LINE := preload("res://shaders/3d/figure_line.gdshader")
const LINE_SOLID := preload("res://shaders/3d/figure_line_solid.gdshader")
static var _solid := false     ## 描边这会儿用的是哪一份（solid_lines）

## 模型在哪。出图脚本可以指到别的目录（刚捏好、还没导入的）。
static var dir_path := "res://art3d/figures/"
## 用哪一套人物：默认是 humans/ 里的第三套（docs/CHARACTERS_ANIME.md），里头没有的人自动用原来那套。
## 换回原来那套看：启动时带 -- --figures=old，或者项目设置 tongsui/figures/humans=false。导出的包里只带新的。
static var humans: bool = not "--figures=old" in OS.get_cmdline_user_args() and bool(ProjectSettings.get_setting("tongsui/figures/humans", true))
const HUMANS := "res://art3d/humans/"
var sharp := false             ## 身上这会儿是不是近看的那份网格
var _limb_mat: ShaderMaterial = null   ## 日漫那套的手、脖子
var _anime := false            ## 身上是日漫脸那套材质
var _seen: Array[ShaderMaterial] = []  ## 眼白、虹膜透过刘海的那一遍
var _packs := {}               ## 网格名 -> 打好的包（两份都有的才在里头；手机上街坊的也在）
## 手机上街坊摊开到哪一级（轮廓最多挪几米）。平常隔着这么远，引擎画的本来就是这一级，更细的点画不到，可显卡照样一帧一帧蒙皮。
## 眼睛、眉、嘴不减。镜头真凑近了换回整份（refine）
static var lean := false
const LEAN := {"cloth": 0.030, "head": 0.017, "skin": 0.017, "bare": 0.017, "lash": 0.017}
const LEAN_PX := 11.0          ## 头高过「减面许挪的像素」这么多倍，粗的那份就露馅了。平常街上是七到九
var _worn := {}                ## 网格名 -> 身上的 MeshInstance3D
static var _models := {}  ## 名字 → {meta, body, face, hair, tails, skin, fringe}，网格大家共用，材质一人一份
var wearing := ""  ## 身上这一身的名字，见 outfit()
static var _outfits := {}  ## 名字 → {name, cloth, parts}：这个人身上现在这一身（_dressed）

## 身高（米）：和 actor.gd 的 HEIGHT 一样（世界像素 ÷ 100），梅矮 6 厘米
const HEIGHT := {"childhood": 1.12, "teen": 1.52, "young": 1.72, "middle": 1.70, "old": 1.60}

## 头放大几成。镜头离人远，一颗头在屏幕上只有六七十个像素，照原来的头身比（大人七头二）五官糊成一片、剪影也撑不起来，放大到六头半上下。
## 小孩本来就是五头身，不动。放的是头那根骨头，脖子、头发、眼镜跟着走，衣服不用重做。
const HEAD_BIG := {"teen": 1.08, "young": 1.10, "middle": 1.12, "old": 1.12}

## 颜色格：和 tools/art/figures/fig.py 的 SLOTS 一一对应
const WEAVES := ["", "wool", "denim", "leather", "cord", "check", "floral", "knit", "quilt", "print", "pin", "tweed", "satin", "sashiko", "twill", "peony", "pieced", "fur", "brocade"]  ## 料子，次序和 figure.gdshader 的 weave 对上
const SLOTS := ["skin", "top", "inner", "bottom", "shoes", "sole", "accent", "ink", "paper", "metal", "trim", "leather", "stripe", "socks", "extra", "extra2"]
const BASE_PAL := {"skin": "#F8D9CB", "ink": "#14121A", "paper": "#F6F1E6", "metal": "#D9B45A", "leather": "#3A2A28", "sole": "#14121A", "socks": "#F6F1E6"}

## 脸：眼睛多大多高、眉毛多重。照岁数分，男女各一份；街坊用 plain 收掉细节。
const FACES := {
	"boy_childhood": {"eye_w": 0.228, "eye_h": -0.235, "eye_gap": 0.385, "lid_up": 0.80, "lid_low": 0.50, "tilt": 0.02, "iris_size": 1.34, "brow_y": 1.30, "brow_w": 0.17, "brow_slope": 0.22, "nose_h": -0.41, "mouth_h": -0.57, "mouth_w": 0.11, "blush": 0.7},
	"girl_childhood": {"eye_w": 0.234, "eye_h": -0.235, "eye_gap": 0.385, "lid_up": 0.86, "lid_low": 0.52, "tilt": 0.03, "iris_size": 1.38, "brow_y": 1.42, "brow_w": 0.11, "brow_slope": 0.22, "nose_h": -0.41, "mouth_h": -0.57, "mouth_w": 0.10, "blush": 0.8, "lash": 1.0},
	"boy_teen": {"eye_w": 0.232, "eye_h": -0.185, "eye_gap": 0.368, "lid_up": 0.6, "lid_low": 0.42, "tilt": 0.10, "iris_size": 1.08, "brow_y": 1.0, "brow_w": 0.18, "brow_slope": 0.26, "nose_h": -0.39, "mouth_w": 0.135, "mouth_h": -0.61},
	"girl_teen": {"eye_w": 0.244, "eye_h": -0.195, "eye_gap": 0.372, "lid_up": 0.6, "lid_low": 0.44, "tilt": 0.16, "iris_size": 1.14, "brow_y": 1.16, "brow_w": 0.12, "brow_slope": 0.26, "nose_h": -0.385, "mouth_h": -0.6, "mouth_w": 0.12, "lash": 1.0, "blush": 0.22},
	"boy_young": {"eye_w": 0.208, "eye_h": -0.145, "eye_gap": 0.355, "lid_up": 0.48, "lid_low": 0.36, "tilt": 0.14, "iris_size": 1.0, "brow_y": 0.92, "brow_w": 0.2, "brow_slope": 0.28, "nose_h": -0.39, "mouth_w": 0.155, "mouth_h": -0.61},
	"girl_young": {"eye_w": 0.23, "eye_h": -0.155, "eye_gap": 0.36, "lid_up": 0.49, "lid_low": 0.35, "tilt": 0.23, "iris_size": 1.08, "brow_y": 1.06, "brow_w": 0.12, "brow_slope": 0.3, "nose_h": -0.385, "mouth_h": -0.6, "mouth_w": 0.135, "lash": 1.0},
	"boy_middle": {"eye_w": 0.196, "eye_h": -0.14, "eye_gap": 0.365, "lid_up": 0.40, "lid_low": 0.28, "tilt": 0.10, "iris_size": 0.90, "brow_y": 0.90, "brow_w": 0.21, "brow_slope": 0.26, "mouth_w": 0.165, "mouth_h": -0.61, "age": 0.62},
	"girl_middle": {"eye_w": 0.202, "eye_h": -0.145, "eye_gap": 0.368, "lid_up": 0.50, "lid_low": 0.32, "tilt": 0.13, "iris_size": 0.95, "brow_y": 1.06, "brow_w": 0.12, "brow_slope": 0.32, "mouth_h": -0.605, "mouth_w": 0.14, "lash": 1.0, "age": 0.55},
	"boy_old": {"eye_w": 0.178, "eye_h": -0.13, "eye_gap": 0.355, "lid_up": 0.40, "lid_low": 0.24, "tilt": 0.0, "iris_size": 0.80, "brow_y": 1.06, "brow_w": 0.27, "brow_slope": 0.02, "mouth_w": 0.17, "mouth_h": -0.615, "age": 1.0},
	"girl_old": {"eye_w": 0.182, "eye_h": -0.135, "eye_gap": 0.358, "lid_up": 0.44, "lid_low": 0.26, "tilt": 0.02, "iris_size": 0.84, "brow_y": 1.10, "brow_w": 0.13, "brow_slope": 0.04, "mouth_h": -0.61, "mouth_w": 0.145, "lash": 0.0, "age": 1.0},
}
const IRIS := {"qing": ["#0F4A58", "#2FC7B8"], "mei": ["#5E1428", "#EC5A6C"], "folk": ["#1E1512", "#6B4A34"]}


## 每个人怎么笑：[嘴往哪边歪（正的往本人左边，对面眉毛挑起来）, 眼睛爱不爱眯, 大笑时嘴咧几成]。
## 同一个人从小到老歪的是同一边，长大了收着，老了又放开；小满睁着眼歪嘴乐，阿蘅一乐眼睛就没了
const LAUGH := {
	"qing_childhood": [0.55, 0.90, 1.0], "qing_teen": [0.90, 0.72, 0.86], "qing_young": [0.70, 0.80, 0.80], "qing_middle": [0.45, 1.0, 0.72], "qing_old": [0.60, 1.30, 0.90],
	"mei_childhood": [-0.15, 1.30, 1.0], "mei_teen": [-0.35, 1.05, 0.88], "mei_young": [-0.20, 1.25, 0.94], "mei_middle": [-0.45, 0.85, 0.76], "mei_old": [-0.25, 1.35, 1.0]}


func build(p_role: String, p_stage: String, p_look: Dictionary = {}) -> void:
	Tiles.guard()
	role = p_role
	stage = p_stage if HEIGHT.has(p_stage) else "childhood"
	look = p_look
	# 先摘下来再删：名字还占着的话，新关节会被改名，骨头就认不着了（长大一岁是在原地重搭的）
	for c in get_children():
		remove_child(c)
		c.queue_free()
	j.clear()
	props.clear()
	_clear_springs()
	_seed = 0.0
	_state = ""
	_set_bones = false
	_blink_at = -1.0
	_tails.clear()
	_hair_mats.clear()
	_bones.clear()
	# 两人同框时错开第一次眨眼，也避免换年龄时继承半闭的眼睛。
	_blink_t = 2.67 if role == "mei" else 1.84
	_blink = 0.0
	_look = Vector2.ZERO
	_tail_v = 0.0
	_tail_a = 0.0
	_tail_py = 0.0
	var id := str(look.get("model", "%s_%s" % [role, stage]))
	wearing = id
	var model := _model(id)
	if bool(model.meta.get("human", false)):
		wearing = outfit(id, str(look.get("season", "")))
		model = _dressed(model, id, wearing)
	_packs = model.get("packs", {})
	_worn = {}
	sharp = false
	_twist = {}
	_fit = {}
	_anime = false
	_seen = []
	_upright = null
	_eye_at = {}
	hair = null
	hem = null
	bag = null
	goggles = null
	if bool(model.meta.get("human", false)):
		_assemble_human(model)
	else:
		_assemble(model)
	_layers(self)
	muscles = Muscles.find(find_children("*", "MeshInstance3D", true, false), hash(role + stage), (model.meta as Dictionary).merged({"stage": stage}))
	if muscles != null:
		muscles.seen = _seen
		if bool(look.get("thrift", false)):
			muscles.far_least = Muscles.FOLK_LEAST
		bag = Carry.of(self) if str(look.get("season", "")) != "swim" else null      # 下水不背包
		if role == "qing":
			muscles.calm = {"childhood": 0.2, "teen": 0.6, "middle": 0.0, "old": 0.0}.get(stage, 0.75)      # 中年往后眉是平的，再松就成了愁眉
			muscles.bow = {"childhood": 0.40, "middle": 0.12, "old": 0.05, "teen": 0.75, "young": 1.05}.get(stage, 0.0)
			muscles.perk = {"childhood": 0.55, "teen": 0.15, "young": 0.15, "middle": 0.42, "old": 0.62}.get(stage, 0.0)      # 小孩、中年笑开了眉梢也得抬着，不然远看像在哭
			muscles.hoist = 0.7      # 张嘴大笑时嘴角跟着吊起来，不然远看是在哭
			muscles.brow_top = 1.9
			muscles.stare = 1.5
			muscles.gape = 0.0 if stage == "old" else 1.0
		elif role == "mei":
			muscles.purse = true
		if LAUGH.has(role + "_" + stage):
			var way: Array = LAUGH[role + "_" + stage]
			muscles.crook = way[0]
			muscles.crinkle = way[1]
			muscles.guffaw = way[2]
		muscles.narrow = 0.45 if stage in ["middle", "old"] else 1.0


## 人身上的网格都多挂一层（stage3d 的补光只照这一层）
func _layers(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D:
			(c as VisualInstance3D).layers = 1 | 2
		_layers(c)


## 读一份模型（读过的记着）。glb 里：body 蒙皮，face、hair、tail* 是头这一节上的硬块。
static func _model(id: String) -> Dictionary:
	var key := _home(id) + id
	if _reading == key:
		_land()  # 后台正读着：等它读完，别再读一份
	if not _models.has(key):
		_line = _line.filter(func(q: Array) -> bool: return q[0] != key)
		_keep(key, _read(id))
	_used.erase(key)
	_used.append(key)
	return _models[key]


static func _home(id: String) -> String:
	id = Friend.body(id)
	return HUMANS if humans and dir_path.begins_with("res://") and ResourceLoader.exists(HUMANS + id + ".glb") else dir_path


static var _line := []          ## 排着队等后台读的：[键, 名字, 季节]
static var _reader: Thread      ## 正在读的那条线程，一回只读一个
static var _reading := ""       ## 它在读谁（键）
static var _used := []          ## 用过的模型，最近用的在后头（trim 从头上放）


## 先在后台线程上读着。读好了（能马上搭人）回 true；没读好回 false，下一帧再来问。带上季节，那一季的衣服也一起读好。
## 一个人要读六十到一百毫秒（电脑上），手机翻几倍：放在主线程上，走进早市头一帧要愣一两秒，路人走进镜头也要顿一下。
## 自己开线程，不交给 WorkerThreadPool：在池子里再 load() 会占着位子等池子，几个人一起读就互相等死，退出时还会崩
static func warm(id: String, season := "") -> bool:
	var key := _home(id) + id
	if _reading != "" and not _reader.is_alive():
		_land()
	if _models.has(key):
		return true
	if not OS.has_feature("threads"):
		_keep(key, _read(id, season))  # 网页版没有线程：Thread 起不来，is_alive() 却一直是真，_land 会等到天荒地老
		return true
	if key != _reading and not _line.any(func(q: Array) -> bool: return q[0] == key):
		_line.append([key, id, season])
	if _reading == "" and not _line.is_empty():
		var q: Array = _line.pop_front()
		_reading = q[0]
		_reader = Thread.new()
		_reader.start(_read.bind(q[1], q[2]))
	return false


## 等手上这个读完，记下来。后台那边问网格要数据得靠主线程搭手（渲染命令排在主线程上），干等会互相等死，所以边等边清
static func _land() -> void:
	while _reader.is_alive():
		RenderingServer.force_sync()
		OS.delay_usec(500)
	_keep(_reading, _reader.wait_to_finish())
	_reading = ""


## 换图了：还没轮到的不读了，先读眼前这张图上的
static func drop_line() -> void:
	_line.clear()


## 关游戏、拆舞台之前把后台读着的收个尾，还没轮到的不读了
static func settle() -> void:
	_line.clear()
	if _reading != "":
		_land()


## 读好的记下来。只在主线程上：_read 在后台跑，那边不碰静态变量
static func _keep(key: String, m: Dictionary) -> void:
	if m.has("worn"):
		_outfits[key] = m.worn
		m.erase("worn")
	_models[key] = m
	_used.erase(key)     # 读了还没用上的也记一笔，不然永远放不掉
	_used.append(key)


## 只留最近用过的 keep 个，别的放掉（身上还穿着的不受影响，网格是引用计数的）：一辈子遇上的人全攥着，手机内存吃不消
static func trim(keep: int) -> void:
	while _used.size() > keep:
		var key: String = _used.pop_front()
		_models.erase(key)
		_outfits.erase(key)


## 从文件读一个人，身上那一身放在 worn 里。可能在后台线程上跑，这里不许写静态变量
static func _read(id: String, season := "") -> Dictionary:
	var home := _home(id)
	var face := Friend.face(id)      # 有名有姓的街坊：借这副身子，换一颗自己的头
	id = Friend.body(id)
	var scene: Node
	var from_res := home.begins_with("res://")
	if from_res:
		scene = (load(home + id + ".glb") as PackedScene).instantiate()
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(home.path_join(id + ".glb"), state)
		scene = doc.generate_scene(state)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(home.path_join(id + ".json")))
	var m := {"meta": meta, "tails": {}}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var key := _own_name(str(mi.name), [])
		var mesh := _mesh_of(mi, key, m)
		if key.begins_with("tail"):
			m.tails[key] = mesh
		else:
			m[key] = mesh
		if bool(meta.get("human", false)) and mi.skin != null:
			m.parts = m.get("parts", []) + [[key, mesh, _plain_skin(mi.skin, meta.joints)]]
		if key == "body" or (key == "skin" and bool(meta.get("human", false))):
			m.skin = mi.skin
			var names := []
			var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
			for i in sk.get_bone_count():
				names.append([_own_name(sk.get_bone_name(i), meta.joints), sk.get_bone_parent(i)])
			m.bones = names
	if bool(meta.get("human", false)):
		for k: String in ["skin", "normal", "mask", "iris", "ink"]:
			m["tex_" + k] = _picture(home.path_join("%s_%s" % [id, k]), from_res)
		if m.tex_iris == null:                         # 主角一辈子一双眼睛，五个岁数用同一张（mei_iris、qing_iris）；街坊没有自己的用 folk_iris
			m.tex_iris = _picture(home.path_join(id.get_slice("_", 0) + "_iris"), from_res)
		m.lut = load("res://art3d/figures/skin_lut.png")
		if face != "":
			Friend.put(m, face, LEAN if lean else {})
			meta = m.meta
		m.lid = _lid(m)
		var wear := _wear_of(home, id, from_res, meta.joints, m)
		m.hair = wear.hair
		if m.has("own_hair"):
			m.hair = {"mesh": m.own_hair.mesh, "tones": m.own_hair.tones, "cards": wear.hair.cards}
		var packs := {}                                # 衣服的包跟着衣服走，换季一起让出来
		if m.get("packs", {}).has("cloth"):
			packs.cloth = m.packs.cloth
			m.packs.erase("cloth")
		var one := outfit(id, season)
		if one != id:                                  # 平常那身的头发要，衣服就不留了
			packs = {}
			wear = _wear_of(home, one, from_res, meta.joints, {"packs": packs})
		m.worn = _fitted(m, home, one, wear, packs)
		scene.free()
		return m
	var png := home.path_join(id + "_fringe.png")
	m.fringe = load(png) if from_res else ImageTexture.create_from_image(Image.load_from_file(png))
	scene.free()
	return m


## 上眼皮压到虹膜的哪儿：1 是顶，0 是正中。窄眼睛只露下半截，瞳孔和高光都藏在眼皮底下，着色器照这个数把花样往下收
static func _lid(m: Dictionary) -> float:
	if not (m.get("white") is Mesh and m.get("iris") is Mesh):
		return 0.9
	var iris: AABB = (m.iris as Mesh).get_aabb()
	var white: AABB = (m.white as Mesh).get_aabb()
	return clampf((white.end.y - iris.get_center().y) / maxf(iris.size.y * 0.5, 0.0001), 0.2, 1.0)


## 这个人这个季节穿哪一身：有 <名字>_<季节>_wear.glb 就穿那身，没有就还是平常那身（返回名字本身）。春秋同一身，都叫 autumn。
## 季节前头可以带家境（means3d.gd）：rich_winter、poor_summer、rich。富贵、清贫的春秋那身不带季节，就叫 <名字>_rich；
## 这个岁数没做那身的，先看家境的春秋那身能不能顶上（夏天不行，热），再退回平常的季节衣服
static func outfit(id: String, season: String) -> String:
	id = Friend.body(id)
	if season == "" or not humans:
		return id
	var means := season.get_slice("_", 0)
	if means in ["rich", "poor", "now"]:
		season = season.trim_prefix(means).trim_prefix("_")
		var own := "%s_%s" % [id, means]
		if season in ["summer", "winter"]:
			if _has_wear("%s_%s" % [own, season]):
				return "%s_%s" % [own, season]
			if (season == "winter" or means == "now") and not _has_wear("%s_%s" % [id, season]) and _has_wear(own):
				return own
		elif _has_wear(own):
			return own
		if season == "":
			return id
	var one := "%s_%s" % [id, "autumn" if season == "spring" else season]
	return one if _has_wear(one) else id


static func _has_wear(one: String) -> bool:
	var home := HUMANS if dir_path.begins_with("res://") else dir_path
	var path := home.path_join(one + "_wear.glb")
	return ResourceLoader.exists(path) if home.begins_with("res://") else FileAccess.file_exists(path)


## 给读好的身子穿上这个季节的衣服。衣服按人记着，一个人只留身上这一身：四季都留着，走完一年显存就翻倍了。
## 底模进游戏时剪掉了平常那身盖住的皮。季节衣服多盖住的在它的 _hide.json 里，多露出来的在它的 bare 网格里
static func _dressed(body: Dictionary, id: String, one: String) -> Dictionary:
	var home: String = HUMANS if dir_path.begins_with("res://") else dir_path
	if _outfits.get(home + id, {}).get("name", "") != one:
		var packs := {}
		_outfits[home + id] = _fitted(body, home, one, _wear_of(home, one, home.begins_with("res://"), body.meta.joints, {"packs": packs}), packs)
	var worn: Dictionary = _outfits[home + id]
	var m := body.duplicate()
	m.cloth = worn.cloth
	m.parts = worn.parts
	m.packs = (body.get("packs", {}) as Dictionary).merged(worn.packs, true)
	return m


static func _fitted(body: Dictionary, home: String, one: String, wear: Dictionary, packs := {}) -> Dictionary:
	if wear.cloth.is_empty():
		return {"name": one, "cloth": {}, "parts": body.parts, "packs": packs}
	var parts := []
	var path := home.path_join(one + "_hide.json")
	var hide: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	for q: Array in body.parts:
		if q[0] == "skin" and hide != null:
			var pack: Dictionary = body.get("packs", {}).get("skin", {})
			# 街坊的从整份剪起（粗的那份剪了，手边上看得出来），远处用的几级减面也跟着剪
			q = [q[0], _cut(Pack.open(pack) if pack.has("steps") else q[1], hide, one.begins_with("folk_")), q[2]]
			if not pack.is_empty():
				packs.skin = pack.duplicate()
				packs.skin.erase("near_mesh")
				packs.skin.hide = hide
		parts.append(q)
	if body.has("friend"):
		wear.cloth.mesh = Friend.alter(wear.cloth.mesh, wear.cloth.skin, body.friend)
		if packs.has("cloth"):
			packs.cloth = (packs.cloth as Dictionary).duplicate()
			packs.cloth.erase("near_mesh")
			packs.cloth.alter = [wear.cloth.skin, body.friend]
	parts.append(["cloth", wear.cloth.mesh, wear.cloth.skin])
	if wear.has("bare"):
		parts.append(["bare", wear.bare[0], wear.bare[1]])
	return {"name": one, "cloth": wear.cloth, "parts": parts, "packs": packs}


## 这一块的网格。导入时打过包的（import/person.gd）先摊开台上用的那份，近看的那份记在 model.packs 里，用到再摊（sharpen）
static func _mesh_of(mi: MeshInstance3D, key: String, model: Dictionary) -> Mesh:
	if not mi.has_meta(Pack.KEY):
		return mi.mesh
	var pack: Dictionary = mi.get_meta(Pack.KEY)
	var from: float = LEAN.get(key, 0.0) if lean and pack.has("steps") else 0.0
	if from > 0.0 or pack.has("near") and pack.has("far"):
		model.packs = model.get("packs", {})
		model.packs[key] = pack
	return Pack.open(pack, "far", from)


## 裙子多长，不是裙子就是 0
static func _skirt(mi: MeshInstance3D) -> float:
	if mi.has_meta(Pack.KEY):
		return float((mi.get_meta(Pack.KEY) as Dictionary).get("skirt", 0.0))
	return Hem.skirt_length(mi.mesh) if Hem.is_skirt(mi.mesh) else 0.0


## 头在屏幕上 px 像素高：该不该换上细的那份。街坊的跟引擎减面用同一把尺：画面许挪几个像素，看 mesh_lod_threshold
func refine(px: float) -> void:
	if role != "folk":
		sharpen(muscles.fine)
		return
	var slack := get_viewport().mesh_lod_threshold if is_inside_tree() else 1.0
	sharpen(px > slack * (LEAN_PX - 1.0 if sharp else LEAN_PX))


## 近看（拍照、相册、定妆）换成一个点不少的网格，回到台上再换回来。两份的形态键、骨头都一样，姿势接得上
func sharpen(on: bool) -> void:
	if on == sharp or _packs.is_empty():
		return
	sharp = on
	for key: String in _packs:
		var pack: Dictionary = _packs[key]
		if on and not pack.has("near_mesh"):
			pack.near_mesh = Pack.open(pack, "near")
			if pack.has("hide"):
				pack.near_mesh = _cut(pack.near_mesh, pack.hide)
			if pack.has("alter"):
				pack.near_mesh = Friend.alter(pack.near_mesh, pack.alter[0], pack.alter[1])
		for mi: MeshInstance3D in _worn.get(key, []):
			if not mi.has_meta("far_mesh"):
				mi.set_meta("far_mesh", mi.mesh)
			mi.mesh = pack.near_mesh if on else mi.get_meta("far_mesh")
	if muscles != null:
		muscles.rewrite()


## 新底模的头发和衣服另有一个文件（<名字>_wear.glb，两块网格 hair、cloth），颜色料子在 wear.json。
## 头发不蒙皮，以头骨为原点直接挂在头上：蒙了皮 Godot 的兼容渲染器会把切线弄丢，顺着发丝走的高光就没了。
## 衣服蒙在同名的骨架上。bare 是季节衣服多露出来的那几块皮。返回 {hair: {...}, cloth: {...}, bare: [网格, 蒙皮]}，没有的那样是空的
static func _wear_of(home: String, id: String, from_res: bool, joints: Dictionary, model: Dictionary) -> Dictionary:
	var out := {"hair": {}, "cloth": {}}
	var path := home.path_join(id + "_wear.glb")
	var scene: Node = null
	if from_res:
		scene = load(path).instantiate() if ResourceLoader.exists(path) else null
	elif FileAccess.file_exists(path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(path, state)
		scene = doc.generate_scene(state)
	if scene == null:
		return out
	var look: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(home.path_join("wear.json")))[id]
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		match _own_name(str(mi.name), []):
			"hair":
				out.hair = {"mesh": _mesh_of(mi, "hair", model), "tones": look.hair, "cards": _picture(home.path_join("hair_cards"), from_res)}
			"cloth":
				out.cloth = {"mesh": _mesh_of(mi, "cloth", model), "skirt": _skirt(mi), "skin": _skin_by_name(mi.skin, sk, joints), "pal": look.pal, "weave": look.weave, "under": look.get("under", []),
					"baked": _picture(home.path_join(str(look.get("cloth", id)) + "_cloth"), from_res)}      # wear.json 写了 cloth 的，布的图和那一身共用
			"bare":
				out.bare = [_mesh_of(mi, "bare", model), _skin_by_name(mi.skin, sk, joints)]
	scene.free()
	return out


## 衣服和身子不是一个文件，骨头的次序不一定一样：改成按名字找骨头
static func _skin_by_name(skin: Skin, sk: Skeleton3D, joints: Dictionary) -> Skin:
	var out := Skin.new()
	for i in skin.get_bind_count():
		var n := str(skin.get_bind_name(i))
		if n == "":
			n = sk.get_bone_name(skin.get_bind_bone(i))
		out.add_named_bind(_own_name(n, joints), skin.get_bind_pose(i))
	return out


## 衣服盖住的皮肤去掉：又省又不会从布里戳出来。平常那身的 hide 是三角的号；季节衣服的记的是点的位置（1/32768 米一格，
## in 整个埋在衣服里的，rim 边上一圈的），这样台上那份减过面的皮也对得上：三个点都在里头、又不全是边上的，这个三角就去掉。
## far：远处用的几级减面也留着，一样剪：三个点都不在留下的皮上的去掉
static func _cut(mesh: Mesh, hide: Variant, far := false) -> Mesh:
	var a := mesh.surface_get_arrays(0)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	if hide is Dictionary:
		var at := {}
		for k: String in ["in", "rim"]:
			var row: Array = hide[k]
			for i in range(0, row.size(), 3):
				at[Vector3i(int(row[i]), int(row[i + 1]), int(row[i + 2]))] = 2 if k == "in" else 1
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var deep := PackedByteArray()
		deep.resize(v.size())
		for i in v.size():
			deep[i] = at.get(Vector3i((v[i] * 32768.0).round()), 0)
		for t in range(0, idx.size(), 3):
			var d := [deep[idx[t]], deep[idx[t + 1]], deep[idx[t + 2]]]
			if d.min() == 0 or d.max() == 1:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	else:
		var gone := {}
		for i: float in hide:
			gone[int(i)] = true
		for t in idx.size() / 3:
			if not gone.has(t):
				keep.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
	var steps := _steps(mesh, keep) if far else {}
	# 去掉的三角，点也别留着：显卡蒙皮是按整张网格的点数算的
	var to := PackedInt32Array()
	to.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	to.fill(-1)
	var used := PackedInt32Array()
	for t in keep.size():
		var i := keep[t]
		if to[i] < 0:
			to[i] = used.size()
			used.append(i)
		keep[t] = to[i]
	for err: float in steps:      # 减面跨过剪口的三角，埋在衣服里的那个点也得有
		var row: PackedInt32Array = steps[err]
		for t in row.size():
			var i := row[t]
			if to[i] < 0:
				to[i] = used.size()
				used.append(i)
			row[t] = to[i]
		steps[err] = row
	for k in a.size():
		if a[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var per: int = a[k].size() / to.size()
		var less: Variant = a[k].duplicate()
		less.resize(used.size() * per)
		for i in used.size():
			for q in per:
				less[i * per + q] = a[k][used[i] * per + q]
		a[k] = less
	a[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], steps, mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return m


## 网格自带的几级减面，只留还碰着 keep 里的点的三角：{差多远: 点的号}
static func _steps(mesh: Mesh, keep: PackedInt32Array) -> Dictionary:
	var seen := PackedByteArray()
	seen.resize((mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	for i in keep:
		seen[i] = 1
	var out := {}
	var list: Array = ((mesh.get("_surfaces") as Array)[0] as Dictionary).get("lods", [])
	for q in range(0, list.size(), 2):
		var bytes: PackedByteArray = list[q + 1]
		var wide := seen.size() > 65536
		var row := PackedInt32Array()
		for t in range(0, bytes.size() / (4 if wide else 2), 3):
			var tri := [0, 0, 0]
			for k in 3:
				tri[k] = bytes.decode_u32((t + k) * 4) if wide else bytes.decode_u16((t + k) * 2)
			if seen[tri[0]] + seen[tri[1]] + seen[tri[2]] > 0:
				row.append_array(tri)
		if not row.is_empty() and row.size() < keep.size():
			out[float(list[q])] = row
	return out


## glb 里骨头和网格重名（都叫 head）时，引擎会给后一个添上 _2、2 这样的尾巴；这里去掉
static func _own_name(n: String, known: Variant) -> String:
	if n in known:
		return n
	var bare := n.rstrip("0123456789").trim_suffix("_")
	return bare if bare in known or bare in ["head", "skin", "eyes", "lash", "mouth", "teeth", "hair", "cloth", "iris", "white", "line", "brow", "locks", "bare"] else n


## 蒙皮是按骨头名字认的：把引擎添的尾巴也从那份名单里去掉，不然整颗头没有骨头管，掉在地上
static func _plain_skin(skin: Skin, joints: Dictionary) -> Skin:
	var s: Skin = skin.duplicate()
	for i in s.get_bind_count():
		s.set_bind_name(i, _own_name(str(s.get_bind_name(i)), joints))
	return s


## 读一张图，path 不带后缀：进了游戏的是 webp，刚捏好的是 png
static func _picture(path: String, from_res: bool) -> Texture2D:
	for ext: String in [".webp", ".png"]:
		if from_res and ResourceLoader.exists(path + ext):
			return load(path + ext)
		if not from_res and FileAccess.file_exists(path + ext):
			var im := Image.load_from_file(path + ext)
			im.generate_mipmaps()
			return ImageTexture.create_from_image(im)
	return null


## 半写实的人（新底模）：所有网格都蒙在同一副骨架上，脸靠形态键动（muscles3d.gd）
func _assemble_human(m: Dictionary) -> void:
	var meta: Dictionary = m.meta
	var who := "%s_%s" % [role, stage]
	var shaped := Build.rig(who, meta.spec, meta.joints)
	_spec = shaped[0]
	var joints: Dictionary = shaped[1]
	_fit = Rig.fit(_spec, joints)
	_fit.flat = bool(meta.get("anime", false))
	# 街坊同一个模型高矮差一点：整个人按比例缩放。两位主角的身高是捏的时候定的
	height = float(look.get("height", _spec.height))
	var k: float = height / float(_spec.height)
	if absf(k - 1.0) > 0.001:
		for key: String in _spec:
			if _spec[key] is float and key != "depth":
				_spec[key] *= k
		_fit.chest *= k
	_hip_y = _spec.hip_y
	var big: float = HEAD_BIG.get(stage, 1.0) if _fit.flat else 1.0
	_spec.big = big
	_spec.hr *= big
	_spec.head_c = (_spec.head_c as Array).map(func(x: float) -> float: return x * big)
	var rig := Rig.straighten(m.bones, joints)
	_twist = rig.twist
	_skel = Skeleton3D.new()
	_skel.name = "skeleton"
	for b: Array in m.bones:
		var up := int(b[1])
		_bones.append(_joint(b[0], self if up < 0 else j[m.bones[up][0]], rig.pos[b[0]] * k))
		var i := _skel.add_bone(b[0])
		if up >= 0:
			_skel.set_bone_parent(i, up)
		if b[0] == "head":
			_skel.set_bone_pose_scale(i, Vector3.ONE * big)
	_shadow = Kit.blob_shadow(float(_spec.sh_half) * 2.6, float(_spec.sh_half) * 1.5, 0.55)
	add_child(_shadow)
	add_child(_skel)
	_skel.scale = Vector3.ONE * k
	var mats := _anime_mats(m) if bool(meta.get("anime", false)) else _human_mats(m)
	for q: Array in m.parts:
		var mi := MeshInstance3D.new()
		mi.name = q[0]
		mi.mesh = q[1]
		mi.skin = Build.skin(who, q[2], meta.joints)
		mi.skeleton = NodePath("..")
		mi.material_override = mats.get(q[0])
		mi.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, height + 0.6, 1.8))
		if not str(q[0]) in ["head", "skin", "bare", "hair", "cloth"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(q[0]) in ["white", "iris", "line", "brow", "mouth"]:
			mi.lod_bias = 8.0                               # 眼睛、眉、嘴合起来才几千面，手机档一减眼睛就成了白的
		elif (_packs.get(q[0], {}) as Dictionary).has("near") and not str(q[0]) in ["skin", "cloth"]:
			mi.lod_bias = 2.5                               # 脸先别省：面本来就不多，省下去轮廓会见棱见角
		elif str(q[0]) == "cloth" and bool(look.get("thrift", false)):
			mi.lod_bias = 0.5                               # 手机上的街坊衣服早一级省面，看不出来
		elif str(q[0]) == "cloth":
			mi.lod_bias = 1.5                               # 主角的衣服晚一级省：再早大衣扣子会没
		_worn[q[0]] = _worn.get(q[0], []) + [mi]
		_skel.add_child(mi)
	if not m.hair.is_empty() and not mats.has("locks"):
		_wear_hair(m.hair, big * k, m.cloth.get("under", []) if not m.has("friend") or not m.friend.bare else [])
	if not (m.get("extra", {}) as Dictionary).is_empty():      # 自己的眼镜、草帽
		var own := _toon(Color.WHITE)
		own.set_shader_parameter("pal", m.extra.pal)
		own.set_shader_parameter("prop", 0.0)
		var worn := _mesh(j.head, m.extra.mesh, own)
		worn.name = "extra"
		worn.basis = (_twist.head as Basis).inverse().scaled(Vector3.ONE * big * k)
	if _fit.flat and wearing.ends_with("_swim") and not m.hair.is_empty():
		var at := Vector3.ZERO            # 头的关节在模型里的位置
		for b: String in ["root", "hips", "spine", "chest", "neck", "head"]:
			at += Vector3(meta.joints[b][0], meta.joints[b][1], meta.joints[b][2])
		var tint := _toon(Color.WHITE)
		var cols := PackedVector3Array()
		cols.resize(16)
		cols.fill(_vec("#23262E"))
		cols[0] = _vec("#1E8F80" if role == "qing" else "#D9485F")
		tint.set_shader_parameter("pal", cols)
		tint.set_shader_parameter("prop", 0.0)
		goggles = Goggles.new()
		goggles.name = "goggles"
		goggles.basis = (_twist.head as Basis).inverse().scaled(Vector3.ONE * big * k)
		(j.head as Node3D).add_child(goggles)
		goggles.fit(wearing, _worn.white[0].mesh, _worn.head[0].mesh, m.hair.mesh, at, tint)
	if mats.has("cloth"):
		hem = Hem.new()
		hem.mat = mats.cloth
		if float(m.cloth.skirt) > 0.0:
			hem.thick = float(_spec.leg_r) + 0.004
			hem.long = float(m.cloth.skirt)


## under 是这一身戴着帽子：帽口以上的头发压进帽子里（见 hair_card.gdshaderinc）
func _wear_hair(h: Dictionary, big := 1.0, under := []) -> void:
	# 两遍：第一遍实的，写深度；第二遍补上半透明的边
	var solid := ShaderMaterial.new()
	solid.shader = load("res://shaders/3d/hair_card.gdshader")
	var soft := ShaderMaterial.new()
	soft.shader = load("res://shaders/3d/hair_card_soft.gdshader")
	solid.next_pass = soft
	for mat: ShaderMaterial in [solid, soft]:
		mat.set_shader_parameter("cards", h.cards)
		if not under.is_empty():
			mat.set_shader_parameter("hat", Vector3(under[0], under[1], under[2]))
		for k: String in h.tones:
			mat.set_shader_parameter(k, _vec(h.tones[k]))
	var mi := MeshInstance3D.new()
	mi.name = "hair"
	mi.mesh = h.mesh
	mi.material_override = solid
	mi.basis = (_twist.head as Basis).inverse().scaled(Vector3.ONE * big)   # 关节是掰直的，头发按网格的朝向长
	mi.extra_cull_margin = 0.4
	_worn["hair"] = [mi]
	(j.head as Node3D).add_child(mi)
	hair = Hair.new()
	hair.mats = [solid, soft]
	hair.mesh = mi


## 新底模各块网格用什么材质：{网格名: 材质}
func _human_mats(m: Dictionary) -> Dictionary:
	var meta: Dictionary = m.meta
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/3d/human_skin.gdshader")
	for k: String in ["skin", "normal", "mask"]:
		skin.set_shader_parameter(k + "_tex", m["tex_" + k])
	if m.lut != null:
		skin.set_shader_parameter("lut", m.lut)
	var plain := func(tone: Vector3) -> ShaderMaterial:
		var f: ShaderMaterial = skin.duplicate()
		f.set_shader_parameter("plain", true)
		f.set_shader_parameter("tone", tone)
		return f
	var eye := ShaderMaterial.new()
	eye.shader = load("res://shaders/3d/human_eye.gdshader")
	eye.set_shader_parameter("iris_a", _vec(meta.iris[0]))
	eye.set_shader_parameter("iris_b", _vec(meta.iris[1]))
	if meta.has("iris_r"):
		eye.set_shader_parameter("iris_r", float(meta.iris_r))
	var lash := ShaderMaterial.new()
	lash.shader = load("res://shaders/3d/human_lash.gdshader")
	var inside := func(tone: Vector3, push: float, deep: float) -> ShaderMaterial:
		var f := ShaderMaterial.new()
		f.shader = load("res://shaders/3d/human_mouth.gdshader")
		f.set_shader_parameter("tone", tone)
		f.set_shader_parameter("push", push)
		f.set_shader_parameter("deep", deep)
		return f
	var teeth: ShaderMaterial = inside.call(Vector3(0.95, 0.90, 0.83), 0.0, 0.28)
	teeth.set_shader_parameter("teeth", true)
	var mats := {"head": skin, "skin": plain.call(_vec(meta.skin)), "eyes": eye, "lash": lash,
		"mouth": inside.call(Vector3(0.34, 0.12, 0.13), 0.010, 0.75), "teeth": teeth}
	# 描边：近看几乎没有，站进场景里才和墙、柜台的墨线接得上。肤色的线是褐的，不是黑的；
	# 往后让一厘米，脖子接缝那儿两块皮之间的细缝就露它，不露一串黑点
	mats.skin.set_shader_parameter("tone", _vec(meta.skin))
	skin.set_shader_parameter("tone", _vec(meta.skin))
	skin.next_pass = _line_mat(false, 0.26, Color("#7E5246"))
	(skin.next_pass as ShaderMaterial).set_shader_parameter("sink", 0.012)
	mats.skin.next_pass = skin.next_pass
	mats.bare = mats.skin
	lash.next_pass = _line_mat(false, 0.30, Color("#1C1214"))
	(lash.next_pass as ShaderMaterial).next_pass = null
	_dress(m, mats)
	return mats


## 日漫脸（docs/CHARACTERS.md 第三套）：皮肤一刀明暗，眼白、虹膜、眼线、睫毛、眉各一层
func _anime_mats(m: Dictionary) -> Dictionary:
	_anime = true
	var look_: Dictionary = m.meta.look
	var make := func(file: String, args: Dictionary, order := 0) -> ShaderMaterial:
		var f := ShaderMaterial.new()
		f.shader = load("res://shaders/3d/%s.gdshader" % file)
		for k: String in args:
			f.set_shader_parameter(k, args[k])
		f.render_priority = order
		return f
	var tone := _vec(look_.skin)
	var skin: ShaderMaterial = make.call("anime_skin", {"tone": tone, "skin_tex": m.tex_skin, "mask_tex": m.tex_mask})
	var limb: ShaderMaterial = make.call("anime_skin", {"tone": tone, "body": true})
	var ink: Texture2D = m.tex_ink
	var dark := _vec(Color(str(look_.hair)).darkened(0.45))
	var line := {"ink_tex": ink, "col": dark}
	var mats := {"head": skin, "skin": limb, "white": make.call("anime_white", {}), "iris": make.call("anime_eye", {"iris_tex": m.tex_iris, "lid": m.get("lid", 0.9), "ripe": {"middle": 0.3, "old": 0.8}.get(stage, 0.0)}, 3),
		"line": make.call("anime_ink", line.merged({"pick": Vector3(1, 0, 0), "thin_warm": 0.75}), 4), "lash": make.call("anime_ink", line.merged({"pick": Vector3(0, 1, 0)}), 5),
		"brow": make.call("anime_ink", {"ink_tex": ink, "pick": Vector3(0, 0, 1), "col": _vec(look_.brow)}, 5),
		"mouth": make.call("anime_mouth", {})}
	# 眉眼透过刘海再画一遍（anime_over.gdshaderinc）
	_seen = []
	for part: String in ["white", "iris", "line", "lash", "brow"]:
		var base: ShaderMaterial = mats[part]
		var over := base.duplicate() as ShaderMaterial
		over.shader = load("res://shaders/3d/%s_over.gdshader" % base.shader.resource_path.get_file().get_basename())
		over.render_priority = {"white": 1, "iris": 2}.get(part, 6)  # 透出来的眼白、虹膜垫在本来那份底下，没被挡的地方颜色不变
		base.next_pass = over
		if part in ["white", "iris"]:
			_seen.append(over)
	if m.has("locks"):
		mats.locks = _hair_mat({"hair": look_.hair, "hair_dark": Color(str(look_.hair)).darkened(0.45), "shine": Color(str(look_.hair)).lightened(0.35)})
		if str(look.get("model", "")).get_slice("@", 0) in ["folk_grandpa", "folk_uncle"]:
			var bald := _vec(look_.skin)
			mats.locks.set_shader_parameter("thin", Vector4(bald.x, bald.y, bald.z, 1.0))
			mats.locks.next_pass.set_shader_parameter("col", _vec(Color(str(look_.hair)).darkened(0.15)))      # 描边也淡下来，不然一排尖还是勾出来了
	skin.next_pass = _line_mat(false, 0.40, Color("#6A3A34"))
	(skin.next_pass as ShaderMaterial).set_shader_parameter("sink", 0.010)
	(skin.next_pass as ShaderMaterial).set_shader_parameter("cut", 1.0)
	limb.next_pass = skin.next_pass
	mats.bare = limb
	skin_mat = skin
	_limb_mat = limb
	eye_mat = mats.iris
	_dress(m, mats)
	return mats


## 太阳照在皮肤上收几成（look3d.gd 的 sun_skin），脸和手一起。四面走的街多给两份，是补光和轮廓光的（town_skin）；没给就跟太阳一样
func sunlit(k: Array) -> void:
	for mat: ShaderMaterial in [skin_mat, _limb_mat]:
		if mat != null:
			mat.set_shader_parameter("sun_skin", k[0])
			mat.set_shader_parameter("sun_shade", k[1])
			mat.set_shader_parameter("fill_skin", k[2 % k.size()])
			mat.set_shader_parameter("fill_shade", k[3 % k.size()])


## 后背的褶子照这一刻的拧劲和胳膊走（back_folds.gdshaderinc）。k 画几成，0 就不算了
func _fold_back(k: float) -> void:
	var mat: ShaderMaterial = (_worn.cloth[0] as MeshInstance3D).material_override
	var chest: Node3D = j.chest
	if k > 0.0:
		mat.set_shader_parameter("back_at", (chest.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * height), Vector3.ZERO)).affine_inverse())
	var twist := ((j.spine as Node3D).rotation.y + chest.rotation.y) / 0.15
	mat.set_shader_parameter("back_pull", Vector4(clampf(twist, -1.0, 1.0), clampf(-(j.sh_l as Node3D).rotation.x / 0.45, 0.0, 1.0), clampf(-(j.sh_r as Node3D).rotation.x / 0.45, 0.0, 1.0), k))


func _dress(m: Dictionary, mats: Dictionary) -> void:
	if not m.cloth.is_empty():
		mats.cloth = ShaderMaterial.new()
		mats.cloth.shader = load("res://shaders/3d/cloth.gdshader")
		mats.cloth.set_shader_parameter("baked", m.cloth.baked)
		var pal := BASE_PAL.duplicate()
		pal.merge(m.cloth.pal, true)
		if role == "folk":
			pal.merge(look.get("pal", {}), true)  # 街坊一个模子好几个人，靠颜色分（stage3d.gd 的 FOLK_LOOK）
		_dye(mats.cloth, pal, m.cloth.weave)
		var line := _line_mat(false, 0.62)
		mats.cloth.next_pass = line
		while line != null:                             # 描边跟着下摆一起晃
			line.set_shader_parameter("hem", 1.0)
			line = line.next_pass


## 颜色和料子按格子（SLOTS）喂给衣服的材质
static func _dye(mat: ShaderMaterial, pal: Dictionary, weave: Dictionary) -> void:
	var cols := PackedVector3Array()
	var kinds := PackedInt32Array()
	for s: String in SLOTS:
		cols.append(_vec(pal.get(s, pal.get({"stripe": "top", "trim": "top", "extra": "accent", "extra2": "accent"}.get(s, "ink"), "#14121A"))))
		kinds.append(maxi(0, WEAVES.find(str(weave.get(s, "")))))
	mat.set_shader_parameter("pal", cols)
	mat.set_shader_parameter("weave", kinds)


func _assemble(m: Dictionary) -> void:
	var meta: Dictionary = m.meta
	_spec = meta.spec.duplicate()
	var at: Dictionary = meta.joints
	var want: float = float(look.get("height", HEIGHT[stage] - (0.06 if role == "mei" else 0.0)))
	# 街坊同一个模型高矮差一点：整个人按比例缩放
	var k: float = want / float(_spec.height)
	if absf(k - 1.0) > 0.001:
		for key in _spec:
			if _spec[key] is float and key != "depth":
				_spec[key] *= k
	height = want
	_hip_y = _spec.hip_y
	for b in m.bones:
		var name: String = b[0]
		var parent: Node3D = self if int(b[1]) < 0 else j[m.bones[int(b[1])][0]]
		var p: Array = at[name]
		_bones.append(_joint(name, parent, Vector3(p[0], p[1], p[2]) * k))
	_shadow = Kit.blob_shadow(_spec.sh_half * 4.0, _spec.sh_half * 2.4, 0.55)
	add_child(_shadow)
	# 身子
	_skel = Skeleton3D.new()
	_skel.name = "skeleton"
	add_child(_skel)
	for b in m.bones:
		var i := _skel.add_bone(b[0])
		if int(b[1]) >= 0:
			_skel.set_bone_parent(i, int(b[1]))
	var pal := {}
	pal.merge(BASE_PAL)
	pal.merge(meta.get("pal", {}), true)
	pal.merge(look.get("pal", {}), true)
	var skin := Color(str(look.get("skin", pal.skin)))
	pal.skin = skin.to_html(false)
	var cols: Array[Color] = []
	for s in SLOTS:
		cols.append(Color(str(pal.get(s, pal.get({"stripe": "top", "trim": "top", "extra": "accent", "extra2": "accent"}.get(s, "ink"), "#14121A")))))
	var bm := ShaderMaterial.new()
	bm.shader = BODY
	var arr := PackedVector3Array()
	for c in cols:
		arr.append(Vector3(c.r, c.g, c.b))
	bm.set_shader_parameter("pal", arr)
	var cloth := PackedInt32Array()
	for s in SLOTS:
		cloth.append(maxi(0, WEAVES.find(str(meta.get("weave", {}).get(s, "")))))
	bm.set_shader_parameter("weave", cloth)
	bm.next_pass = _line_mat(true)
	var body := MeshInstance3D.new()
	body.name = "body"
	body.mesh = m.body
	body.skin = m.skin
	body.skeleton = NodePath("..")
	body.material_override = bm
	body.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9) * k, Vector3(1.8, height + 0.6, 1.8))
	_skel.add_child(body)
	_skel.scale = Vector3.ONE * k
	# 头
	var hc: Array = _spec.head_c
	var pivot := Vector3(hc[0], hc[1], hc[2]) * k
	face_mat = _face_mat(m, skin, pal)
	var face := _mesh(j.head, m.face, face_mat, pivot)
	face.name = "face"
	face.scale = Vector3.ONE * k
	var hair := _mesh(j.head, m.hair, _hair_mat(pal), pivot)
	hair.name = "hair"
	hair.scale = Vector3.ONE * k
	var tp: Dictionary = meta.get("tails", {})
	for key in m.tails:
		var p: Array = tp[key]
		var piv := Vector3(p[0], p[1], p[2]) * k
		var t := _mesh(j.head, m.tails[key], _hair_mat(pal, piv / k), pivot + piv)
		t.name = key
		t.scale = Vector3.ONE * k
		_tails.append([t, signf(piv.x) if absf(piv.x) > 0.02 else 0.0])


## 描边排在半透明那一队的最前头：不透明的都画完了就轮到它，玻璃、薄气、眼睛再盖上来
const LINE_FIRST := -20


## 拍照的景深要读深度，那时候描边得算不透明的，不然人的边会跟着背景虚掉（photo_rig3d.gd 开关）。under 底下的人都换
static func solid_lines(on: bool, under: Node) -> void:
	_solid = on
	for mi: MeshInstance3D in under.find_children("*", "MeshInstance3D", true, false):
		var m: Material = mi.material_override
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader in [LINE, LINE_SOLID]:
				(m as ShaderMaterial).shader = LINE_SOLID if on else LINE
			m = m.next_pass


func _line_mat(body: bool, scale := 1.0, col := Color("#14121A")) -> ShaderMaterial:
	var o := ShaderMaterial.new()
	o.shader = LINE_SOLID if _solid else LINE
	o.render_priority = LINE_FIRST
	o.set_shader_parameter("body", 1.0 if body else 0.0)
	o.set_shader_parameter("scale", scale)
	o.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
	if role != "qing" and role != "mei":
		o.set_shader_parameter("width", 0.0045)  # 街坊的线细一档
		o.set_shader_parameter("px", Vector2(1.2, 4.0))
	elif not _anime:  # 日漫脸那套不要外头那圈浅边：远看像印歪了
		var cut := ShaderMaterial.new()
		cut.shader = o.shader
		cut.render_priority = LINE_FIRST
		cut.set_shader_parameter("rim", 0.55)
		cut.set_shader_parameter("body", 1.0 if body else 0.0)
		cut.set_shader_parameter("col", Vector3(0.62, 0.58, 0.58))
		o.next_pass = cut
	return o


static func _vec(c: Variant) -> Vector3:
	var q := c as Color if c is Color else Color(str(c))
	return Vector3(q.r, q.g, q.b)


func _hair_mat(pal: Dictionary, shift := Vector3.ZERO) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HAIR
	m.set_shader_parameter("base", _vec(pal.get("hair", "#1D1C28")))
	m.set_shader_parameter("dark", _vec(pal.get("hair_dark", "#100F17")))
	m.set_shader_parameter("shine", _vec(pal.get("shine", "#3C5A66")))
	m.set_shader_parameter("radius", float(_spec.hr))
	m.set_shader_parameter("shift", shift)
	m.next_pass = _line_mat(false, 0.62)
	m.next_pass.set_shader_parameter("col", _vec(pal.get("hair_dark", "#100F17")))  # 发束之间用头发自己的深色勾，不用黑墨，不然一头黑线
	_hair_mats.append(m)
	_hair_mats.append(m.next_pass)
	if m.next_pass.next_pass != null:
		_hair_mats.append(m.next_pass.next_pass)
	return m


func _face_mat(m: Dictionary, skin: Color, pal: Dictionary) -> ShaderMaterial:
	var f := ShaderMaterial.new()
	f.shader = FACE
	var folk := role != "qing" and role != "mei"
	var kind: Dictionary = FACES["%s_%s" % ["girl" if _girl() else "boy", stage]]
	for k in kind:
		f.set_shader_parameter(k, kind[k])
	f.set_shader_parameter("skin", _vec(skin))
	f.set_shader_parameter("fringe", m.fringe)
	var iris: Array = IRIS.get(role, IRIS.folk)
	f.set_shader_parameter("iris_dark", _vec(iris[0]))
	f.set_shader_parameter("iris_light", _vec(iris[1]))
	var brow := Color(str(pal.get("hair", "#1D1C28")))
	f.set_shader_parameter("brow_col", _vec(brow.darkened(0.35 if brow.v > 0.4 else 0.0)))
	f.set_shader_parameter("mole", 1.0 if role == "mei" and stage != "childhood" else 0.0)
	f.set_shader_parameter("plain", 1.0 if folk else 0.0)
	f.next_pass = _line_mat(false, 0.55)
	(f.next_pass as ShaderMaterial).set_shader_parameter("face", 1.0)
	return f


func _joint(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	j[name] = n
	return n


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## 手上的小东西：和人同一套硬边明暗，纯一个颜色
func _toon(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BODY
	var arr := PackedVector3Array()
	arr.resize(16)
	arr.fill(Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("pal", arr)
	m.set_shader_parameter("prop", 1.0)
	m.next_pass = _line_mat(false, 0.7)
	return m


## 手上的东西：用到哪样搭哪样，都挂在 root 上（motion3d 先定东西在哪，手再去够）。原点是手攥着、捏着的地方。
func _build_prop(kind: String) -> void:
	var H := height
	var n := Node3D.new()
	n.name = kind
	(j.root as Node3D).add_child(n)
	props[kind] = n
	if Street.build(self, kind, n) or Now.build(self, kind, n):
		_layers(n)
		return
	if Rank.build(self, kind, n):      # 生手和高手的那几样（rank3d.gd）；一般的照下面搭
		_layers(n)
		return
	match kind:
		"book":
			# 摊开的书：书页朝 -Z（朝着看书的人）
			var k: float = _spec.hr / 0.13
			for sg: float in [1.0, -1.0]:
				var leaf := Basis(Vector3.UP, sg * 0.24)
				_mesh(n, Kit.box(Vector3(0.108, 0.155, 0.006) * k), _toon(Color("#A8483A")), leaf * Vector3(sg * 0.054, 0, 0.004) * k, Vector3(0, sg * 0.24, 0))
				_mesh(n, Kit.box(Vector3(0.100, 0.147, 0.010) * k), _toon(Color("#F2EBDC")), leaf * Vector3(sg * 0.051, 0, -0.002) * k, Vector3(0, sg * 0.24, 0))
			var page := Node3D.new()      # 正在翻的那一页（_place_props 转它）
			page.name = "leaf"
			page.position.z = -0.006 * k
			page.visible = false
			n.add_child(page)
			_mesh(page, Kit.box(Vector3(0.098, 0.145, 0.0012) * k), _toon(Color("#FBF6EA")), Vector3(-0.050, 0, 0) * k)
		"pad":
			_mesh(n, Kit.box(Vector3(0.115, 0.155, 0.008) * H), _toon(Color("#C9A46A")))
			_mesh(n, Kit.box(Vector3(0.106, 0.146, 0.008) * H), _toon(Color("#F2EBDC")), Vector3(0, 0, -0.002) * H)
		"pen":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.050, 0) * H, Vector3(0, 0.050, 0) * H]), 0.0045 * H, 6, 0.0035 * H), _toon(Color("#3A2A28")))
		"bowl":
			_mesh(n, Kit.loft([[0.0, 0.020, 0.020], [0.012, 0.034, 0.034], [0.036, 0.043, 0.043]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 16, true, false), _toon(Color("#EDEBE4")))
			_mesh(n, Kit.loft([[0.028, 0.0395, 0.0395], [0.036, 0.018, 0.018], [0.038, 0.0, 0.0]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 12, false, false), _toon(Color("#F6F1E6")))
		"sticks":
			for x: float in [-0.004, 0.004]:
				_mesh(n, Kit.tube(PackedVector3Array([Vector3(x, 0.040, 0) * H, Vector3(x * 0.4, -0.108, 0) * H]), 0.0032 * H, 5, 0.0022 * H), _toon(Color("#8E5B3A")))
		"spatula":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.045, 0) * H, Vector3(0, -0.075, 0) * H]), 0.0052 * H, 6, 0.0042 * H), _toon(Color("#7A4E2E")))
			_mesh(n, Kit.box(Vector3(0.036, 0.046, 0.004) * H), _toon(Color("#A9AEB8")), Vector3(0, -0.095, 0) * H)
		"baton":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.018, 0) * H, Vector3(0, -0.17, 0) * H]), 0.0036 * H, 5, 0.0016 * H), _toon(Color("#F2EBDC")))
		"broom":
			# 高粱苗扎的扫帚：把儿在手里，头到地
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.22, 0) * H, Vector3(0, -0.24, 0) * H]), 0.0068 * H, 6), _toon(Color("#B98C58")))
			_mesh(n, Kit.loft([[-0.375, 0.062, 0.020], [-0.30, 0.044, 0.018], [-0.235, 0.012, 0.012]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 12, true, true), _toon(Color("#C9A15A")))
			_mesh(n, Kit.loft([[-0.262, 0.028, 0.017], [-0.250, 0.023, 0.016]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 12, true, true), _toon(Color("#A8432F")))
		"knit":
			# 织了一半的毛衣片，挂在两根竹针上
			_mesh(n, Kit.box(Vector3(0.085, 0.100, 0.007) * H), _toon(Color("#B65B4E")), Vector3(0, -0.052, 0.006) * H, Vector3(0.18, 0, 0))
			_mesh(n, Kit.box(Vector3(0.087, 0.012, 0.009) * H), _toon(Color("#E9DCC0")), Vector3(0, -0.075, 0.002) * H, Vector3(0.18, 0, 0))
			for sg: float in [1.0, -1.0]:
				_mesh(n, Kit.tube(PackedVector3Array([Vector3(sg * 0.075, -0.012, -0.006) * H, Vector3(-sg * 0.045, 0.030, 0.014) * H]), 0.0026 * H, 5), _toon(Color("#D9B777")))
		"fan":
			# 蒲扇：把儿在手里，扇面朝上
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.030, 0) * H, Vector3(0, 0.075, 0) * H]), 0.0055 * H, 6), _toon(Color("#9A7440")))
			_mesh(n, Kit.ellipsoid(Vector3(0.078, 0.070, 0.0035) * H, 16, 8), _toon(Color("#D8BC7C")), Vector3(0, 0.125, 0) * H)
			_mesh(n, Kit.ellipsoid(Vector3(0.006, 0.066, 0.0050) * H, 8, 6), _toon(Color("#B08E50")), Vector3(0, 0.122, 0) * H)
		"flyer":
			_mesh(n, Kit.box(Vector3(0.068, 0.096, 0.0022) * H), _toon(Color("#F2EBDC")), Vector3(0.012, 0.036, 0) * H)
			_mesh(n, Kit.box(Vector3(0.054, 0.024, 0.0034) * H), _toon(Color("#D9485F")), Vector3(0.012, 0.062, 0) * H)
		"camera":
			_mesh(n, Kit.box(Vector3(0.078, 0.046, 0.026) * H), _toon(Color("#2B2A33")))
			_mesh(n, Kit.box(Vector3(0.079, 0.012, 0.027) * H), _toon(Color("#C9CBD0")), Vector3(0, 0.020, 0) * H)
			_mesh(n, Kit.box(Vector3(0.024, 0.012, 0.022) * H), _toon(Color("#C9CBD0")), Vector3(0, 0.030, 0) * H)
			var lens := _mesh(n, Kit.loft([[0.0, 0.017, 0.017], [0.026, 0.015, 0.015], [0.027, 0.0, 0.0]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 14, false, false), _toon(Color("#45424F")), Vector3(0, -0.003, 0.012) * H)
			lens.rotation.x = PI / 2.0
		"box":
			_mesh(n, Kit.box(Vector3(0.225, 0.15, 0.165) * H), _toon(Color("#B48A5A")))
			_mesh(n, Kit.box(Vector3(0.227, 0.152, 0.026) * H), _toon(Color("#D9C08E")))
		"rod":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.07, -0.14), Vector3.ZERO, Vector3(0, 0.36, 0.52), Vector3(0, 0.60, 1.12)]), 0.012, 6, 0.004), _toon(Color("#6B4A2B")))
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.60, 1.12), Vector3(0, 0.10, 1.22), Vector3(0, -0.62, 1.24)]), 0.0022, 4), _toon(Color("#F6F1E6")))
		"wrench":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0, 0.012) * H, Vector3(0, 0, -0.115) * H]), 0.0075 * H, 6), _toon(Color("#8C93A0")))
			_mesh(n, Kit.box(Vector3(0.014, 0.034, 0.030) * H), _toon(Color("#8C93A0")), Vector3(0, 0, 0.010) * H)
		"pan":
			_mesh(n, Kit.loft([[-0.012, 0.055, 0.055], [0.016, 0.082, 0.082]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 18, true, false), _toon(Color("#2A2830")))
			_mesh(n, Kit.loft([[0.006, 0.068, 0.068], [0.010, 0.0, 0.0]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 14, false, false), _toon(Color("#E0A24A")))
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0.070, 0.012, -0.022) * H, Vector3(0.165, 0.024, -0.060) * H]), 0.0085 * H, 6), _toon(Color("#5A3A2A")))
		"scoop":
			# 小铲子：把儿朝上攥着，铲头往前往下
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.030, -0.012) * H, Vector3(0, -0.050, 0.020) * H]), 0.0070 * H, 6), _toon(Color("#D9485F")))
			_mesh(n, Kit.box(Vector3(0.050, 0.066, 0.005) * H), _toon(Color("#D9485F")), Vector3(0, -0.080, 0.032) * H, Vector3(-0.38, 0, 0))
			for x: float in [-0.024, 0.024]:
				_mesh(n, Kit.box(Vector3(0.004, 0.060, 0.016) * H), _toon(Color("#D9485F")), Vector3(x, -0.078, 0.038) * H, Vector3(-0.38, 0, 0))
		"ring":
			var loop_pts := PackedVector3Array()
			for i in 21:
				loop_pts.append(Vector3(cos(i * TAU / 20.0), 0, sin(i * TAU / 20.0)) * 0.058 * H)
			_mesh(n, Kit.tube(loop_pts, 0.0046 * H, 6), _toon(Color("#C99A4B")))
		"cup":
			_mesh(n, Kit.loft([[-0.030, 0.022, 0.022], [0.030, 0.029, 0.029]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 16, true, false), _toon(Color("#F2EFE6")))
			_mesh(n, Kit.loft([[0.006, 0.0262, 0.0262], [0.014, 0.0272, 0.0272]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 16, false, false), _toon(Color("#2E8B7A")))
			_mesh(n, Kit.loft([[0.022, 0.0265, 0.0265], [0.023, 0.0, 0.0]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 14, false, false), _toon(Color("#EADFC4")))
		"candy":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.045, 0) * H, Vector3(0, 0.080, 0) * H]), 0.0034 * H, 5), _toon(Color("#D9B777")))
			for q: Array in [[0.0, 0.125, 0.0, 0.058], [-0.030, 0.110, 0.010, 0.040], [0.032, 0.115, -0.006, 0.042], [0.006, 0.165, 0.004, 0.042], [0.0, 0.110, 0.030, 0.038]]:
				_mesh(n, Kit.ellipsoid(Vector3(q[3], q[3] * 0.92, q[3]) * H, 12, 8), _toon(Color("#F3B6C4")), Vector3(q[0], q[1], q[2]) * H)
		"huqin":
			# 二胡：六角琴筒、细长琴杆、两个弦轴、弯琴头
			_mesh(n, Kit.loft([[-0.048, 0.030, 0.030], [0.030, 0.027, 0.027]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 6, true, true), _toon(Color("#5A2E22")), Vector3(0, 0.026, 0) * H, Vector3(PI / 2.0, 0, 0))
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.0, 0) * H, Vector3(0, 0.40, 0) * H, Vector3(0, 0.430, -0.012) * H, Vector3(0, 0.440, -0.034) * H]), 0.0058 * H, 6), _toon(Color("#6B3A28")))
			for y: float in [0.335, 0.372]:
				_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, y, 0.008) * H, Vector3(0, y, -0.052) * H]), 0.0050 * H, 6), _toon(Color("#3A2A28")))
			for x: float in [-0.002, 0.002]:
				_mesh(n, Kit.tube(PackedVector3Array([Vector3(x, 0.052, 0.024) * H, Vector3(x, 0.350, 0.008) * H]), 0.0008 * H, 4), _toon(Color("#E9DCC0")))
		"bow":
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.012, 0) * H, Vector3(0, -0.16, -0.012) * H, Vector3(0, -0.33, 0) * H]), 0.0032 * H, 5), _toon(Color("#B98C58")))
			_mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.0, 0.010) * H, Vector3(0, -0.33, 0.003) * H]), 0.0014 * H, 4), _toon(Color("#F6F1E6")))
		"stone":
			_mesh(n, Kit.loft([[-0.006, 0.014, 0.014], [0.006, 0.014, 0.014], [0.0062, 0.0, 0.0]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 12, true, false), _toon(Color("#E9D3A0")))
		"ball":
			var br := 0.11 * H / 1.6 + 0.02
			_mesh(n, Kit.ellipsoid(Vector3.ONE * br, 16, 10), _toon(Color("#F6F3EC")))
			_mesh(n, Kit.ellipsoid(Vector3.ONE * br * 1.01, 6, 4), _toon(Color("#2B2A33"))).scale = Vector3(0.45, 0.45, 1.0)
			n.set_meta("r", br)
		"own_stool":
			# 马扎：两副交叉的木腿、一块帆布面；高矮由 _place_own 压
			var w := 0.105 * 1.6
			var d := 0.085 * 1.6
			for x: float in [-w, w]:
				_mesh(n, Kit.tube(PackedVector3Array([Vector3(x, 0.0, -d), Vector3(x, 0.96, d)]), 0.013, 6), _toon(Color("#8A5A34")))
				_mesh(n, Kit.tube(PackedVector3Array([Vector3(x * 0.88, 0.0, d), Vector3(x * 0.88, 0.96, -d)]), 0.013, 6), _toon(Color("#8A5A34")))
			_mesh(n, Kit.box(Vector3(w * 2.15, 0.05, d * 2.1)), _toon(Color("#5B6B4E")), Vector3(0, 0.965, 0))
		"own_typer", "own_organ":
			var organ := kind == "own_organ"
			var legs := Node3D.new()
			legs.name = "legs"
			n.add_child(legs)
			var top := Node3D.new()
			top.name = "top"
			n.add_child(top)
			var wide := 0.62 if organ else 0.52
			var wood := _toon(Color("#5E3A28") if organ else Color("#9A7048"))
			if organ:
				# 脚踏风琴：两块侧板、后背板、键盘、谱架
				for x: float in [-1.0, 1.0]:
					_mesh(legs, Kit.box(Vector3(0.028, 0.96, 0.24)), wood, Vector3(x * wide * 0.5, 0.48, 0.12))
				_mesh(legs, Kit.box(Vector3(wide, 0.90, 0.02)), wood, Vector3(0, 0.50, 0.17))
				_mesh(top, Kit.box(Vector3(wide + 0.05, 0.035, 0.15)), wood, Vector3(0, -0.030, 0.02))
				_mesh(top, Kit.box(Vector3(wide - 0.03, 0.014, 0.10)), _toon(Color("#F2ECDD")), Vector3(0, -0.006, 0.0))
				var dark := _toon(Color("#2A2430"))
				for i in 26:
					if i % 7 != 2 and i % 7 != 6:
						_mesh(top, Kit.box(Vector3(0.010, 0.010, 0.055)), dark, Vector3((i - 12.5) * (wide - 0.05) / 26.0 + 0.010, 0.005, 0.022))
				_mesh(top, Kit.box(Vector3(wide + 0.05, 0.10, 0.12)), wood, Vector3(0, 0.025, 0.15))
				# 谱子：两张纸靠在谱架上
				for x: float in [-1.0, 1.0]:
					_mesh(top, Kit.box(Vector3(0.105, 0.150, 0.003)), _toon(Color("#F6F1E6")), Vector3(x * 0.054, 0.145, 0.112), Vector3(0.24, x * 0.06, 0))
			else:
				for x: float in [-1.0, 1.0]:
					for z: float in [0.0, 1.0]:
						_mesh(legs, Kit.box(Vector3(0.026, 0.97, 0.026)), wood, Vector3(x * wide * 0.46, 0.485, -0.04 + z * 0.28))
				_mesh(top, Kit.box(Vector3(wide, 0.022, 0.38)), wood, Vector3(0, -0.032, 0.10))
				# 打字机：键盘一阶阶上去，后头滚筒夹着一张纸
				var body := _toon(Color("#3D5A57"))
				_mesh(top, Kit.box(Vector3(0.25, 0.022, 0.10)), body, Vector3(0, -0.012, 0.0))
				_mesh(top, Kit.box(Vector3(0.27, 0.060, 0.11)), body, Vector3(0, 0.008, 0.105))
				for row in 3:
					_mesh(top, Kit.box(Vector3(0.215, 0.008, 0.017)), _toon(Color("#EFE6D2")), Vector3(0, 0.002 + row * 0.004, -0.026 + row * 0.026))
				_mesh(top, Kit.tube(PackedVector3Array([Vector3(-0.165, 0.048, 0.115), Vector3(0.165, 0.048, 0.115)]), 0.016, 8), _toon(Color("#26242C")))
				_mesh(top, Kit.box(Vector3(0.17, 0.085, 0.004)), _toon(Color("#F6F1E6")), Vector3(0, 0.085, 0.128))
		"own_crate":
			# 倒扣的木箱，上头一张纸棋盘
			_mesh(n, Kit.box(Vector3(0.36, 0.95, 0.34)), _toon(Color("#A77B49")), Vector3(0, 0.475, 0))
			for y: float in [0.18, 0.52, 0.84]:
				_mesh(n, Kit.box(Vector3(0.366, 0.035, 0.346)), _toon(Color("#7D5730")), Vector3(0, y, 0))
			_mesh(n, Kit.box(Vector3(0.38, 0.02, 0.36)), _toon(Color("#B98C58")), Vector3(0, 0.955, 0))
			_mesh(n, Kit.box(Vector3(0.27, 0.01, 0.27)), _toon(Color("#F2EBDC")), Vector3(0, 0.972, 0))
			var men: Array[SurfaceTool] = []
			for k in 3:
				men.append(SurfaceTool.new())
				men[k].begin(Mesh.PRIMITIVE_TRIANGLES)
			Kit.chess_into(men[0], men[1], men[2], Vector3(0, 0.977, 0), 0.27)
			for k in 3:
				_mesh(n, men[k].commit(), _toon(Color(["#5a4632", "#ecd49c", "#a8452f"][k])))
		_:
			if kind in Ware.KINDS:
				Ware.build(self, kind, n)
			elif kind in Works.KINDS:
				Works.build(self, kind, n)
			elif kind in Brushes.KINDS:
				Brushes.build(self, kind, n)
			elif kind in Toys.KINDS:
				Toys.build(self, kind, n)
			else:
				Gear.build(self, kind, n)
	_layers(n)


## 只有主角独自淋雨时才搭个人伞。街坊、定妆照、标题画面都省下这套网格。
func _build_solo_umbrella() -> void:
	var s := _spec
	var hand: Node3D = j.hand_r
	var umb := Node3D.new()
	umb.name = "umbrella"
	umb.position = Vector3(0.0, -float(s.hand) * 0.4, 0.02)
	hand.add_child(umb)
	var ur: float = height * (0.37 if stage == "childhood" else 0.34)
	var uh: float = ur * 0.29
	var ulen: float = height * 0.49 + 0.16
	var shaft_pts := PackedVector3Array([
		Vector3(0.0, -0.10, -0.05),
		Vector3(0.0, -0.125, -0.025),
		Vector3(0.0, -0.10, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, ulen + 0.032, 0.0),
	])
	var h_col := Color("#2B6E68") if role == "qing" else (Color("#B44C62") if role == "mei" else Color("#7A6858"))
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = h_col
	h_mat.roughness = 0.58
	h_mat.metallic_specular = 0.25
	var h_mi := _mesh(umb, Kit.tube(shaft_pts, 0.0085, 6, 0.006), h_mat)
	h_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip_mi := _mesh(umb, Kit.ellipsoid(Vector3(0.014, 0.011, 0.014), 8, 5), h_mat, Vector3(0.0, ulen + 0.014, 0.0))
	tip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var canopy_rings: Array = [
		[ulen - uh, ur, ur],
		[ulen - uh * 0.60, ur * 0.84, ur * 0.84],
		[ulen - uh * 0.25, ur * 0.56, ur * 0.56],
		[ulen - uh * 0.04, ur * 0.20, ur * 0.20],
		[ulen, 0.014, 0.014],
	]
	var c_tint := Color(0.60, 0.85, 0.88, 0.72)
	if role == "mei":
		c_tint = Color(0.96, 0.72, 0.78, 0.74)
	elif role != "qing":
		c_tint = Color(0.82, 0.90, 0.95, 0.66)
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = c_tint
	c_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	c_mat.roughness = 0.26
	c_mat.metallic_specular = 0.35
	c_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var c_mi := _mesh(umb, Kit.loft(canopy_rings, 10, false, true), c_mat)
	c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rt := SurfaceTool.new()
	rt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub := Vector3(0.0, ulen - uh * 0.14, 0.0)
	for i in 10:
		var ang := TAU * float(i) / 10.0
		var mid_pt := Vector3(sin(ang) * ur * 0.56, ulen - uh * 0.25, cos(ang) * ur * 0.56)
		var rim_pt := Vector3(sin(ang) * ur, ulen - uh, cos(ang) * ur)
		Kit.tube_into(rt, PackedVector3Array([hub, mid_pt, rim_pt]), 0.0028, 4, 0.0020)
	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = Color("#E4E0D9")
	rib_mat.roughness = 0.42
	rib_mat.metallic = 0.25
	var rib_mi := _mesh(umb, rt.commit(), rib_mat)
	rib_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.umbrella = umb
	_layers(umb)
