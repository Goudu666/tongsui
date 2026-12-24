extends RefCounted
## 家境穿在身上（docs/CHARACTERS_HAIR_CLOTH.md 第 7 节）：这个人现在该穿富贵那身、清贫那身，还是平常那身。
## 只看快照里已有的东西：生在几等人家（flags 里的 tier0..4）、家道中落没有、兜里的钱、有没有房。服务器不用另发。

const RICH := "rich"
const POOR := "poor"
const PLAIN := ""
## 衣帽间里挑的、TA 送的：带着这个标记就照它穿，不管家境
const CHOSEN := {"wear_rich": RICH, "wear_poor": POOR, "wear_plain": PLAIN}
## 二十一岁以前花家里的，穿什么看投的胎；往后看自己
const OWN_AGE := 22


## person 是 life.persons 里那一份，money 是兜里的钱，birth 是 content.birth（各等人家的家底、房子值多少）
static func of(person: Dictionary, money: float, age: int, birth: Dictionary) -> String:
	var flags: Variant = person.get("flags")
	if not (flags is Array or flags is Dictionary):
		return PLAIN
	for f: String in CHOSEN:
		if f in flags:
			return CHOSEN[f]
	var born := -1
	for t in 5:
		if "tier%d" % t in flags:
			born = t
	if born < 0:
		return PLAIN  # 分家境以前的老存档
	var fallen: bool = "fam_fallen" in flags
	if age < OWN_AGE:
		return POOR if born <= 1 else (RICH if born == 4 and not fallen else PLAIN)
	var worth := money
	var assets: Variant = (birth.get("later", {}) as Dictionary).get("assets")
	if assets is Dictionary:
		for f: String in assets:
			if f in flags:
				worth += float(assets[f])
	# 往上走要够着头等才换得起富贵那身；生来富贵的，掉到小康以下才换下来
	if worth >= _line(birth, 4, 440.0) or (born == 4 and not fallen and worth >= _line(birth, 2, 200.0)):
		return RICH
	return POOR if born <= 1 and worth < _line(birth, 2, 200.0) else PLAIN


static func _line(birth: Dictionary, tier: int, otherwise: float) -> float:
	for t: Variant in birth.get("tiers", []):
		if t is Dictionary and int(t.get("tier", -1)) == tier:
			return float(t.get("worth", otherwise))
	return otherwise
