extends RefCounted
## 家里人：和别人成了家的那位爱人、孩子，早上和傍晚以后在家里待着（folks.gd 照街坊的样子摆出来，走近了说一句）。
## 只算「眼前这张图上该有谁、站在哪、说什么」，不画也不存东西；谁有爱人、有孩子是服务器说的
## （WORLD 的 actors[role].mate / kid，server/src/family.ts），话写在 content/kin.yaml。

const PATH := "res://data/kin.json"
const HOME_SLOTS := ["morning", "evening", "night"]  ## 白天上班上学去了
const GAP := 78.0        ## 两个人至少隔这么远
const BESIDE := 105.0    ## 爱人站在饭桌外手多远
const MATES := {"song": "宋", "ji": "纪", "shao": "邵"}  ## 是哪一位（server/src/family.ts 的 MATES）

static var _said := {}


static func said() -> Dictionary:
	if _said.is_empty() and FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_said = d if d is Dictionary else {}
	return _said


## who: { role: { mate, kid } }（WORLD 的 actors）；beds: 各人今晚回哪张床；old: 这一章是老年。
## 返回 [{ id, name, at: Vector2, lines, kind, height, work }]，id 对得上 tools/art/folks.py 画的那几位
static func rows(who: Dictionary, beds: Dictionary, map: Dictionary, scene_id: String, slot: String, season: String, old: bool) -> Array:
	var out: Array = []
	if not slot in HOME_SLOTS:
		return out
	for role in ["qing", "mei"]:
		var row: Dictionary = who.get(role, {}) if who.get(role) is Dictionary else {}
		var home := _home(map, str(beds.get(role, "")), scene_id)
		if home.is_empty():
			continue
		var bed: Vector2 = home.bed
		var table: Vector2 = home.table
		var mate: Dictionary = row.get("mate", {}) if row.get("mate") is Dictionary else {}
		if not mate.is_empty():
			var p := _mate(role, mate, slot, old)
			p.at = Vector2(table.x + (BESIDE if table.x >= bed.x else -BESIDE), table.y)
			_put(out, p)
		var kid: Dictionary = row.get("kid", {}) if row.get("kid") is Dictionary else {}
		if not kid.is_empty() and _kid_here(kid, role, beds, season):
			var p := _kid(role, kid)
			p.at = Vector2(lerpf(bed.x, table.x, 0.55), table.y)
			_put(out, p)
	return out


## 床和离它最近的那张饭桌；床不在眼前这张图上就是空的
static func _home(map: Dictionary, bed_id: String, scene_id: String) -> Dictionary:
	var bed: Dictionary = {}
	for sp in map.get("spots", []):
		if str(sp.id) == bed_id and str(sp.get("scene", "")) == scene_id:
			bed = sp
	if bed.is_empty():
		return {}
	var b := Vector2(float(bed.at[0]), float(bed.at[1]))
	var best := Vector2.INF
	for sp in map.get("spots", []):
		var at := Vector2(float(sp.at[0]), float(sp.at[1]))
		if str(sp.get("scene", "")) == scene_id and at.y == b.y and (sp.get("actions", []) as Array).has("eat") and absf(at.x - b.x) < absf(best.x - b.x):
			best = at
	return {} if best == Vector2.INF else {"bed": b, "table": best}


## 两口子的孩子只有一个：住一处就在那一处，各住各家的一年在这家、一年在那家（两台设备看到的一样）
static func _kid_here(kid: Dictionary, role: String, beds: Dictionary, season: String) -> bool:
	var age := int(kid.get("age", 0))
	if age < 2 or (age >= 18 and season != "winter"):
		return false
	if not bool(kid.get("shared", false)):
		return true
	return role == ("qing" if beds.get("qing", "") == beds.get("mei", "") or age % 2 == 0 else "mei")


static func _mate(role: String, mate: Dictionary, slot: String, old: bool) -> Dictionary:
	var lines: Dictionary = said().get("mate", {})
	var key := slot
	if str(mate.get("mood", "")) == "cold":
		key = "cold"
	elif slot != "morning" and str(mate.get("day", "")) in ["push", "half"]:
		key = str(mate.day)
	elif old:
		key = "old"
	var wife := role == "qing"
	# 是哪一位（events/mate.yaml）：认出来以后有名有姓，平常的话里掺上自己的几句
	var who := str(mate.get("who", ""))
	var talk: Array = lines.get(key, [])
	if MATES.has(who) and key in ["morning", "evening", "night", "old"]:
		talk = talk + (lines.get(who, []) as Array)
	return {
		"id": ("kin_wife" if wife else "kin_husband") + ("_old" if old else ""), "owner": role, "name": ("老" if old else "小") + str(MATES[who]) if MATES.has(who) else "爱人", "lines": talk,
		"kind": ("granny" if wife else "grandpa") if old else ("woman" if wife else "man"),
		"height": 0.0, "work": "gaze" if key == "cold" else ("cook" if slot == "evening" and not old else "talk"),
	}


static func _kid(role: String, kid: Dictionary) -> Dictionary:
	var age := int(kid.age)
	var girl := hash(str(kid.get("name", ""))) % 2 == 0  # 名字定下来就不变；话里不写是男是女
	var lines: Dictionary = said().get("kid", {})
	var band := "small" if age < 6 else ("child" if age < 13 else ("teen" if age < 18 else "grown"))
	return {
		"id": {"small": ["kin_boy", "kin_girl"], "child": ["kin_boy", "kin_girl"], "teen": ["kin_lad", "kin_lass"], "grown": ["kin_son", "kin_daughter"]}[band][int(girl)],
		"owner": role, "name": str(kid.get("name", "孩子")), "lines": lines.get(band, []),
		"kind": ("girl" if girl else "boy") if age < 13 else ("woman" if girl else "man"),
		"height": tall(age, girl), "work": {"small": "gaze", "child": "read", "teen": "read", "grown": "talk"}[band],
	}


## 多高（米）：两岁八十五公分，一年长六公分上下，十七岁长成
static func tall(age: int, girl: bool) -> float:
	var full := 1.60 if girl else 1.72
	return minf(full, lerpf(0.86, full, clampf((age - 2) / 15.0, 0.0, 1.0)))


## 站到空地上：和已经站着的人挨得太近就往外挪一步
static func _put(out: Array, p: Dictionary) -> void:
	for q in out:
		if absf((q.at as Vector2).x - (p.at as Vector2).x) < GAP:
			p.at = Vector2((q.at as Vector2).x + GAP, (p.at as Vector2).y)
	out.append(p)
