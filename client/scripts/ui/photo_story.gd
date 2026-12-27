extends RefCounted
## 快门按下时就定好字。只看相框里的人，不拿「在同一张地图上」当合影。

const LifeTime := preload("res://scripts/ui/life_time.gd")
const PuppetShow := preload("res://scripts/ui/puppet_show.gd")
const SEASON := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}

## 每行左边是独照或风景，右边是两个人。捡一点眼前的东西写，不替人记一件没做过的事。
const LINES := {
	"building": ["楼道里，听脚步就知道是谁。", "两家门槛，隔着几块地砖。"],
	"roof": ["地上的人小，车铃听得清。", "再往上，就剩你俩和天了。"],
	"theatre": ["纸驴的耳朵，一长一短。", "一张旧床单，够你俩唱一出。"],
	"street": ["隔着一条街，闻得见早点铺。", "上楼各回各家，楼下是一起的。"],
	"river": ["桥有多长，水里就有多长。", "隔着一条河，也认得出你俩。"],
	"primary": ["下课铃能传到校门外头。", "放学碰头，校门口好找。"],
	"middle": ["车棚里，车把勾着车把。", "车棚里找人，先找车。"],
	"across": ["过了桥，楼就高起来了。", "从这边看，你俩那栋楼真矮。"],
	"away": ["寄回去的地址，不用照着抄。", "这回，照片不用分两头寄。"],
	"rental": ["窗户对着另一家的窗户。", "折叠桌撑开，正好坐俩。"],
	"newhome": ["从阳台望过去，河在楼下。", "你俩认路，还得从老厂那儿算起。"],
	"park": ["地上拿水写的字，干得真快。", "走一圈，够说好几件事。"],
	"hospital": ["走廊尽头有开水。", "长椅上，挪一挪就坐下了。"],
	"market": ["过了菜摊，鞋底粘菜叶。", "一棵白菜，切开正好一家一半。"],
	"seaside": ["鞋里的沙子，拍不干净。", "海这么宽，你俩占这么一点。"],
	"village": ["井水打上来，桶沿儿都是凉的。", "河沟上那块石板，得一个一个过。"],
	"nook": ["一根绳，拴着两家的窗台。", "门对着门，喊一声就听见了。"],
	"yard": ["水龙头滴答，接满一桶得等会儿。", "一根晾衣绳，挂着两家的衣裳。"],
	"villa": ["铁门关上，声音就剩落叶了。", "门铃按过了，人站在台阶上。"],
	"tongzi": ["谁家炒菜，整条楼道都咳嗽。", "小桌子支在楼道里，灯泡照着俩人。"],
	"compound": ["大喇叭一响，就该回家吃饭了。", "进大门得跟传达室说找谁。"],
	"fair": ["糖画举着，舍不得先咬。", "人挤人，手里攥着对方的袖子。"],
	"cinema": ["海报上的人，比真人还大。", "散场了，谁也没先说走。"],
	"funfair": ["隔着一道栏杆，灯照着两边。", "轮子转一圈，回到原来那儿。"],
	"library": ["翻书的声音，比说话还响。", "台灯一人一半。"],
	"station": ["车开了，站台上还有人招手。", "站名念一遍，就算去过了。"],
	"zoo": ["象鼻子伸过来，两个人都往后躲。", "猴子看人，看得比人还仔细。"],
	"store": ["橱窗玻璃上，两个鼻子印。", "什么都没买，逛了一下午。"],
	"lane": ["照相馆里照的，谁也没看镜头。", "头发刚剪完，脖子后头还扎得慌。"],
	"blossom": ["花落了一肩，谁也没提醒谁。", "秋千荡到最高那一下，两个人都没说话。"],
	"campus": ["叶子落了一书包，谁也没抖。", "阶梯教室最后一排，坐着两个旁听的。"],
	"aquarium": ["玻璃上有两个人影，鱼从影子里头游过去。", "全都照蓝了，就牙是白的。"],
	"beacon": ["四只猫，进了镜头的只有一条尾巴。", "风太大，谁的头发都没在原来的地方。"],
	"ownshop": ["招牌照进去了，这回赖不掉是咱们的店。", "今天的第一位客人是相机。"],
	"dunes": ["沙山一半亮一半暗，咱们俩站在正中间。", "骆驼挤进来半张脸，它比谁都会找镜头。"],
	"lijiang": ["山在水里又长了一遍，照片倒着看也行。", "鱼鹰看着镜头，比咱们俩都严肃。"],
	"steppe": ["天太大了，两个人只占了一个角。", "马打了个响鼻，镜头晃了一下。"],
	"snowtown": ["雪厚得把声音都吃了，只听见火在响。", "一村子的灯，有一盏是给赶路的人留的。"],
	"lantern": ["两盏灯，漂到看不见才走。", "桥洞和它的影子，拼成一个月亮。"],
	"greatwall": ["云在墙外头，人在墙里头。", "喊了一声，山替你们又喊了一遍。"],
	"bus": ["8 路车上照的，拐弯，糊了一半。", "坐过站了，都没说。"],
	"arcade": ["游戏厅里照的，脸让屏幕照成蓝的。", "差一点就抓着了，差了一下午。"],
	"hotel": ["人家的喜事，咱们俩笑得最厉害。", "饭店门口，兜里一把喜糖。"],
	"": ["这一张，背面留着写字。", "这张洗两份，一人一张。"],
}

## 最常回来的几个地方，字跟着画面换季。过了六十岁，同一处另留一句。
const SEASONAL := {
	"building": {
		"summer": ["楼道里有穿堂风。", "两家门一开，风就通了。"],
		"autumn": ["一楼炒什么，三楼也闻得见。", "隔着两扇门，说话不用大声。"],
		"winter": ["暖气管响一声，楼上也听得见。", "两家的暖气管，隔着墙也通着。"],
		"old": ["扶手磨得发亮。", "还是隔着那几块砖。"],
	},
	"roof": {
		"summer": ["楼顶的风，比楼下早来一会儿。", "凉席横过来，够躺俩。"],
		"winter": ["绳上的床单，冻得打不弯。", "楼顶风大，说话得挨近点儿。"],
		"old": ["上楼顶的梯子真陡。", "楼下一抬头，还看得见你俩。"],
	},
	"street": {
		"summer": ["树底下的长凳晒不着。", "长凳两头，一头坐一个。"],
		"autumn": ["车轮过去，落叶翻个面。", "从楼下往上喊，一声能叫下俩。"],
		"winter": ["早点铺的窗户蒙着一层白气。", "两家人的早点，一趟就带回去。"],
		"old": ["长凳还是那块木头。", "长凳上，还坐得下你俩。"],
	},
	"river": {
		"summer": ["台阶越往下，水印越深。", "桥底下，一句话能听见两回。"],
		"winter": ["河边的风，专往袖口里钻。", "站在上风口，能替另一个挡点风。"],
		"old": ["栏杆又刷过漆了。", "慢慢走，桥也就这么长。"],
	},
	"primary": {"old": ["课桌原来这么矮。", "现在排队，你俩得站最后。"]},
	"theatre": {"old": ["那只耳朵，还是短一截。", "你俩都白了头，驴没长大。"]},
	"park": {"old": ["湖边隔几步就有长椅。", "走慢点，话还没说完。"]},
}


static func _line(value: Variant) -> String:
	if not value is String:
		return ""
	return value.replace("\n", "").replace("\r", "").replace("\t", " ").strip_edges().left(12)


static func _place(id: String, scene: Dictionary) -> String:
	match id:
		"building": return "河畔里 · 三楼"
		"roof": return "河畔里 · 楼顶"
		"theatre": return "楼顶影戏班"
		"street": return "河畔里 · 楼下"
		"market": return "河畔里 · 早市"
		"rental": return "外地 · 出租屋"
		"newhome": return "河对岸 · 新家"
	var label := _line(scene.get("name"))
	return label if label != "" else "河畔里"


## scene 是 WorldView.scene。in_frame 只传画面里的人名，按青、梅排。pos 是脚下的世界坐标。
static func describe(scene: Dictionary, life: Dictionary, content: Dictionary, in_frame: Array,
		visiting: bool = false, pos: Vector2 = Vector2.INF) -> Dictionary:
	var id := str(scene.id) if scene.get("id") is String else ""
	# 楼顶和三楼共用 building 这张图，第一条地面是楼顶（content/maps/building.yaml）。
	var floors: Variant = scene.get("floors")
	if PuppetShow.near(scene, pos):
		id = "theatre"
	elif id == "building" and floors is Array and floors.size() >= 2 and pos.is_finite():
		if (floors[0] is int or floors[0] is float) and is_equal_approx(pos.y, float(floors[0])):
			id = "roof"

	var names := PackedStringArray()
	for raw in in_frame:
		var person := _line(raw)
		if person != "":
			names.append(person)
		if names.size() == 2:
			break
	var signature := "河畔里" if visiting or names.is_empty() else "  ×  ".join(names)

	# 逛逛借用第一天的景，不把临时的青、梅和三岁印上去。
	var date := "随手留影"
	var variant := ""
	var turn: Variant = life.get("turn")
	if not visiting and (turn is int or turn is float) and turn >= 0 and turn <= 1000 and int(turn) == turn:
		var age := int(LifeTime.at(int(turn)).age)
		var born := LifeTime.born_year(life, content)
		var season := LifeTime.season_of(int(turn))
		var year := "%d 年 · " % (born + age) if born > 0 else ""
		date = "%s%s · %d 岁" % [year, SEASON[season], age]
		variant = "old" if age >= 60 else season

	var lines: Array = SEASONAL.get(id, {}).get(variant, LINES.get(id, LINES[""]))
	return {"place": _place(id, scene), "date": date, "names": signature,
		"caption": lines[1 if names.size() == 2 else 0]}
