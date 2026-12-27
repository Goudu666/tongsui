extends RefCounted
## 街坊朋友那十二位（docs/FOLK.md）：这会儿多大、什么身段、在干什么、会说哪句、站在哪张图上。
## 只算不画：街坊那页（parts/folk.gd）、街上的人（world_view.gd 的 sync_kin）、画像（tools/shots/folk_faces.gd）都问它。
## 内容在 content.json 的 folk；谁过到哪儿了是服务器说的（WORLD.part_folk，server/src/part_folk.ts 的 folkView）：
##   who: { id: [身上的记号「,cook,shop,」, 出过的事「;8,soup;12,fight」, 走了是 died, 几岁那年] }
##   qing / mei: { id: [几分, 第几层, 常走动, 冷着, 做过的事「;10,taught;24,_2;33,!sides」] }

const Friend := preload("res://scripts/world3d/friend3d.gd")  ## 各自的脸和头发
const FACES := "res://art/folks/friends.png"  ## 画像：一位一行，BANDS 一列（tools/shots/folk_faces.gd 拍的）
const CELL := 176
const BANDS := [13, 45, 60, 999]           ## 小时候 / 年轻 / 中年 / 老了，岁数到这儿为止（按那个人自己的岁数）
const KIN := {"boy": "kin_boy", "girl": "kin_girl", "man": "kin_husband", "worker": "kin_husband", "woman": "kin_wife", "uncle": "kin_husband", "aunt": "kin_wife", "grandpa": "kin_husband_old", "granny": "kin_wife_old"}  ## 2D 的画面上借谁的身子


static func book(content: Variant) -> Dictionary:
	return content.get("folk", {}) if content is Dictionary and content.get("folk") is Dictionary else {}


static func defs(content: Variant) -> Array:
	return book(content).get("folks", [])


static func find(content: Variant, id: String) -> Dictionary:
	for d in defs(content):
		if str(d.id) == id:
			return d
	return {}


## 那个人自己多大：主角几岁加上大几岁
static func years(d: Dictionary, age: int) -> int:
	return age + int(d.get("born", 0))


static func band(d: Dictionary, age: int) -> int:
	var y := years(d, age)
	for i in BANDS.size():
		if y < int(BANDS[i]):
			return i
	return BANDS.size() - 1


static func kind(d: Dictionary, age: int) -> String:
	var girl := str(d.get("sex", "")) == "f"
	return [["boy", "girl"], ["worker" if str(d.id) in ["duan", "tian"] else "man", "woman"], ["uncle", "aunt"], ["grandpa", "granny"]][band(d, age)][int(girl)]


## 叫什么：老了有老了的叫法（田壮、老田）
static func called(d: Dictionary, age: int) -> String:
	return str(d.get("old", d.name)) if band(d, age) >= 3 and str(d.get("old", "")) != "" else str(d.name)


static func fits(w: Dictionary, st: String, age: int) -> bool:
	if w.get("ages") is Array and (age < int(w.ages[0]) or age > int(w.ages[1])):
		return false
	for x in w.get("st", []):
		if not st.contains(",%s," % x):
			return false
	for x in w.get("no", []):
		if st.contains(",%s," % x):
			return false
	return true


## 这一段在干什么：{ do, map?, at?, work? }
static func doing(d: Dictionary, st: String, age: int, slot: String) -> Dictionary:
	for x in d.get("days", []):
		if slot in x.slots and fits(x, st, age):
			return x
	return {}


## 串门：这位这会儿收不收你，返回不收的原因。和服务器 part_folk.ts 的 folkCallLock 一样，两边一起改
static func call_lock(content: Variant, now: Dictionary, role: String, way: String) -> String:
	var id := way.get_slice("_", 1)
	var d := find(content, id)
	if d.is_empty():
		return ""
	var life: Variant = now.get("who", {}).get(id)
	var tie: Variant = now.get(role, {}).get(id)
	if not life is Array or not tie is Array:
		return "还不认得"
	if life.size() > 2:
		return "人不在了"
	if str(life[0]).contains(",away,"):
		return "人在外地"
	if int(tie[3]) == 1:
		return "正跟你闹别扭"
	for x in d.get("calls", []):
		if str(x.way) != way:
			continue
		if not fits(x, str(life[0]), int(now.get("age", 0))):
			return str(x.get("why", "这会儿不行"))
		if int(tie[1]) < int(x.get("lv", 0)):
			return "先处成" + str(book(content).names[int(x.lv)])
	return ""


## 这一层走了几成，画条用
static func share(content: Variant, tie: Array) -> float:
	var at: Array = book(content).get("at", [0, 100])
	var lv := int(tie[1])
	if lv >= at.size() - 1:
		return 1.0
	return clampf((float(tie[0]) - float(at[lv])) / (float(at[lv + 1]) - float(at[lv])), 0.0, 1.0)


## 「;8,soup;12,fight」拆成 [[8, "soup"], …]
static func marks(s: String) -> Array:
	var out: Array = []
	for x in s.split(";", false):
		var p := x.split(",")
		if p.size() == 2:
			out.append([int(p[0]), p[1]])
	return out


static func did(mem: String, key: String) -> bool:
	return (mem + ";").contains(",%s;" % key)


## 那件大事怎么说。谁做过的事让它换了个样的（turns 的 yours，记在 mem 里），照换过的说
static func turn_text(d: Dictionary, id: String, mem := "") -> String:
	if id == "meet":
		return str(d.meets)
	for t in d.get("turns", []):
		if str(t.id) == id:
			var due := _due(t, mem)
			return str(due[0].text if not due.is_empty() else t.text)
	return ""


## 「=seat.0」因为我，「~seat.0」因为对门：[yours 里的那一条, 是不是因为我]；没换过是空的
static func _due(t: Dictionary, mem: String) -> Array:
	var all: Array = t.get("yours", [])
	for i in all.size():
		for mark: String in ["=", "~"]:
			if did(mem, "%s%s.%d" % [mark, t.id, i]):
				return [all[i], mark == "="]
	return []


## 那件事跟我有什么关系，一句：[话, 是不是有我的缘故]。从前做过的事推了一把的先说，再是落到我身上的那一笔，再是往后还能不能去串门
static func touch(content: Dictionary, d: Dictionary, id: String, mem: String, ta := "TA") -> Array:
	for t in d.get("turns", []):
		if str(t.id) != id:
			continue
		var due := _due(t, mem)
		if not due.is_empty():
			return [str(due[0].by) if due[1] else theirs(ta, str(due[0].by)), due[1]]
		for flag in t.get("sway", {}):
			var key := str(flag).trim_prefix("fk_%s_" % d.id)
			if str(flag).begins_with("fk_%s_" % d.id) and did(mem, key):
				return [str(d.mems.get(key, "")), true]
		if t.get("mine") is Dictionary:
			return [str(t.mine.text), false]
		if "away" in t.get("set", []):
			return ["人去了外地，这几年串不着门了", false]
		var opens := _calls(content, d, t.get("set", []))
		if not opens.is_empty():
			return ["往后能去：" + "、".join(opens), false]
		if "away" in t.get("drop", []):
			return ["人回来了，又能串门了", false]
	return ["", false]


static func _calls(content: Dictionary, d: Dictionary, marks_: Array) -> Array:
	var names := {}
	for k in content.get("pursuits", {}).get("list", []):
		if str(k.id) == "visit":
			for w in k.ways:
				names[str(w.id)] = str(w.name)
	return d.get("calls", []).filter(func(x): return x.get("st", []).any(func(m): return m in marks_)).map(func(x): return names.get(str(x.way), ""))


## 走到跟前会说的：记着你做过什么的排前头（同一阵子里多说）
static func says(d: Dictionary, st: String, age: int, mem: String) -> Array:
	var out: Array = []
	for x in d.get("says", []):
		if not fits(x, st, age):
			continue
		if not x.has("mem"):
			out.append(str(x.text))
		elif did(mem, str(x.mem)):
			out.append(str(x.text))
			out.append(str(x.text))
	return out


## 你们之间的一条：做过的事、处到哪一层、闹过的别扭
static func between(content: Dictionary, d: Dictionary, key: String) -> String:
	if key.begins_with("=") or key.begins_with("~"):  # 写在那件大事底下了
		return ""
	if key.begins_with("_"):
		var lv := int(key.substr(1))
		return "处成了%s。%s" % [str(book(content).names[lv]), str(d.gives[str(lv)].text)]
	if key.begins_with("!"):
		for x in book(content).get("spats", []):
			if str(x.id) == key.substr(1):
				return str(x.text)
		return ""
	return str(d.get("mems", {}).get(key, ""))


## 对门为这位做过的那一件，写成看的人读得顺的一句：「给过田壮一个鸡蛋」前头加名字，「有你一份」换成名字
static func theirs(name_: String, did_: String) -> String:
	return did_.replace("你", name_) if did_.contains("你") else name_ + did_


static var _sheet: Texture2D

static func face(content: Variant, d: Dictionary, age: int) -> Texture2D:
	if _sheet == null and ResourceLoader.exists(FACES):
		_sheet = load(FACES)
	if _sheet == null:
		return null
	var ids := defs(content).map(func(x): return str(x.id))
	var at := AtlasTexture.new()
	at.atlas = _sheet
	at.region = Rect2(band(d, age) * CELL, maxi(0, ids.find(str(d.id))) * CELL, CELL, CELL)
	return at


## 画里原来就站着一位没名字的（剃头的、教数学的），认得了就换成真的那位：不在铺子里的时候，铺子里就是没人
static func known(book_: Dictionary, now: Dictionary) -> Array:
	var who: Dictionary = now.get("who", {}) if now.get("who") is Dictionary else {}
	return book_.get("folks", []).filter(func(d): return d.has("npc") and who.has(str(d.id))).map(func(d): return str(d.npc))


## 眼前这张图上该站着谁（照 kin.gd 的 rows 的样子，folks.gd 摆）。now 是 WORLD.part_folk；
## guest: { id: 站哪儿 }，来敲门的、正陪着的，不管本来在哪，站到跟前来
static func rows(book_: Dictionary, now: Dictionary, role: String, scene: Dictionary, slot: String, guest: Dictionary) -> Array:
	var out: Array = []
	var content := {"folk": book_}
	var age := int(now.get("age", 0))
	var who: Dictionary = now.get("who", {}) if now.get("who") is Dictionary else {}
	for d in defs(content):
		var life: Array = who.get(str(d.id), []) if who.get(str(d.id)) is Array else []
		if life.is_empty() or life.size() > 2:
			continue
		var here := doing(d, str(life[0]), age, slot)
		var at := Vector2.INF
		var work := str(here.get("work", "gaze"))
		if guest.has(str(d.id)):
			at = guest[str(d.id)]
			work = "talk"
		elif str(here.get("map", "")) == str(scene.get("id", "")) and not (scene.get("floors", []) as Array).is_empty():
			at = Vector2(float(here.at), float(scene.floors[-1]))
		if at == Vector2.INF:
			continue
		var tie: Array = now.get(role, {}).get(str(d.id), [0, 0, 0, 0, ""]) if now.get(role) is Dictionary else [0, 0, 0, 0, ""]
		var k := kind(d, age)
		var y := years(d, age)
		out.append({
			"id": KIN[k], "owner": "folk_" + str(d.id), "name": called(d, age),
			"lines": ["……"] if int(tie[3]) == 1 else says(d, str(life[0]), age, str(tie[4])),
			"at": at, "kind": k, "work": work, "top": str(d.top), "face": Friend.who(str(d.id), y),
			"height": minf(1.72 if str(d.sex) == "m" else 1.60, lerpf(0.86, 1.72 if str(d.sex) == "m" else 1.60, clampf((y - 2) / 15.0, 0.0, 1.0))) if y < 18 else 0.0,
		})
	return apart(out, guest.values(), float(scene.get("width", 2000)))


const ELBOW := 96.0  ## 两个人至少隔这么远，不然身子叠在一起


## 来敲门的站定了不动；本来就在那儿的，挨得太近就往旁边让
static func apart(out: Array, fixed: Array, width: float) -> Array:
	var taken: Array = fixed.duplicate()
	for k in out:
		if k.at in fixed:
			continue
		for step in [0, 1, -1, 2, -2, 3, -3]:
			var to := Vector2(float(k.at.x) + ELBOW * step, k.at.y)
			if to.x < 60.0 or to.x > width - 60.0 or taken.any(func(t): return absf(t.x - to.x) < ELBOW - 1.0 and absf(t.y - to.y) < 60.0):
				continue
			k.at = to
			break
		taken.append(k.at)
	return out
