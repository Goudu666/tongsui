extends RefCounted
## 回合 → 年龄与标签。与 server/src/sim.ts 的 lifeTimeAt 保持一致（只用于显示）。

const SEASONS := ["spring", "summer", "autumn", "winter"]
const SEASON_LABEL := ["立春", "立夏", "立秋", "立冬"]
const STAGES := [
	{"stage": "childhood", "from_age": 3, "tpy": 4.0, "years": 9},
	{"stage": "teen", "from_age": 12, "tpy": 2.0, "years": 6},
	{"stage": "young", "from_age": 18, "tpy": 1.0, "years": 12},
	{"stage": "middle", "from_age": 30, "tpy": 1.0 / 3.0, "years": 30},
	{"stage": "old", "from_age": 60, "tpy": 0.2, "years": 1000},
]


## 回放和相片上的年份都照服务器 era.ts，拿 life.cohort 去内容表里找出生年。
## 老存档没留年代、表里查不到的，宁可只写岁数。
static func born_year(life: Dictionary, content: Dictionary) -> int:
	var co: Variant = life.get("cohort")
	var eras: Variant = content.get("eras")
	if not (co is Dictionary and co.get("id") is String) or co.id == "":
		return 0
	if not (eras is Dictionary and eras.get("cohorts") is Array):
		return 0
	for it in eras.cohorts:
		if it is Dictionary and it.get("id") is String and it.id == co.id:
			var born: Variant = it.get("born")
			if (born is int or born is float) and born >= 1000 and born <= 9999 and int(born) == born:
				return int(born)
	return 0


## 这一回合画面上是什么季节（只管画面：树、天气）。童年一年四回合按立春立夏立秋立冬；
## 少年上学期是秋、下学期是春；再往后一回合一年、几年，没有季节可言，就按回合轮着来
static func season_of(turn: int) -> String:
	var start := 0
	for i in STAGES.size():
		var st: Dictionary = STAGES[i]
		var turns := int(round(st.years * st.tpy))
		if turn < start + turns or i == STAGES.size() - 1:
			var k := turn - start
			if st.stage == "childhood":
				return SEASONS[k % 4]
			if st.stage == "teen":
				return "autumn" if k % 2 == 0 else "spring"
			return SEASONS[turn % 4]
		start += turns
	return "spring"


static func at(turn: int) -> Dictionary:
	var start := 0
	for i in STAGES.size():
		var st: Dictionary = STAGES[i]
		var turns := int(round(st.years * st.tpy))
		if turn < start + turns or i == STAGES.size() - 1:
			var k := turn - start
			var age := int(floor(st.from_age + k / st.tpy))
			if st.stage == "childhood":
				return {"age": age, "stage": st.stage, "label": "%d 岁 · %s" % [age, SEASON_LABEL[k % 4]]}
			if st.stage == "teen":
				return {"age": age, "stage": st.stage, "label": "%d 岁 · %s" % [age, "上学期" if k % 2 == 0 else "下学期"]}
			if st.stage == "young":
				return {"age": age, "stage": st.stage, "label": "%d 岁" % age}
			return {"age": age, "stage": st.stage, "label": "%d 岁那几年" % age}
		start += turns
	return {"age": 0, "stage": "childhood", "label": ""}
