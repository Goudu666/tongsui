extends RefCounted
## 同一条街换成「现在」（2010 年以后）的时候，站着的人怎么换：名单（town_folk.gd、metro_folk.gd）一行不动，谁站哪、是谁都不变，
## 只换头、衣服、颜色和手里忙的。手艺人（掌勺的、剃头的、修鞋的、写粉笔字的）还是干活那身，手里的活也照旧。
## 名单里点了名的照 AT；没点名的照 IDLE 轮着来，所以新铺的一块不写也有「现在」的样子。

const HEADS := {"man": ["mop_young", "", "flax_young"], "woman": ["veil_young", "tea_young", "knot_young"], "aunt": ["", "wave_middle"], "uncle": ["", "stub_old"]}
## 上衣、下衣的颜色，照同一个模子的第几位轮着来；没写的照衣服自己的（wear.json）。大红、青绿是两个主角的，不用
const TINTS := {
	"man": [{}, {"top": "#4E5D78", "trim": "#435069", "bottom": "#3A3D48"}, {"top": "#C9A66B", "trim": "#B89558", "bottom": "#44526E"}, {"top": "#3F434E", "trim": "#353943", "bottom": "#7F8894"}],
	"woman": [{}, {"top": "#D9A9AE", "trim": "#CB999F", "bottom": "#4F5F7E"}, {"top": "#8E96B8", "trim": "#8088AC", "bottom": "#E6DFD0"}],
	"aunt": [{}, {"top": "#D27E5E", "trim": "#EFE2CF", "bottom": "#3E4050"}, {"top": "#5C86B4", "trim": "#E3E8EC"}],
	"uncle": [{}, {"top": "#6B6350", "trim": "#5D5645", "accent": "#A8763E"}, {"top": "#7C5A52", "trim": "#6C4D46", "accent": "#C9B08A"}],
	"granny": [{}, {"top": "#A8607C", "trim": "#8C4C66"}, {"top": "#4F6C94", "trim": "#405A7E"}],
	"grandpa": [{}, {"top": "#6E5A4A", "trim": "#5C4A3C", "leather": "#3E4A5C"}, {"top": "#56684F", "trim": "#475740", "leather": "#8A7A5E"}, {"top": "#8C93A0", "trim": "#5E6674", "leather": "#4A4440"}],
	"girl": [{}, {"top": "#8E6FB4", "trim": "#5F4A86", "bottom": "#4A3C70"}],
}
## 闲着的、坐着的、看报的，到了现在都低头看手机；说着话的还说话
const IDLE := {
	"man": ["scroll", "haul", "ring"],
	"woman": ["scroll", "selfie", "ring"],
	"aunt": ["ring", "scroll", "film"],
	"uncle": ["scroll", "ring"],
	"grandpa": ["scroll", "", "film"],
	"granny": ["", "scroll"],
	"worker": ["scroll"],
}
const FREE := ["", "gaze", "sit", "read"]
const STAND := {"haul": "ring", "selfie": "scroll", "rider": "scroll"}      ## 坐着做不了的，换成什么
const WHITE := {"top": "#F4F3EF", "trim": "#E4E6E6", "bottom": "#F2F0EA"}
const SCHOOL := {"top": "#EDF1F3", "trim": "#5F7FAE", "bottom": "#3F5F8F"}
## 点了名的：站在哪 → {做什么, 头, 模子, 照旧}。keep：手里照旧（当着班的、正忙着的）；garb：身上也照旧（校服、病号服、新郎的衬衫）；pal：颜色点名（护士、新娘一身白，女学生蓝白校服），这样的不戴零碎
const AT := {
	# 河畔里
	Vector2(-20.35, 23.98): {"as": "worker", "loop": "eat"},            # 送餐的坐下来先垫一口
	Vector2(-17.35, 26.45): {"loop": "scroll"},                          # 看车的老奶奶也刷上手机了
	Vector2(-55.30, 34.15): {"keep": true},
	Vector2(-60.0, 57.6): {"loop": "ring"},
	Vector2(-20.53, 57.37): {"keep": true},                              # 正剃着头，低不得
	Vector2(-21.90, 55.50): {"keep": true},                              # 还有一位看报的
	Vector2(-10.56, 53.85): {"loop": "scroll"},
	Vector2(-26.55, 9.5): {"keep": true},                                # 钓鱼的
	Vector2(1.15, -5.6): {"loop": "film", "head": "flax_young"},         # 桥上拍河
	# 小洋楼
	Vector2(-24.3, -34.65): {"loop": "selfie", "head": "tea_young"},     # 来逛的，跟旧书车合影
	Vector2(-55.0, -40.9): {"loop": "ring"},                             # 站牌底下：一个打电话，一个拉着箱子查路
	Vector2(-53.7, -40.65): {"loop": "haul", "head": "veil_young"},
	# 早市和戏台
	Vector2(-87.75, 33.35): {"as": "worker", "loop": "eat"},
	Vector2(-111.4, 59.60): {"keep": true},
	Vector2(-115.4, 56.90): {"loop": "film"},                            # 听戏的举着手机录
	Vector2(-61.55, 12.77): {"keep": true},                              # 露天剃头的
	Vector2(-53.3, 11.35): {"keep": true},                               # 遛鸟的
	# 公园和花堤
	Vector2(-85.1, -40.6): {"keep": true},                               # 收门票的
	Vector2(-89.9, -31.6): {"loop": "film"},                             # 给沙坑里的孩子录像
	Vector2(-109.05, -42.7): {"loop": "film", "head": "mop_young"},      # 桥上拍荷花
	# 学校街
	Vector2(95.4, 36.6): {"garb": true, "keep": true},                   # 中学生还是那身蓝白校服
	Vector2(91.9, 43.15): {"keep": true, "pal": SCHOOL},
	Vector2(80.9, 42.9): {"keep": true, "pal": SCHOOL, "head": "knot_young"},
	# 单位大院和医院
	Vector2(86.4, -54.9): {"keep": true, "pal": WHITE, "head": "knot_young"},                  # 护士，和轮椅上的老人
	Vector2(86.4, -54.15): {"garb": true, "keep": true},
	Vector2(77.9, -38.7): {"as": "worker", "loop": "rider"},             # 写字楼门口找门牌的，从夹公文包的换成送餐的
	# 老厂和火车站
	Vector2(140.0, 65.1): {"loop": "selfie", "head": "tea_young"},       # 对着镜子拍
	Vector2(131.2, 68.0): {"keep": true},                                # 端着盆去洗澡的
	Vector2(123.05, 47.75): {"keep": true},                              # 看炉子的
	Vector2(129.7, 16.5): {"loop": "haul", "head": "veil_young", "pal": {}},        # 买票的拉着箱子
	Vector2(134.0, 36.0): {"keep": true},                                # 蹬三轮的
	Vector2(145.9, 15.8): {"keep": true},                                # 列车员
	# 市中心
	Vector2(13.2, -45.4): {"keep": true},                                # 退远了看海报的画匠
	Vector2(-6.5, -44.5): {"loop": "selfie", "head": "tea_young"},
	Vector2(-11.4, -62.6): {"keep": true},                               # 写水字的
	Vector2(22.5, -22.2): {"keep": true},                                # 门童
	Vector2(27.0, -21.6): {"keep": true, "pal": WHITE, "head": "veil_young"},                  # 一对新人
	Vector2(27.7, -21.0): {"garb": true, "keep": true},
	Vector2(34.9, -19.7): {"loop": "film"},                              # 拍河上的船
	# 地铁站、车厢（metro_folk.gd，后头那个数是 z）
	Vector2(-8.3, 3.15): {"loop": "haul", "head": "mop_young"},
	Vector2(-24.6, 7.62): {"loop": "scroll", "head": "flax_young"},
	Vector2(-14.4, 5.42): {"keep": true},
}


## w：名单里的一行；n：同一个模子的第几位。返回 {model, loop, pal, season, now, plain}：now 是不是换了现在的衣服，plain 是不戴零碎的：送餐的戴着头盔，台上唱戏的不挂耳机
static func turn(w: Array, n: int, season: String) -> Dictionary:
	var kind := str(w[0])
	var at: Array = w[3]
	var set_: Dictionary = AT.get(Vector2(at[0], at[at.size() - 1]), {})
	var doing := str(w[5])
	var loop := doing
	if set_.has("loop"):
		loop = set_.loop
	elif doing in FREE and not set_.has("keep") and IDLE.has(kind):
		var rows: Array = IDLE[kind]
		var one: String = rows[n % rows.size()]
		loop = one if one != "" else doing
	if (w[6] as Dictionary).has("seat") and loop in STAND:
		loop = STAND[loop]
	var body := str(set_.get("as", kind))
	var rider: bool = body != kind or loop == "rider"
	if body == "worker" and not rider:      # 手艺人还是干活那身
		return {"kind": kind, "model": "folk_worker", "loop": loop, "pal": {"top": w[1], "bottom": w[2]}, "season": season, "now": false}
	if set_.has("garb"):
		return {"kind": kind, "model": "folk_" + kind, "loop": loop, "pal": {"top": w[1], "bottom": w[2]}, "season": season, "now": false, "plain": true}
	var heads: Array = HEADS.get(body, [""])
	var head := str(set_.get("head", heads[n % heads.size()]))
	var tints: Array = TINTS.get(body, [{}])
	return {"kind": kind, "model": "folk_" + body + ("@" + head if head != "" else ""), "loop": loop, "pal": set_.get("pal", tints[(n + n / heads.size()) % tints.size()]), "season": "now_" + season, "now": true, "plain": rider or doing == "sing" or set_.has("pal")}


## 夏天的颜色淡一档，和 town_folk.gd 一样；衣服自己的颜色（没写的）不动
static func paint(pal: Dictionary, season: String) -> Dictionary:
	var out := pal.duplicate()
	if season == "summer":
		for k: String in ["top", "trim"]:
			if out.has(k):
				out[k] = "#" + Color(str(out[k])).lerp(Color("#F4EEE1"), 0.30).to_html(false)
	return out
