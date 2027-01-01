extends Node3D
## 街上有二十几个街坊各忙各的：烙煎饼的、吃早点的、看车的老奶奶、跳房子的小孩、修鞋的、下棋的、洗衣裳的。
## 只管站在哪、朝哪、做什么；四处走动的人归走路那边管。人物还是横版那套（figure3d.gd），四面本来就都是好的。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Outfit := preload("res://scripts/world3d/folk_kit3d.gd")
const NEAR := 18.0       ## 这么近才每帧动；再远隔几帧动一下
const GONE := 30.0       ## 再远就不画
const LIVE := ["huqin", "taiji", "dance", "water", "dig", "candy", "cheer", "garden"]      ## 这几样在 daily3d.gd 里单有一出，名单里照样写名字

## [谁, 上衣, 下衣, 在哪（平面图）, 朝哪（朝北 0、朝东 90）, 做什么, 手边的家具]
const WHO := [
	["worker", "#e9e4d8", "#3A4A66", [-23.35, 26.25], 165.0, "cook", {}],
	["man", "#52688A", "#4A4440", [-20.35, 23.98], 250.0, "eat", {"seat": 0.40, "table": 0.71, "edge": 0.30}],
	["granny", "#6F4F70", "#34323C", [-17.35, 26.45], 165.0, "sit", {"seat": 0.42}],
	["girl", "#EDBB67", "#6E91B8", [-14.3, 25.8], 75.0, "hop", {}],
	["boy", "#74A0C4", "#6A5A48", [-12.6, 25.4], 285.0, "", {}],
	["uncle", "#7E8468", "#4A5C86", [-8.1, 22.45], 20.0, "fix", {"seat": 0.28}],
	["grandpa", "#A98255", "#494A5A", [-1.55, 27.05], 90.0, "chess", {"seat": 0.42}],
	["aunt", "#B07C5C", "#3E3B48", [-52.35, 60.15], 340.0, "wash", {"seat": 0.26}],
	["grandpa", "#5E7488", "#43403C", [-60.0, 57.6], 25.0, "gaze", {}],
	["granny", "#7C5A62", "#3A3A44", [-55.30, 34.15], 350.0, "sit", {"seat": 0.36}],
	["boy", "#D98C5F", "#4A5C7A", [-41.9, 46.4], 5.0, "", {}],
	["grandpa", "#6F7F8C", "#4A4440", [-30.1, 28.75], 168.0, "sit", {"seat": 0.28}],
	# 老街：理发的、等座的、看报的、修表的、跳粉笔火车的小孩；夹道里打开水的两位
	["worker", "#F2EFE6", "#3A4A66", [-21.35, 57.30], 30.0, "talk", {}],
	["man", "#5D7C8C", "#4A4440", [-20.53, 57.37], 12.0, "sit", {"seat": 0.54}],
	["grandpa", "#8C7A5E", "#3E4050", [-21.90, 55.50], 168.0, "read", {"seat": 0.42}],
	["grandpa", "#6B7F72", "#43403C", [-10.56, 53.85], 168.0, "gaze", {}],
	["uncle", "#4F6478", "#3A3A44", [-2.20, 53.12], 192.0, "fix", {"seat": 0.40}],
	["girl", "#D9626F", "#4F6F8C", [-2.6, 55.3], 100.0, "hop", {}],
	["aunt", "#5F8F86", "#3E3B48", [11.05, 40.5], 120.0, "talk", {}],
	["granny", "#8A6A78", "#34323C", [10.75, 39.3], 30.0, "talk", {}],
	# 河边：钓鱼的、卖大碗茶的、桥上看水的、门洞里歇脚的
	["grandpa", "#7A8A72", "#43403C", [-26.55, 9.5], 180.0, "gaze", {"seat": 0.42}],
	["aunt", "#C98A6A", "#3E3B48", [-2.75, 12.95], 180.0, "talk", {}],
	["man", "#E4DCC8", "#4A5C7A", [1.15, -5.6], 270.0, "gaze", {}],
	["grandpa", "#8F7A66", "#3E4050", [24.9, 17.75], 0.0, "read", {"seat": 0.42}],
]
## 「小洋楼」那一块的
const WHO_YANGFANG := [
	["man", "#3F6F73", "#4A4440", [-23.62, -21.15], 14.0, "brush", {}],                            # 写生
	["worker", "#D8C9A8", "#3A4A66", [-29.9, -23.75], 176.0, "chalk", {}],                          # 画招牌
	["uncle", "#F0EBDD", "#4A4440", [-37.35, -25.2], 4.0, "cook", {}],                              # 河沿饭铺掌勺
	["worker", "#7E8468", "#4A5C86", [-54.9, -21.1], 184.0, "wash", {}],                            # 刷船
	["grandpa", "#5E7488", "#43403C", [-44.0, -19.05], 2.0, "fish", {"seat": 0.34}],                # 钓鱼
	["granny", "#7C5A62", "#3A3A44", [-41.0, -19.88], 356.0, "knit", {"seat": 0.60}],               # 长椅上织毛线
	["woman", "#C86F78", "#4A4A5E", [-24.3, -34.65], 15.0, "read", {}],                             # 旧书车跟前翻书
	["man", "#E6E1D4", "#2F3340", [-37.95, -38.72], 170.0, "wash", {}],                              # 擦车的司机
	["grandpa", "#6F7F8C", "#4A4440", [-43.05, -46.35], 350.0, "read", {"seat": 0.40}],             # 看门的老爷爷
	["aunt", "#8FA65A", "#3E3B48", [-40.9, -56.9], 90.0, "busy", {}],                               # 花匠
	["girl", "#EDBB67", "#6E91B8", [-65.0, -45.6], 195.0, "hop", {}],                               # 背街跳房子
	["boy", "#74A0C4", "#6A5A48", [-66.1, -46.9], 30.0, "", {}],
	["aunt", "#B07C5C", "#3E3B48", [-55.0, -40.9], 75.0, "talk", {}],                               # 站牌底下说话
	["woman", "#6E91B8", "#5A4A50", [-53.7, -40.65], 255.0, "talk", {}],
]
## 「早市和戏台」那一块的。up：站在多高的台子上
const WHO_ZAOSHI := [
	["aunt", "#5F8F86", "#3E3B48", [-83.71, 15.68], 55.0, "talk", {}],                               # 卖菜的
	["woman", "#D98C8F", "#4A4A5E", [-82.26, 17.40], 235.0, "talk", {}],                             # 买菜的
	["uncle", "#C98A4A", "#4A4440", [-85.53, 18.31], 55.0, "busy", {}],                              # 卖果子的
	["man", "#4F6478", "#3A3A44", [-86.57, 22.93], 235.0, "busy", {}],                                # 卖鱼的
	["grandpa", "#8C7A5E", "#3E4050", [-89.11, 23.37], 55.0, "gaze", {}],                            # 卖萝卜的
	["uncle", "#7E8468", "#4A5C86", [-79.55, 20.61], 236.0, "talk", {}],                             # 挑担子歇脚的
	["granny", "#8A6A78", "#34323C", [-81.17, 24.35], 236.0, "busy", {}],                            # 拣鸡蛋的
	["aunt", "#B5607A", "#3E3B48", [-93.15, 27.52], 42.0, "talk", {}],                               # 卖布头的
	["worker", "#F0EBDD", "#3A4A66", [-89.83, 36.53], 222.0, "cook", {}],                            # 盛锅巴菜的
	["man", "#52688A", "#4A4440", [-87.75, 33.35], 20.0, "eat", {"seat": 0.40, "table": 0.71, "edge": 0.30}],
	["woman", "#E6E1D4", "#4F6F8C", [-94.05, 39.76], 222.0, "busy", {}],                             # 切豆腐的
	["worker", "#F2EFE6", "#4A5C86", [-71.78, 14.19], 340.0, "cook", {}],                            # 炸果子的
	["worker", "#7E8468", "#3A4A66", [-95.60, 27.60], 130.0, "busy", {}],                            # 过磅的
	["woman", "#C8483F", "#2F3340", [-112.0, 64.15], 180.0, "sing", {"up": 1.3}],                    # 台上唱的
	["grandpa", "#4A4F5A", "#3A3A44", [-109.95, 66.15], 190.0, "huqin", {"seat": 0.40, "up": 1.3}],   # 拉胡琴的
	["grandpa", "#6F7F8C", "#4A4440", [-111.4, 59.60], 0.0, "gaze", {"seat": 0.42}],                 # 听戏的
	["granny", "#7C5A62", "#3A3A44", [-112.9, 58.25], 356.0, "sit", {"seat": 0.42}],
	["boy", "#74A0C4", "#6A5A48", [-113.6, 58.25], 4.0, "sit", {"seat": 0.42}],
	["uncle", "#A98255", "#494A5A", [-115.4, 56.90], 6.0, "gaze", {"seat": 0.42}],
	["uncle", "#9A4F48", "#3E4050", [-116.3, 44.20], 0.0, "cook", {}],                               # 画糖画的
	["girl", "#EDBB67", "#6E91B8", [-115.95, 46.10], 184.0, "gaze", {}],
	["boy", "#D98C5F", "#4A5C7A", [-109.6, 46.00], 180.0, "gaze", {}],                               # 看风车的
	["man", "#B07C5C", "#4A4440", [-102.95, 58.45], 244.0, "busy", {}],                              # 冲茶汤的
	["girl", "#D9626F", "#4F6F8C", [-101.9, 58.2], 26.0, "hop", {}],                                 # 套圈的
	["grandpa", "#5E7488", "#43403C", [-53.3, 11.35], 176.0, "gaze", {}],                            # 遛鸟的
	["granny", "#8F7A66", "#3E4050", [-57.6, 12.30], 200.0, "taiji", {}],
	["grandpa", "#7A8A72", "#43403C", [-43.0, 9.95], 180.0, "fish", {"seat": 0.34}],                 # 钓鱼的
	["man", "#E4DCC8", "#4A5C7A", [-61.55, 12.77], 0.0, "sit", {"seat": 0.52}],                      # 剃头的，和剃头师傅
	["uncle", "#F2EFE6", "#4A4440", [-61.15, 12.00], 334.0, "busy", {}],
	["granny", "#7C5A62", "#34323C", [-85.05, 51.90], 262.0, "busy", {"seat": 0.30}],                # 后胡同摘菜的
	["uncle", "#6B7F72", "#43403C", [-95.45, 56.95], 40.0, "talk", {}],                              # 收废品的
]
const BY_AREA := {"hepan": WHO, "yangfang": WHO_YANGFANG, "zaoshi": WHO_ZAOSHI}
## 名单里这几位手上有具体的活：站在哪的那位 → [做什么, 活儿在哪（平面图 x、y、多高），一处或几处]。做法在 street_acts3d.gd
const DOES := {
	Vector2(-52.35, 60.15): ["scrub", [[-52.23, 60.82, 0.34]]],
	Vector2(-21.35, 57.30): ["cut", [[-20.53, 57.37, 1.50]]],
	Vector2(-61.15, 12.00): ["cut", [[-61.55, 12.77, 1.48]]],
	Vector2(-85.05, 51.90): ["sit", []],      # 后胡同摘菜的：坐在小板凳上，不站着比划
	Vector2(-2.75, 12.95): ["pour", [[-2.74, 12.54, 0.785], [-2.30, 12.54, 0.785]]],
}
const BODY := {"man": ["middle", 1.70], "worker": ["middle", 1.70], "uncle": ["old", 1.66], "woman": ["young", 1.60], "aunt": ["middle", 1.58], "granny": ["old", 1.50], "grandpa": ["old", 1.60], "boy": ["childhood", 1.15], "girl": ["childhood", 1.12]}

## 哪一块里站着谁；没写的块空着
static func who(area: String) -> Array:
	return BY_AREA.get(area, [])


var people: Array = []
var _n := 0


func settle(season: String, area := "hepan") -> void:
	for w: Array in who(area):
		var kind := str(w[0])
		var wear := "summer" if season == "summer" else season
		var top := Color(str(w[1]))
		if wear == "summer":
			top = top.lerp(Color("#F4EEE1"), 0.45)
		var f := Figure.new()
		add_child(f)
		f.build("folk", str(BODY[kind][0]), {"model": "folk_" + kind, "season": wear, "stage": BODY[kind][0], "girl": kind in ["woman", "aunt", "granny", "girl"], "old": BODY[kind][0] == "old",
			"height": BODY[kind][1], "pal": {"top": "#" + top.to_html(false), "trim": "#" + top.darkened(0.2).to_html(false), "bottom": w[2]}, "stance": "", "thrift": true})
		f.set_process(false)
		f.scale = Vector3.ONE * 1.3
		f.position = Vector3(w[3][0], float((w[6] as Dictionary).get("up", 0.0)), -float(w[3][1]))
		f.rotation.y = PI - deg_to_rad(float(w[4]))
		var place: Dictionary = (w[6] as Dictionary).duplicate()
		place["yaw"] = 0.0
		f.place = place
		f.loop = str(w[5])
		if f.loop in LIVE:
			f.live = f.loop
			f.loop = "busy"
		var does: Array = DOES.get(Vector2(w[3][0], w[3][1]), [])
		if not does.is_empty():
			f.loop = does[0]
			place["mark"] = (does[1] as Array).map(func(at: Array) -> Vector3: return Basis(Vector3.UP, -f.rotation.y) * (Vector3(at[0], at[2], -float(at[1])) - f.position))
		f.loop_t = float(people.size()) * 0.73
		Outfit.dress(f, kind, who(area).slice(0, people.size()).filter(func(q: Array) -> bool: return q[0] == kind).size(), season)
		for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):      # 十六米外眼睛只有一两个点，五官这几件就不画了
			if str(m.name) in ["lash", "brow", "iris", "white", "line"]:
				m.visibility_range_end = 16.0
			elif str(m.name) in ["cloth", "hair", "bare", "skin"]:      # 一条街二十来个人，衣裳头发早一级省面
				m.lod_bias = 0.25
		people.append(f)


## me 主角在哪，eye 镜头在哪；每帧喊。贴到镜头跟前的人先不画，免得一个后脑勺挡住半个画面
func walk_to(delta: float, me: Vector3, eye := Vector3.INF) -> void:
	_n += 1
	for i in people.size():
		var f: Node3D = people[i]
		var d := f.position.distance_to(me)
		f.visible = d < GONE and (eye == Vector3.INF or Vector2(eye.x - f.position.x, eye.z - f.position.z).length() > 1.7)
		if not f.visible:
			continue
		var skip := 1 if d < NEAR else 3
		if (_n + i) % skip == 0:
			f.animate(delta * skip)
