extends RefCounted
## 站相：一个人不止一种站法。待机的时候（fidgets3d.gd）演完一出小动作，换一种站法接着站，重心也就跟着换了一条腿。
## 街上量过的一千八百多个站姿里，八成是重心压着一条腿，平均三十秒换一次（出处见 docs/MOTION.md「站」），所以这里的站法两条腿轮着压。
## 每一种都从本人平常的站姿上长出来（acting3d 的 _from），坐标、镜像的规矩和 acting3d.gd 一样：按脸朝右写，x 正数往外，_r 是靠镜头那边

## 谁会哪几种（平常那一种不列，永远在里头）
const OF := {
	"qing_childhood": ["akimbo", "nape", "wide"], "mei_childhood": ["clasp", "toes", "hem"],
	"qing_teen": ["nape", "straps", "tuck"], "mei_teen": ["bow", "elbow", "band"],
	"qing_young": ["arms", "neck", "sling"], "mei_young": ["arms", "clasp", "shoulder"],
	"qing_middle": ["akimbo", "wide", "arms"], "mei_middle": ["clasp", "arms", "hip"],
	"qing_old": ["muff", "chin", "back"], "mei_old": ["back", "waist"],
}

## 同岁的两个人并排，涂黑了分不清的几对：[小满的站法, 阿蘅的站法]。两张剪影重叠六成半以上算分不清（tools/shots/silhouette.gd 的线）
const ALIKE := {"young": [["", "clasp"]]}

var a: RefCounted   ## 演员（acting3d.gd 或它的子类）
var f: Node3D


func _init(actor: RefCounted) -> void:
	a = actor
	f = a.f


func key(name: String) -> Dictionary:
	return call("_" + name)


## 下一种：和刚才的不一样。冷了多半抱着胳膊
func next(was: String, rng: RandomNumberGenerator) -> String:
	var held: bool = f.bag != null and f.bag.holding()
	var list: Array = (f.bag.stands() if held else OF.get(f.role + "_" + f.stage, [])).duplicate()
	list.append("")
	list.erase(was)
	var other: Variant = _other()
	if other != null:
		list = list.filter(func(n: String) -> bool: return not alike(n, other))
	if list.is_empty():
		return ""
	if "arms" in list and str(f.air.get("season", "")) == "winter" and not bool(f.air.get("inside", false)) and rng.randf() < 0.5:
		return "arms"
	if was != "" and "" in list and rng.randf() < 0.30:
		return ""        # 平常那一种还是最常见
	return list[rng.randi() % list.size()]


## 旁边那位这会儿怎么站着；没人在旁边是 null
func _other() -> Variant:
	var o: Node3D = f.partner if is_instance_valid(f.partner) else null
	if o == null or o.muscles == null or not f.mate.is_finite() or o._actor() == null:
		return null
	return o._actor().deck.stand


## 自己换成 mine，和旁边那位的 theirs 像不像一个人照镜子
func alike(mine: String, theirs: String) -> bool:
	if mine == theirs:
		return mine != ""        # 平常那一种是各人自己的，本来就不一样
	return ([mine, theirs] if f.role == "qing" else [theirs, mine]) in ALIKE.get(f.stage, [])


func _girl() -> bool:
	return f.role == "mei"


func _of(change: Dictionary) -> Dictionary:
	return a._from(a.deck.home(), change)


## 重心压在远处那条腿上：胯往那边送，胸往回找，近处这条腿往前往外松着
func _far_leg(k := 1.0) -> Dictionary:
	var g := 1.25 if _girl() else 1.0
	return {"hips": Vector3(-0.03, 0.06, 0.105 * g * k), "spine": Vector3(-0.05, -0.02, -0.09 * g * k), "chest": Vector3(0.02, -0.10, -0.075 * g * k), "neck": Vector3(0.02, -0.08, 0.02), "head": Vector3(-0.01, -0.12, 0.05 * k),
		"x": 0.022 * k, "z": 0.034, "ft_l": [0.30 if _girl() else 0.40, 0.0, -0.010, 0.0, 0.14], "ft_r": [0.55 if _girl() else 1.05, 0.0, 0.060, 0.0, 0.34 if _girl() else 0.46]}


func _with(base: Dictionary, more: Dictionary) -> Dictionary:
	base.merge(more, true)
	return _of(base)


func _loose(out := 0.13) -> Dictionary:
	return {"sh": Vector3(0.05, 0.10, out + (0.05 if _girl() else 0.0)), "el": Vector3(-0.34, 0, -0.05), "hand": Vector3(-0.10, -0.25, -0.05), "grip": "soft" if _girl() else "relax"}


func _on_hip() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {"on": "hips", "at": Vector3(hip * 1.06 + 0.004, 0.072 * f.height, hip * 0.10), "fd": Vector3(-0.35, -0.42, 0.85), "pn": Vector3(-1, -0.25, -0.2), "pl": Vector3(1.0, 0.0, -0.45), "point": "palm", "grip": "drape"}


func _fold(up: float, over: float) -> Dictionary:
	var H: float = f.height
	return {"on": "hips", "at": Vector3(0.010 * H, up * H, float(f._spec.hip_half) + (0.044 + over) * H), "fd": Vector3(-0.90, -0.42, 0.10), "pn": Vector3(-0.05, 0.12, -1.0), "pl": Vector3(1.0, -0.3, -0.45), "point": "palm", "grip": "drape"}


func _held() -> Dictionary:
	var H: float = f.height
	return {"on": "hips", "at": Vector3(0.012 * H, -0.026 * H, -(float(f._spec.hip_half) + 0.030 * H)), "fd": Vector3(-0.45, -0.85, 0.05), "pn": Vector3(-0.3, 0.1, -1.0), "pl": Vector3(0.8, 0.0, -0.8), "point": "palm", "grip": "hold"}


# ======================================================================
# 一种一种的站法
# ======================================================================

## 抱着胳膊，重心在远处那条腿上，胸往后靠一点
func _arms() -> Dictionary:
	var hip: float = f._spec.hip_half
	var tor: float = f._spec.torso
	return _with(_far_leg(), {"spine": Vector3(-0.08, -0.02, -0.08), "cl_l": Vector3(0, -0.06, 0.06), "cl_r": Vector3(0, -0.06, 0.06),
		"arm_r": {"on": "chest", "at": Vector3(-hip * 0.72, tor * 0.02, hip * 0.96), "fd": Vector3(-0.90, 0.32, -0.25), "pn": Vector3(-0.2, -0.1, -1.0), "pl": Vector3(1.0, -0.9, 0.35), "point": "palm", "grip": "drape"},
		"arm_l": {"on": "chest", "at": Vector3(-hip * 0.62, tor * 0.05, hip * 0.66), "fd": Vector3(-0.95, 0.15, -0.35), "pn": Vector3(0.0, 0.1, -1.0), "pl": Vector3(1.0, -0.9, 0.35), "point": "palm", "grip": "flat"},
		"look": Vector2(0.12, 0.05)})


## 两脚一前一后别着，后头那只脚尖点地；手还是平常那样
func _tuck() -> Dictionary:
	return _of({"hips": Vector3(-0.06, 0.08, 0.10), "spine": Vector3(-0.08, -0.02, -0.08), "x": 0.020, "z": 0.036, "ft_l": [0.30, 0.0, 0.010, 0.0, 0.20], "ft_r": [-0.55, 0.0, 0.075, 0.55, -0.10], "head": Vector3(0.02, -0.12, 0.06), "look": Vector2(0.15, 0.04)})


## 两腿叉开，重量一边一半，胯往前懒
func _wide() -> Dictionary:
	return _of({"hips": Vector3(-0.12, 0.03, 0.0), "spine": Vector3(-0.07, 0.0, 0.0), "chest": Vector3(0.14, -0.05, 0.0), "head": Vector3(0.02, -0.10, 0.05), "x": 0.0, "z": 0.050, "ft_l": [0.95 if f.stage == "old" else 1.35, 0.0, 0.010, 0.0, 0.36], "ft_r": [0.95 if f.stage == "old" else 1.35, 0.0, -0.006, 0.0, 0.36], "look": Vector2(-0.10, 0.06)})


## 揣着手：两只手对着塞进袖筒里，背更驼一点。老年小满专有的（叉着腰和老年阿蘅涂黑了是一个人，叉腰归她）
func _muff() -> Dictionary:
	var H: float = f.height
	var arm := func(up: float) -> Dictionary:
		return {"on": "hips", "at": Vector3(0.030 * H, up * H, float(f._spec.hip_half) + 0.062 * H), "fd": Vector3(-1.0, 0.08, 0.05), "pn": Vector3(0, 0, -1), "pl": Vector3(1.0, -0.6, -0.1), "point": "wrist", "grip": "fist"}
	return _with(_far_leg(0.5), {"chest": Vector3(0.06, -0.06, -0.03), "cl_l": Vector3(0, 0.05, 0.08), "cl_r": Vector3(0, 0.05, 0.08), "arm_l": arm.call(0.121), "arm_r": arm.call(0.109), "look": Vector2(0.10, 0.02)})


## 两手叉腰，肚子往前挺着：小孩是神气，中年人是在想事
func _akimbo() -> Dictionary:
	return _of({"hips": Vector3(-0.12, 0.05, 0.05), "spine": Vector3(-0.10, -0.02, -0.04), "chest": Vector3(-0.02, -0.08, -0.03), "head": Vector3(-0.05, -0.10, 0.06), "x": 0.010, "z": 0.046, "ft_l": [0.95, 0.0, 0.0, 0.0, 0.34], "ft_r": [1.20, 0.0, 0.020, 0.0, 0.42],
		"cl_l": Vector3(0, 0.0, 0.10), "cl_r": Vector3(0, 0.0, 0.10), "arm_l": _on_hip(), "arm_r": _on_hip(), "look": Vector2(0.10, 0.08)})


## 一只手叉腰，重心在远处那条腿，近处的手垂着
func _hip() -> Dictionary:
	return _with(_far_leg(), {"cl_l": Vector3(0, 0.02, 0.10), "arm_l": _on_hip(), "arm_r": _loose(), "look": Vector2(0.10, 0.04)})


## 一只手拎着包，空着的那只叉腰。腿还是平常那样站：两脚一收拢，涂黑了就是一根柱子
func _prop() -> Dictionary:
	var n := _spare()
	return _of({"hips": Vector3(-0.05, -0.10, 0.15), "spine": Vector3(-0.06, 0.02, -0.11), "chest": Vector3(-0.02, 0.10, -0.10), "head": Vector3(0.0, -0.20, 0.07), "x": 0.030, "cl_" + n: Vector3(0, 0.02, 0.14), "arm_" + n: _on_hip(), "look": Vector2(0.10, 0.04)})


## 一只手拎着包，空着的那只搭在身前
func _rest() -> Dictionary:
	var n := _spare()
	return _of({"cl_" + n: Vector3(0, -0.06, 0.03), "arm_" + n: _fold(0.050, -0.006), "head": Vector3(0.05, -0.08, 0.04), "look": Vector2(0.10, 0.02)})


func _spare() -> String:
	return "l" if f.bag != null and f.bag.arm() == "r" else "r"


## 两只手抱着后脑勺，胳膊肘张开
func _nape() -> Dictionary:
	return a.deck._nape()


## 两只手拎着裙边往外扯，低头看脚尖
func _hem() -> Dictionary:
	var hip: float = f._spec.hip_half
	var h := {"on": "hips", "at": Vector3(hip * 1.80, -0.068 * f.height, hip * 0.45), "fd": Vector3(0.10, -0.98, 0.15), "pn": Vector3(-0.75, -0.45, -0.3), "pl": Vector3(0.9, 0.1, -0.7), "point": "palm", "grip": "pinch"}
	return _of({"hips": Vector3(0.0, 0.10, 0.06), "spine": Vector3(-0.03, -0.04, -0.05), "head": Vector3(0.10, -0.10, 0.09), "x": 0.010, "arm_l": h, "arm_r": h.duplicate(), "ft_r": [0.55, 0.0, 0.050, 0.20, 0.20], "ft_l": [0.35, 0.0, 0.0, 0.0, 0.14], "look": Vector2(0.05, -0.25)})


## 两只手一边一根攥着书包带，胳膊肘往外支着。书包没在身上就是稍息
func _straps() -> Dictionary:
	if f.bag == null or not f.bag.out():
		return _ease()
	var hip: float = f._spec.hip_half
	var h := {"on": "chest", "at": Vector3(hip * 0.84, float(f._spec.torso) * 0.05, hip * 1.00), "fd": Vector3(-0.80, 0.58, 0.15), "pn": Vector3(-0.45, 0.0, -0.90), "pl": Vector3(1.0, -0.45, -0.25), "point": "grip", "grip": "fist"}
	return _with(_far_leg(0.7), {"spine": Vector3(-0.10, -0.02, -0.06), "cl_l": Vector3(0, 0.02, 0.16), "cl_r": Vector3(0, 0.02, 0.16), "arm_l": h, "arm_r": h.duplicate(), "ft_r": [1.05, 0.0, 0.080, 0.0, 0.42], "look": Vector2(0.12, 0.08)})


## 一只手攥着胸前的琴包带子，胳膊肘支出去，胯往另一边送
func _sling() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(-0.08, -0.06, 0.13), "spine": Vector3(-0.08, 0.02, -0.10), "chest": Vector3(0.0, -0.02, -0.09), "head": Vector3(0.0, -0.16, 0.10), "x": 0.030, "ft_l": [0.35, 0.0, -0.010, 0.0, 0.20], "ft_r": [1.45, 0.0, 0.050, 0.0, 0.50], "cl_r": Vector3(0, 0.0, 0.14),
		"arm_r": {"on": "chest", "at": Vector3(hip * 0.30, float(f._spec.torso) * 0.10, hip * 1.02), "fd": Vector3(-0.60, 0.78, 0.05), "pn": Vector3(-0.35, -0.1, -0.92), "pl": Vector3(1.0, -0.30, -0.25), "point": "grip", "grip": "fist"}, "look": Vector2(0.14, 0.08)})


## 一只手勾着后脖颈，另一只还插在兜里
func _neck() -> Dictionary:
	return _of({"hips": Vector3(-0.08, 0.04, 0.10), "spine": Vector3(-0.07, 0.0, -0.08), "chest": Vector3(0.02, -0.06, -0.08), "neck": Vector3(0.10, -0.06, -0.04), "head": Vector3(0.06, -0.10, -0.08), "x": 0.022, "ft_l": [0.40, 0.0, 0.0, 0.0, 0.22], "ft_r": [1.30, 0.0, 0.040, 0.0, 0.48],
		"cl_r": Vector3(0, 0.10, 0.22), "arm_r": a.deck._nape_arm(0.0), "look": Vector2(0.12, -0.10)})


## 背着手，上身往前探着瞧人，头歪着
func _bow() -> Dictionary:
	return _of({"hips": Vector3(0.16, 0.10, -0.10), "spine": Vector3(0.12, -0.02, 0.08), "chest": Vector3(0.08, -0.10, 0.07), "neck": Vector3(-0.16, -0.08, -0.04), "head": Vector3(-0.14, -0.12, -0.14), "x": -0.016, "z": -0.040, "ft_l": [0.55, 0.0, 0.085, 0.0, 0.10], "ft_r": [0.40, 0.0, -0.010, 0.0, 0.10],
		"cl_l": Vector3(0, 0.12, 0.04), "cl_r": Vector3(0, 0.12, 0.04), "arm_l": _held(), "arm_r": _held(), "look": Vector2(-0.10, 0.12)})


## 一只手背在身后，另一只捋着下巴，两脚叉开往后仰着打量
func _chin() -> Dictionary:
	return _of({"hips": Vector3(-0.10, 0.06, 0.07), "spine": Vector3(-0.09, -0.02, -0.05), "chest": Vector3(-0.04, -0.08, -0.04), "head": Vector3(0.02, -0.14, 0.08), "x": 0.014, "z": 0.046, "ft_l": [0.80, 0.0, 0.0, 0.0, 0.34], "ft_r": [1.45, 0.0, 0.040, 0.0, 0.50],
		"cl_r": Vector3(0, -0.02, 0.10), "arm_l": _held(), "arm_r": {"on": "head", "at": Vector3(0.10, -1.36, 1.06), "fd": Vector3(-0.45, 0.88, 0.05), "pn": Vector3(-0.35, 0.1, -0.95), "pl": Vector3(1.0, -0.55, 0.1), "point": "tips", "grip": "cup"}, "look": Vector2(0.14, 0.06)})


## 一只手叉腰，另一只攥着胸前斜挎的带子
func _band() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(-0.03, 0.08, -0.10), "spine": Vector3(-0.05, -0.02, 0.08), "chest": Vector3(-0.02, -0.10, 0.07), "head": Vector3(0.0, -0.12, -0.08), "x": -0.018, "cl_l": Vector3(0, 0.0, 0.10), "arm_r": _on_hip(),
		"arm_l": {"on": "chest", "at": Vector3(hip * 0.10, float(f._spec.torso) * 0.02, hip * 1.02), "fd": Vector3(-0.60, 0.76, 0.05), "pn": Vector3(-0.35, -0.1, -0.92), "pl": Vector3(1.0, -0.35, -0.15), "point": "grip", "grip": "fist"}, "look": Vector2(0.10, 0.06)})


## 一只手拎着包，另一只攥着敞开的前襟
func _lapel() -> Dictionary:
	var n := _spare()
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(-0.09, 0.02, 0.06), "spine": Vector3(-0.09, 0.0, -0.06), "head": Vector3(-0.03, -0.16, 0.04), "cl_" + n: Vector3(0, 0.0, 0.14),
		"arm_" + n: {"on": "chest", "at": Vector3(hip * -0.05, float(f._spec.torso) * 0.02, hip * 0.98), "fd": Vector3(-0.70, 0.66, 0.10), "pn": Vector3(-0.35, -0.1, -0.92), "pl": Vector3(1.0, -0.40, -0.25), "point": "grip", "grip": "fist"}, "look": Vector2(0.10, 0.10)})


## 欠着身子，一只手撑着大腿，抬头瞧着前头
func _stoop() -> Dictionary:
	var n := _spare()
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(0.20, 0.04, 0.03), "spine": Vector3(0.14, -0.02, -0.03), "chest": Vector3(0.08, -0.06, -0.02), "neck": Vector3(-0.20, -0.06, 0.0), "head": Vector3(-0.16, -0.12, 0.04), "z": -0.045, "drop": 0.022,
		"arm_" + n: {"on": "hips", "at": Vector3(hip * 0.95, -0.125 * f.height, hip * 1.05), "fd": Vector3(-0.35, -0.75, 0.50), "pn": Vector3(-0.10, -0.50, -0.85), "pl": Vector3(1.0, 0.15, -0.35), "point": "palm", "grip": "drape"}, "look": Vector2(0.10, 0.10)})


## 一只手叉腰，另一只勾着肩膀上的包带
func _shoulder() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(-0.02, 0.06, -0.11), "spine": Vector3(-0.05, -0.02, 0.09), "chest": Vector3(-0.02, -0.10, 0.08), "head": Vector3(0.0, -0.12, -0.09), "x": -0.020, "cl_l": Vector3(0, 0.0, 0.12), "arm_r": _on_hip(),
		"arm_l": {"on": "chest", "at": Vector3(hip * 1.05, float(f._spec.torso) * 0.30, hip * 0.72), "fd": Vector3(-0.55, 0.70, -0.45), "pn": Vector3(-0.35, -0.1, -0.92), "pl": Vector3(1.0, -0.45, -0.1), "point": "grip", "grip": "fist"}, "look": Vector2(0.10, 0.06)})


## 稍息：一只脚往斜前头伸出去半只脚，上身不动
func _ease() -> Dictionary:
	return _with(_far_leg(0.6), {"ft_r": [0.95 if not _girl() else 0.60, 0.0, 0.085, 0.0, 0.42], "arm_l": _loose(), "arm_r": _loose(), "cl_l": Vector3(0, 0.0, 0.0), "cl_r": Vector3(0, 0.0, 0.0), "look": Vector2(0.15, 0.06)})


## 同一个稍息，包在近处那只手的人用：重心压在挎包那边，另一条腿伸出去
func _ease_l() -> Dictionary:
	return _of({"x": -0.030, "ft_r": [0.30, 0.0, -0.030, 0.0, 0.14], "ft_l": [0.70, 0.0, 0.115, 0.0, 0.20], "head": Vector3(0.03, -0.18, -0.02), "look": Vector2(-0.10, 0.06)})


## 两只手在身前搭着
func _clasp() -> Dictionary:
	var up := 0.050 if f.stage == "old" else 0.026
	return _with(_far_leg(0.5 if f.stage in ["old", "childhood"] else 0.85), {"cl_l": Vector3(0, -0.06, 0.03), "cl_r": Vector3(0, -0.06, 0.03), "arm_l": _fold(up, 0.0), "arm_r": _fold(up + 0.012, 0.013), "look": Vector2(0.10, 0.02)})


## 两脚尖往里扣着，手背在后头，肚子往前送
func _toes() -> Dictionary:
	return _of({"hips": Vector3(-0.08, 0.06, 0.06), "spine": Vector3(-0.09, 0.0, -0.05), "head": Vector3(0.0, -0.10, 0.12), "x": 0.012, "ft_l": [0.55, 0.0, 0.0, 0.0, -0.16], "ft_r": [0.62, 0.0, 0.020, 0.12, -0.26], "look": Vector2(0.12, 0.16)})


## 一只手垂着，另一只横过身前搭着这边的胳膊
func _elbow() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _with(_far_leg(), {"cl_l": Vector3(0, -0.02, 0.02), "cl_r": Vector3(0, -0.04, 0.05), "arm_l": _loose(0.06),
		"arm_r": {"on": "chest", "at": Vector3(-hip * 1.02, -float(f._spec.torso) * 0.075, hip * 0.70 + 0.030), "fd": Vector3(-0.95, 0.16, -0.26), "pn": Vector3(-0.25, 0.0, -1.0), "pl": Vector3(1.0, -0.75, 0.1), "point": "palm", "grip": "drape"}, "look": Vector2(0.12, 0.0)})


## 背着手，重心在远处那条腿
func _back() -> Dictionary:
	return _with(_far_leg(0.5 if f.stage == "old" else 0.8), {"spine": Vector3(-0.02, -0.02, -0.08), "chest": Vector3(0.0, -0.09, -0.05), "head": Vector3(0.05, -0.12, 0.05), "cl_l": Vector3(0, 0.12, 0.02), "cl_r": Vector3(0, 0.12, 0.02), "arm_l": _held(), "arm_r": _held(), "look": Vector2(0.14, 0.08)})


## 一只手托着后腰，站久了腰酸
func _waist() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _with(_far_leg(0.6), {"hips": Vector3(-0.07, 0.05, 0.05), "spine": Vector3(-0.05, 0.0, -0.04), "cl_r": Vector3(0, 0.12, 0.05), "arm_l": _loose(),
		"arm_r": {"on": "hips", "at": Vector3(hip * 0.70, 0.075 * f.height, -(hip * 0.95 + 0.012 * f.height)), "fd": Vector3(-0.55, -0.80, 0.0), "pn": Vector3(0.0, 0.1, 1.0), "pl": Vector3(1.0, 0.1, -0.6), "point": "palm", "grip": "flat"}, "look": Vector2(0.10, 0.04)})
