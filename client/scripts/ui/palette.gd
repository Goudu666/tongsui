extends RefCounted
## 《同岁》配色：白纸、墨线，加青、梅两种专色。界面黑白为主，颜色只说谁、选中、高低（12-22 重做，见 docs/UI.md）

const PAPER := Color("#F6F1E6")
const PAPER_DARK := Color("#DCD5C4")
const INK := Color("#14121A")
const INK_SOFT := Color("#87838D")
const QING := Color("#0FA594")  ## 玩家 A 的颜色
const MEI := Color("#E5264A")   ## 玩家 B 的颜色
const OVERLAP := Color("#46205A")  ## 两色叠印
const LAMP := Color("#F5B62E")     ## 灯黄：只给奖励和光（涨分、过线、拉钩兑现），不当底色

# ---- 只是四色的几档深浅，不另加颜色 ----
const PAPER_HI := Color("#FFFDF8")   ## 白纸：卡片、按钮
const INK_MID := Color("#4B4854")    ## 第二层的字（说明、单位）：白纸上看得清
const HAIR := Color(0.055, 0.051, 0.075, 0.2)  ## 卡片里分区的细线（INK 20%）
const SHADE := Color(0.055, 0.051, 0.075, 0.26)  ## 纸片底下垫的那一层影子，不印专色时用
const QING_HOT := Color("#2BE8CC")   ## 青、梅压在黑底上当字用时提亮一档
const MEI_HOT := Color("#FF5C7C")

# 字级：横屏 1080 高的设计稿，手机横拿时 1px ≈ 0.063mm。最小 24（约等于手机上 10pt 的说明字），正文 34。
# 新写的界面只用这几档，别再随手写 22、29。
const FS_HERO := 64    ## 年纪、弹窗里的大标题
const FS_TITLE := 52   ## 卡片标题
const FS_H := 40       ## 小标题、按钮大字
const FS_BODY := 34    ## 正文
const FS_LABEL := 28   ## 标签、次要按钮
const FS_CAPTION := 24 ## 说明、单位（最小）

# 留白：8 的倍数
const SP_XS := 8
const SP_S := 16
const SP_M := 24
const SP_L := 40
const SP_XL := 64

# 线：外框 2.5，纸片里分区 1.5
const LINE := 2.5
const LINE_HAIR := 1.5

# 动效：短的给按下、提示，中的给卡片落下，长的给整屏
const T_FAST := 0.14
const T_BASE := 0.26
const T_SLOW := 0.42

const ROLE_NAME := {"qing": "青", "mei": "梅"}
const WEALTH_NAME := ["清贫", "小康", "殷实"]
const STAT_NAME := {"body": "体魄", "mind": "心智", "charm": "魅力", "luck": "运气"}
const NEED_NAME := {"hunger": "饱腹", "energy": "精力", "mood": "心情", "clean": "清洁"}

## 字（docs/UI.md「字」）：正文思源黑体半粗，按钮和标签思源黑体最粗，大标题思源宋体最粗（老报纸、课本那种），大号数字 Anton。
## 都由 tools/fetch_addons.sh 拉、tools/subset_font.py 裁；没拉过字体（单测、新克隆的仓库）全退回系统字体
const BODY_PATH := "res://fonts/SansSC-Semi.ttf"
const BLACK_PATH := "res://fonts/SansSC-Black.ttf"
const SERIF_PATH := "res://fonts/SerifSC-Black.ttf"
const NUM_PATH := "res://fonts/Anton-Regular.ttf"
const FONT_PATH := "res://fonts/LXGWWenKai-Regular.ttf"
const ROUND_FONT_PATH := "res://fonts/ChillRoundF.ttf"  ## 3D 店招还用它（圆头圆角，像玩具上印的字）
static var _fonts: Dictionary = {}


static func role_color(role: String) -> Color:
	return QING if role == "qing" else MEI


## 压在黑底上的那一档亮色
static func hot(role_or_color: Variant) -> Color:
	if role_or_color is Color:
		return QING_HOT if role_or_color == QING else (MEI_HOT if role_or_color == MEI else role_or_color)
	return QING_HOT if role_or_color == "qing" else MEI_HOT


static func _face(path: String, backup: Array) -> Font:
	if _fonts.has(path):
		return _fonts[path]
	var out: Font = null
	if ResourceLoader.exists(path):
		out = load(path)
		if out is FontFile:
			out.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			var chain: Array[Font] = []
			for b in backup:
				if ResourceLoader.exists(b):
					chain.append(load(b))
			out.fallbacks = chain
	else:
		for b in backup:
			if out == null and ResourceLoader.exists(b):
				out = load(b)
	if out == null:
		out = ThemeDB.fallback_font
	_fonts[path] = out
	return out


## 正文
static func font() -> Font:
	return _face(BODY_PATH, [ROUND_FONT_PATH, FONT_PATH])


## 按钮、标签、名牌
static func display() -> Font:
	return _face(BLACK_PATH, [BODY_PATH, ROUND_FONT_PATH, FONT_PATH])


## 大标题
static func serif() -> Font:
	return _face(SERIF_PATH, [BLACK_PATH, BODY_PATH, ROUND_FONT_PATH, FONT_PATH])


## 手写的字（信、纸条）：霞鹜文楷，GB2312 全收，玩家自己打的字也写得出
static func hand() -> Font:
	return _face(FONT_PATH, [ROUND_FONT_PATH])  # 别把正文那套挂上：正文自己就拿文楷垫底，会绕成一圈


## 大号数字（年纪、分数、钱）
static func num() -> Font:
	return _face(NUM_PATH, [BLACK_PATH, BODY_PATH, FONT_PATH])


## 这个字号该用哪套：标题那么大的用宋体，小标题用最粗的黑体，正文用半粗
static func face(fs: int) -> Font:
	if fs >= FS_TITLE:
		return serif()
	return display() if fs >= FS_H else font()


static func clock(minute: float) -> String:
	var m := int(minute)
	return "%02d:%02d" % [m / 60, m % 60]
