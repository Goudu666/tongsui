extends CanvasLayer
## 实时 3D 的舞台：把一张横版图换成真的 3D 场景，人换成 3D 小人，其余（互动点、名字牌、气泡、HUD、雨雪）还是 2D 画在上头。
##
## 怎么和 2D 对上：2D 的世界坐标 1 像素 = 1 厘米。3D 里 X = x / 100，Y = (这张图最下一层地面 − y) / 100，人走的那条线是 Z = 0。
## 镜头是「移轴镜头」：相机比取景框中心高 LIFT 米、镜头平着朝 -Z 看，再把取景框往下平移（frustum_offset），
## 于是 Z = 0 这个面上的东西和 2D 镜头（Camera2D）看到的世界矩形逐像素重合——2D 的点位、名字牌、气泡照旧对得上人；
## 同时人眼比街面高，看得见人行道的进深、桌面、地上的影子，前面的东西大、后面的楼小，是真透视。
##
## 画面：SubViewport 里实时渲染（真阴影、天光、雾、夜里路灯和亮窗），再缩一张四分之一的糊图，
## 最后 post3d.gdshader 合成：移轴虚化（只有人站的那一条清楚）、透光、冷暖调色、暗角、颗粒（数在 look3d.gd）。
## 兼容渲染器（手机上最稳的那个）没有景深，所以虚化是自己做的；这也是为什么装在 CanvasLayer -1：在世界 2D 层底下。
##
## 哪张图有 3D：BUILDERS（每张图都有，一张一个 *3d.gd，都从 set3d.gd 派生；12-22 起的新图从 place3d.gd 派生）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Note3D := preload("res://scripts/world3d/note3d.gd")
const Contacts := preload("res://scripts/world3d/contacts3d.gd")
const Umbrella := preload("res://scripts/world3d/shared_umbrella.gd")
const Kit := preload("res://scripts/world3d/kit3d.gd")
const BLUR := preload("res://shaders/3d/blur_down.gdshader")
const POST := preload("res://shaders/3d/post3d.gdshader")
const Sky3D := preload("res://scripts/world3d/sky3d.gd")
const Look := preload("res://scripts/world3d/look3d.gd")
const Mood := preload("res://scripts/world3d/mood3d.gd")
const Cine := preload("res://scripts/world3d/cine3d.gd")
const Traces := preload("res://scripts/world3d/traces3d.gd")
const Nest := preload("res://scripts/world3d/nest3d.gd")
const Strung := preload("res://scripts/world3d/pair3d.gd")
const Weld := preload("res://scripts/world3d/weld3d.gd")
const Pool := preload("res://scripts/world3d/pool3d.gd")
const Chores := preload("res://scripts/world3d/chores3d.gd")
const Trades := preload("res://scripts/world3d/trades3d.gd")
const Ballroom := preload("res://scripts/world3d/ballroom3d.gd")
const Curtain := preload("res://scripts/world3d/curtain3d.gd")
const Ink := preload("res://scripts/world3d/ink3d.gd")
const Leisure := preload("res://scripts/world3d/leisure3d.gd")
const UP := Trades.OWN + Leisure.OWN + Ink.OWN      ## 站着做、不坐场景里现成桌椅的那几样

## 每张图的搭法脚本用到再读（builder()）：所有图的脚本一起解析太慢，标题页一张也用不上
const BUILDERS := {
	"street": "res://scripts/world3d/street3d.gd", "building": "res://scripts/world3d/building3d.gd", "river": "res://scripts/world3d/river3d.gd",
	"primary": "res://scripts/world3d/primary3d.gd", "middle": "res://scripts/world3d/middle3d.gd", "across": "res://scripts/world3d/across3d.gd",
	"market": "res://scripts/world3d/market3d.gd", "park": "res://scripts/world3d/park3d.gd", "seaside": "res://scripts/world3d/seaside3d.gd",
	"village": "res://scripts/world3d/village3d.gd", "newhome": "res://scripts/world3d/newhome3d.gd", "hospital": "res://scripts/world3d/hospital3d.gd",
	"away": "res://scripts/world3d/away3d.gd", "rental": "res://scripts/world3d/rental3d.gd",
	"yard": "res://scripts/world3d/yard3d.gd", "villa": "res://scripts/world3d/villa3d.gd",
	"tongzi": "res://scripts/world3d/tongzi3d.gd", "compound": "res://scripts/world3d/compound3d.gd",
	"fair": "res://scripts/world3d/fair3d.gd", "cinema": "res://scripts/world3d/cinema3d.gd",
	"library": "res://scripts/world3d/library3d.gd", "station": "res://scripts/world3d/station3d.gd", "funfair": "res://scripts/world3d/funfair3d.gd",
	"zoo": "res://scripts/world3d/zoo3d.gd", "store": "res://scripts/world3d/store3d.gd",
	"lane": "res://scripts/world3d/lane3d.gd", "hotel": "res://scripts/world3d/hotel3d.gd",
	"bus": "res://scripts/world3d/bus3d.gd", "arcade": "res://scripts/world3d/arcade3d.gd",
	"nook": "res://scripts/world3d/nook3d.gd", "greatwall": "res://scripts/world3d/greatwall3d.gd",
	"lantern": "res://scripts/world3d/lantern3d.gd",
	"snowtown": "res://scripts/world3d/snowtown3d.gd",
	"blossom": "res://scripts/world3d/blossom3d.gd",
	"campus": "res://scripts/world3d/campus3d.gd",
	"steppe": "res://scripts/world3d/steppe3d.gd",
	"lijiang": "res://scripts/world3d/lijiang3d.gd",
	"dunes": "res://scripts/world3d/dunes3d.gd",
	"beacon": "res://scripts/world3d/beacon3d.gd",
	"aquarium": "res://scripts/world3d/aquarium3d.gd",
	"ownshop": "res://scripts/world3d/ownshop3d.gd",
}
const INDOOR_SETS := ["building", "hospital", "rental", "aquarium"]  ## 整图室内，下雨时不打伞
## 天边没有楼的地方。别的图镜头转到边上、看过了搭的景，天边有一排远楼接着（ink_sky 的 town）
const WILD := ["village", "seaside", "park", "zoo", "greatwall", "lantern", "snowtown", "blossom", "river", "steppe", "lijiang", "dunes", "beacon"]
const DARK_SKY := ["dunes", "steppe", "snowtown", "greatwall"]   ## 夜里没有城里灯光的地方：天上看得见银河（ink_sky 的 galaxy）
## 每张图的主色（影子往这儿偏）：一进门就知道到了哪儿。没写的用时段自己的影紫
const SET_TINT := {
	"building": "#6e6476",   # 老楼：米黄墙背光的灰紫（偏青会把墙压成灰泥）
	"primary": "#4a5fa0", "middle": "#3d5c94",   # 学校：校服蓝
	"market": "#74587a",     # 早市：棚子底下的藕灰
	"hospital": "#3a7a7c",   # 医院：药水绿
	"rental": "#7a6a72",     # 出租屋：旧墙的暖灰
	"newhome": "#8f7f78",    # 新家：暖灰，屋里的白墙互相照着，暗的那面也是暖的
	"park": "#2f6668", "river": "#33588a", "seaside": "#2f6aa0",
	"village": "#5a5a48",    # 乡下：土和草
	"away": "#66609c",       # 外地：灰一点的霓虹紫
	"yard": "#77605e",       # 大杂院：煤烟和旧木头的褐
	"villa": "#74708c",      # 小洋楼：绒布的灰蓝
	"tongzi": "#5c6a5e",     # 筒子楼：绿墙裙和油烟
	"compound": "#6d5f52",   # 单位大院：红砖和松树
	"fair": "#7a3a52",       # 庙会：灯笼底下的绛红
	"cinema": "#5a4a80",     # 电影院：散场以后的紫
	"library": "#4f6a5c",    # 图书馆：台灯罩子的绿
	"station": "#5a6470",    # 火车站：铁和煤的灰蓝
	"funfair": "#7a4f8a",    # 游乐场：棉花糖的粉紫
	"zoo": "#5f7a52",        # 动物园：林子和竹子
	"store": "#8a5a48",      # 百货大楼：铜和酒红
	"lane": "#6f7476",       # 老街：青砖
	"hotel": "#8c4a3a",      # 饭店：红毯和铜
	"bus": "#6f7a78",        # 公交车：车帮的灰绿
	"nook": "#76706a",       # 小院：白墙和红砖中间的暖灰
	"blossom": "#c97f92",    # 花堤：花影里的粉
	"steppe": "#4f6f96",     # 草原：天的蓝
	"lijiang": "#4a7f86",    # 漓江：水里的青
	"ownshop": "#7a6470",    # 自己的店：灯底下的藕灰
	"aquarium": "#2f6fb0",   # 水族馆：水的蓝
	"beacon": "#4a6fa0",     # 灯塔岛：海上的蓝
	"dunes": "#6a5a9a",      # 月牙泉：沙子背光那面的紫
	"campus": "#7a6a8a",     # 大学：金黄底下的藕紫（黄的对面）
	"snowtown": "#5a6fa0",   # 雪乡：雪地里的蓝
	"lantern": "#4a4f86",    # 河湾：水面的靛蓝
	"greatwall": "#5a6a96",  # 长城：山影的蓝
	"arcade": "#4a4468",     # 游戏厅：暗紫，屏幕的光
}
const SLANT_SETS := ["aquarium", "ownshop", "building", "hospital", "rental", "newhome", "yard", "villa", "library", "station", "tongzi", "compound", "store", "lane", "hotel", "bus", "arcade", "nook"]  ## 大半是屋里：太阳压低，窗棂的影子落得到后墙
const CLASS_SETS := ["primary", "middle", "campus"]  ## 一半操场一半教室：太阳放低一点，照得进教室
static var _builders := {}
const DIST := 6.5    ## 相机离人走的那条线多远（米）
const BACK := Vector2(3.5, 1.05)   ## stand_back 退到头：远几米、高几米（不退的话车占满半屏，轮子被画面底边切掉）
const LIFT := 0.5    ## 相机比取景框中心高多少（米）：看得见地面的进深
const WHOLE_MID := 1.545  ## 整幅的时候，画面正中离地多高（米；world_view 的 VIEW_3D 一半减去 FOOT_ROOM_3D）
const NEAR := 0.5
const FIG_SCALE := 1.3  ## 人比房子放大一点（微缩模型里人偶总是偏大，脸才看得清；2D 精灵放大 1.5）  改了要同步 actor.gd 的 BODY_3D_K（头顶的字）
## 总开关：关掉就全走 2D（单测、性能探针、对比截图用）
static var enabled := true
## 玩家在菜单里选的画面：auto 自动（吃力就自己降，实在带不动才退回 2D）/ on 实时 3D（手机上照样会降画质，但不退 2D）/ off 2D；"" 还没读设置
static var mode := ""
## 自动模式下画质降到底还是太卡、退回了 2D；记在设置里，换了新版本或菜单里再选一次就重试
static var auto_off := false
## 稳帧（pace3d.gd）这会儿定的：锁帧第几挡（0 是快的那一挡）、画质第几级（0 最好）。也记在设置里，下回开机接着用
static var gear := 0
static var rung := 0
static var smooth := false      ## 菜单里点了「更顺」：手机上一直画快挡那么多帧，不歇
static var _idle := false    ## 这会儿歇着（rest3d.gd）
static var _gears: Array = []   ## 这台手机的几挡；头一回问完记下来，后面歇一歇、换个挡都照它
const VIDEO_CFG := "user://video.cfg"
const TUNE := 3             ## 画质怎么分级改过就加一：以前量出来的不作数，重新量
## 画质一级一级怎么降：[少画多少像素, 减面阈值放大几倍, 影子贴图几成]。先省像素，人站得近，减面留到后头
const RUNGS := [[1.0, 1.0, 1.0], [0.85, 1.0, 1.0], [0.72, 1.3, 0.5], [0.6, 1.6, 0.5]]
const TALL := 1080.0        ## 手机上 3D 最多画这么多行：2K 屏、平板的点密得多，再细眼睛分不出，显卡却按点数算钱。字和界面照旧按屏幕的点画
const Pace := preload("res://scripts/world3d/pace3d.gd")
const Vistas := preload("res://scripts/world3d/vistas.gd")
const Heat := preload("res://scripts/world3d/heat3d.gd")
## 菜单里每选一次画面就加一：该从头再量一回（set_mode 是静态的，碰不到舞台上的计数）
static var _watch_gen := 0

signal fell_back            ## 画质降到底还是太卡，刚退回 2D（world_view 换回 2D、提示一句）

var pace := Pace.new()
var _seen_gen := 0
var _last_us := 0               ## 上一帧是什么时候（微秒）：引擎给的 delta 抹平过，量不准
var _heat_t := 5.0

var pool := Pool.new(self)        ## 下水游泳的人
var _shown_for := 0.0             ## 到这张图几秒了
var cine := Cine.new()           ## 镜头自己的动作：开场、推背景、跟走

var world: Node = null          ## world_view
var _nest: Dictionary = {}      ## 自己攒回来的东西摆在哪（WORLD.part_home，nest3d.gd）
var vp: SubViewport             ## 实时 3D
var soft_vp: SubViewport        ## 四分之一糊图
var glow_vp: SubViewport        ## 十六分之一：亮处透出来的光（look3d.gd）
var out: TextureRect            ## 合成到屏幕
var post: ShaderMaterial
var root3d: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var fill: DirectionalLight3D    ## 只照人的补光（从镜头这边来，不投影）：夜里、逆光时脸不黑
var rim: DirectionalLight3D     ## 只照人的轮廓光（从人背后斜上方来，不投影）：头发、肩膀描一道亮边，手办一样从背景里「跳」出来
var rim_b: DirectionalLight3D   ## 夜里从另一边再勾一道：深色头发、深色裤子贴着黑墙，只勾一边还是糊的。游戏厅、旱冰场一粉一青
const FIG_LAYER := 2            ## 人身上多一层渲染层，补光只照这一层
var env: Environment
var sky: ShaderMaterial
var set3d: Node3D = null        ## 眼前这张图的 3D（builder 搭出来的）
var _sets: Dictionary = {}      ## 图 id -> 搭好的 3D（不在眼前的藏着）
var _recent: Array = []         ## 最近去过的有 3D 的图，最后一个是眼前这张
const KEEP_SETS := 3            ## 最多留几张搭好的图（楼下、楼里，再加一张）
var scene_id := ""
var _strung: Dictionary = {}    ## 两个人合着做成的那几样夹在谁家的绳子上（WORLD.part_pair.line，pair3d.gd）
var ground_y := 760.0           ## 这张图最下一层地面（世界 y）
var figures: Dictionary = {}    ## role -> Figure
var notes: Dictionary = {}      ## role -> 我贴在 TA 背上那张的笔画（duet/back_ui.gd）；TA 的手机上永远是空的
const LINE_LOOK := 6.0         ## 绳子上新夹了一样，退开看几秒
var look_wide := 0.0           ## 还要退开看几秒（world_view.gd 的 _push_want）
var _strung_seen := ""
var stand_back := 0.0          ## 车、墙从镜头跟前过（ride3d.gd）：镜头退几步给它让地方，0 不退、1 退到头
var riding: Dictionary = {}     ## 正坐在车里、正钻胡同的（ui/lift_ui.gd）：人先不画
var folk_figs: Dictionary = {}  ## 街坊、路人的 2D 节点 -> Figure
var minute := 480.0
var night := 0.0
var _lit := Vector2(-99.0, 0.0)  ## 眼下的光是照几点、几成黑算的
var season := "spring"
var means := {}
var weather := ""
var today := ""                   ## 外头今天下的（只管积雪，不管天阴不阴）
var look := "childhood"
var _umbrella: Umbrella
var _ball: MeshInstance3D       ## 两人对踢的那个球
var _render_scale := 1.0
var _covers := {}               ## 谁正把街景整个盖着（nap）
var _lamps: Array = []          ## [OmniLight3D, 在不在镜头附近]
var _lamp_on := 0.0             ## 路灯这会儿亮几成（天黑、阴雨）
## 这一刻的光（剧情镜头用）：空着就照钟点来。能写的有 key 主光色、sun 太阳往哪走（Vector3）、rim [往哪照, 颜色, 多亮]、
## lamp 灯开几成、ratio 光比。写完叫一声 _apply_time()，演完清空再叫一声
var moment := {}
var swell := 0.0             ## 副歌涨到几成（audio/main_observer.gd 每帧写）：人的边光、灯晕、霓虹跟着亮一点
var _swell := 0.0
var age := ""               ## 几岁了（五个阶段键）。和 look（街上是哪个年代）不是一回事
var _mood := "child"         ## 这会儿跟着哪首歌的颜色（mood3d.gd）
var _tone: Dictionary = Mood.tone("child")
var _zone := ""              ## 人在哪一段（只记有自己的歌的，Mood.ZONES）
var _fade := Mood.FADE
var _tone_from := {}
var _tone_t := 1.0
var lens: Object = null         ## 谁接管了镜头（拍照的 photo_rig3d.gd、剧情镜头）：不为空就叫它的 aim(cam) 摆，移轴镜头歇着
var _borrowed := {}             ## 拍照时借来的钟点和天气：{minute, night, weather}；真的那份记在 _real 里，还的时候放回去
var _real := {}
## 拍照时摆的姿势（photo_finder.gd 给，空的就是没摆）：duet / emote / loop 三样里挑一样，t 停在第几秒，turn {qing, mei} 各转多少弧度，n 第几回。
## 只摆 3D 小人，2D 那边的站位、在做的事都不动，不走服务器
var pose := {}
## 剧情镜头（director3d.gd）给两个人派的戏：角色 → {at: 站哪儿（3D，米）, dir: ±1 脸朝哪边, turn: 整个人转多少（弧度）, emote / loop / n: 演什么, gone: 不出场}。
## 没写的照平时的来。只挪这台机器上的 3D 小人，服务器上的站位、2D 那份都不动
var cast := {}
var _was_cast := false
var hush := false               ## 拍照时请街坊路人让一让：站在人后头、从镜头跟前走过去的都先不画


func _init() -> void:
	layer = -1
	# 等相机、人（Camera2D、Actor）这一帧都挪完了再对 3D：不然 3D 拖一帧，走路时出口牌、名字、点位圈
	# 跟 3D 里的东西错开十几像素，一停下又弹回去
	process_priority = 100
	want_3d()  # 读一下设置
	Figure.lean = phone()
	_take_pace()
	_build_viewports()
	_build_world()
	_fit()
	visible = false
	set_process(false)


func _ready() -> void:
	_resize()
	get_viewport().size_changed.connect(_resize)


func _build_viewports() -> void:
	soft_vp = SubViewport.new()
	soft_vp.disable_3d = true
	soft_vp.transparent_bg = false
	soft_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	glow_vp = Look.glow_view(soft_vp)
	add_child(glow_vp)
	# 3D 的那个挂在糊图下面：子视口先画，糊图这一帧就拿得到新画面（不会拖一帧的影）
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if phone() else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 1024
	soft_vp.add_child(vp)
	var down := TextureRect.new()
	down.texture = vp.get_texture()
	down.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	down.stretch_mode = TextureRect.STRETCH_SCALE
	down.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bm := ShaderMaterial.new()
	bm.shader = BLUR
	bm.set_shader_parameter("src", vp.get_texture())
	down.material = bm
	soft_vp.add_child(down)
	out = TextureRect.new()
	out.texture = vp.get_texture()
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_SCALE
	out.set_anchors_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = POST
	post.set_shader_parameter("sharp", vp.get_texture())
	post.set_shader_parameter("soft", soft_vp.get_texture())
	post.set_shader_parameter("far_glow", glow_vp.get_texture())
	out.material = post
	add_child(out)


## 照机器和档位定画多细。减面阈值是「换成省面的那一级以后，轮廓最多挪几个像素」：
## 电脑上 2、手机上 6：相机从 10 米挪到 6.5 米以后，手机上原来的 4 省得不够，早市一屏回到了 47 万面（docs/STAGE3D.md「手机上」）
func _fit() -> void:
	_render_scale = (0.8 if phone() else 1.0) * float(RUNGS[rung][0])
	vp.mesh_lod_threshold = lod_px()
	RenderingServer.directional_shadow_atlas_set_size(int((2048 if phone() else 4096) * float(RUNGS[rung][2])), true)


## 是不是照手机的档位画。电脑上加 -- --phone 也算，好在电脑上看手机的画面、量手机的账
static func phone() -> bool:
	return handheld() or "--phone" in OS.get_cmdline_user_args()


## 真拿在手里的：安装包，还有手机浏览器里开的网页版（引擎管那个叫 web_android、web_ios，不算 mobile）
static func handheld() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


static func lod_px() -> float:
	return (6.0 if phone() else 2.0) * float(RUNGS[rung][1])


func _resize() -> void:
	var px: Vector2 = Vector2(get_tree().root.size) if is_inside_tree() else Vector2(1920, 1080)
	if px.x < 16.0:
		px = Vector2(1920, 1080)
	var k := _render_scale
	if phone():
		k = minf(k, TALL * float(RUNGS[rung][0]) / px.y)
	var size := Vector2i((px * k).round())
	vp.size = size
	soft_vp.size = Vector2i(maxi(4, size.x / 4), maxi(4, size.y / 4))
	Look.size_glow(glow_vp, size)
	var bm: ShaderMaterial = (soft_vp.get_child(1) as TextureRect).material
	bm.set_shader_parameter("src_px", Vector2(1.0 / size.x, 1.0 / size.y))
	sky.set_shader_parameter("dot_px", size.y / 1080.0 * 5.0)
	post.set_shader_parameter("dot_px", px.y / 1080.0 * 5.0)
	post.set_shader_parameter("soft_px", Vector2(1.0 / soft_vp.size.x, 1.0 / soft_vp.size.y))


func _build_world() -> void:
	# 全局参数 g_wet / g_snow / g_night 在 project.godot 的 [shader_globals] 里声明（运行时加会拖慢）
	root3d = Node3D.new()
	vp.add_child(root3d)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky = Sky3D.material()
	var sk := Sky.new()
	sk.sky_material = sky
	sk.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sk
	# 环境光就是这个时段的影色，不从天空算；写进去什么颜色出来就是什么颜色（docs/ART_DIRECTION.md 第 5 节）
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.fog_enabled = false
	env.glow_enabled = false
	env.adjustment_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 42.0
	sun.shadow_blur = 2.2
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	root3d.add_child(sun)
	fill = DirectionalLight3D.new()
	fill.shadow_enabled = false
	fill.light_cull_mask = FIG_LAYER
	fill.light_specular = 0.2
	fill.rotation = Vector3(-0.35, 0.25, 0.0)  # 从镜头左上方一点照过来
	root3d.add_child(fill)
	rim = DirectionalLight3D.new()
	rim.shadow_enabled = false
	rim.light_cull_mask = FIG_LAYER
	rim.light_specular = 0.35
	root3d.add_child(rim)
	rim_b = DirectionalLight3D.new()
	rim_b.shadow_enabled = false
	rim_b.light_cull_mask = FIG_LAYER
	rim_b.light_specular = 0.35
	rim_b.visible = false
	root3d.add_child(rim_b)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.near = NEAR
	cam.far = 260.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	root3d.add_child(cam)
	cam.current = true
	_ball = MeshInstance3D.new()
	_ball.mesh = Kit.ellipsoid(Vector3.ONE * 0.1, 16, 10)
	_ball.material_override = Kit.mat(Color("#F6F3EC"), 0.35)
	_ball.visible = false
	root3d.add_child(_ball)


## 这张图的搭法脚本（set3d.gd 的子类）。读过的记在 _builders 里：图拆掉以后脚本也不放，回来不用再解析一遍
static func builder(id: String) -> GDScript:
	if not _builders.has(id):
		_builders[id] = load(BUILDERS[id])
	return _builders[id]


## 这张图有没有 3D
static func supports(id: String) -> bool:
	return want_3d() and BUILDERS.has(id)


## 照设置该不该开 3D
static func want_3d() -> bool:
	_load_mode()
	return enabled and (mode == "on" or (mode == "auto" and not auto_off))


static func _load_mode() -> void:
	if mode != "":
		return
	mode = "auto"
	var cf := ConfigFile.new()
	if cf.load(VIDEO_CFG) == OK:
		mode = str(cf.get_value("video", "mode", "auto"))
		smooth = bool(cf.get_value("video", "smooth", false))
		if int(cf.get_value("video", "tune", 0)) == TUNE:
			gear = clampi(int(cf.get_value("video", "gear", 0)), 0, 2)
			rung = clampi(int(cf.get_value("video", "rung", 0)), 0, RUNGS.size() - 1)
			auto_off = bool(cf.get_value("video", "auto_off", false)) and str(cf.get_value("video", "ver", "")) == _version()
	if not mode in ["auto", "on", "off"]:
		mode = "auto"


## 菜单里换画面（重新选一次就清掉「测出太卡」的记录，再给 3D 一次机会）；save = false 出图工具用，不写设置
static func set_mode(m: String, save := true) -> void:
	_load_mode()
	mode = m if m in ["auto", "on", "off"] else "auto"
	auto_off = false
	gear = 0
	rung = 0
	_watch_gen += 1
	if save:
		_save_mode()


static func _save_mode() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "mode", mode)
	cf.set_value("video", "smooth", smooth)
	cf.set_value("video", "auto_off", auto_off)
	cf.set_value("video", "gear", gear)
	cf.set_value("video", "rung", rung)
	cf.set_value("video", "tune", TUNE)
	cf.set_value("video", "ver", _version())
	cf.save(VIDEO_CFG)


static func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## 这台机器上能锁的几挡帧数。电脑、网页不锁，照 30 帧算撑不撑得住
static func gears() -> Array:
	if not handheld():
		return [30.0]
	if _gears.is_empty():
		want_3d()
		_gears = Pace.gears_for(DisplayServer.screen_get_refresh_rate(), smooth)
	return _gears


## 把锁帧交给引擎。只锁手机；开机时也叫一回（main.gd），标题页、菜单跟着省电
static func apply_cap() -> void:
	if not handheld():
		return
	want_3d()
	var g := gears()
	_lock(float(g[-1] if _idle else g[mini(gear, g.size() - 1)]))


## 网页里不能用 max_fps：引擎在主线程上空转着等到点，画得少了，电一点没省。交给页面去隔着叫（web/shell.html）
static func _lock(fps: float) -> void:
	if OS.has_feature("web"):
		var beat: JavaScriptObject = JavaScriptBridge.get_interface("TongsuiBeat")
		if beat != null:
			beat.fps = fps
		return
	Engine.max_fps = Pace.cap_for(fps)


## 歇着、醒来（rest3d.gd 每帧说一声）
static func breathe(rest: bool) -> void:
	rest = rest and not smooth
	if rest == _idle:
		return
	_idle = rest
	apply_cap()


## 菜单里换「更顺」和「省电」
static func set_smooth(on: bool) -> void:
	_load_mode()
	smooth = on
	gear = 0
	_gears = []
	_watch_gen += 1
	_save_mode()
	apply_cap()


## 稳帧：3D 开着就一直量（pace3d.gd）。先锁帧，再降画质，降到底还是太卡才退回 2D；缓过来了自己往回试。
## 选了「实时 3D」：手机上一样管，只是不退 2D；电脑上不管（出图、录像要的就是最好那一级）
func _watch(delta: float) -> void:
	if _seen_gen != _watch_gen:
		_seen_gen = _watch_gen
		_take_pace()
		_fit()
		_resize()
	if auto_off or mode == "off" or (mode == "on" and not handheld()):
		return
	pace.rest = _idle
	pace.can_flat = mode == "auto"
	var what := pace.step(delta)
	if what == "":
		return
	gear = pace.gear
	rung = pace.rung
	if what == "beat":
		_gears = pace.gears
	print("[3d] 稳帧：%s，锁 %d 帧，画质第 %d 级（上一段平均 %.1f ms，最慢百分之一 %.1f ms，掉帧 %d%%）" % [what, pace.gears[gear], rung, pace.stats.get("avg", 0.0), pace.stats.get("low", 0.0), int(pace.stats.get("miss", 0.0) * 100.0)])
	if what == "flat":
		auto_off = true
		_save_mode()
		fell_back.emit()
		return
	_save_mode()
	if what != "rung":
		apply_cap()
	else:
		_fit()
		_resize()


## 照记下来的挡位接着量
func _take_pace() -> void:
	var fresh := Pace.new()
	fresh.gears = gears()
	fresh.warm_at = 2 if smooth else 1
	fresh.last_rung = RUNGS.size() - 1
	gear = mini(gear, fresh.gears.size() - 1)
	fresh.gear = gear
	fresh.rung = rung
	fresh.heat = pace.heat
	fresh.saver = pace.saver
	pace = fresh
	apply_cap()


## 隔一阵问一回手机烫不烫
func _feel_heat(delta: float) -> void:
	_heat_t -= delta
	if _heat_t > 0.0 or not OS.has_feature("mobile"):
		return
	_heat_t = Heat.EVERY
	var h := Heat.read()
	if h.level != pace.heat or h.saver != pace.saver:
		print("[3d] 手机%s，余量 %.2f%s" % [["不烫", "温了", "烫了", "很烫"][h.level], h.room, "，开着省电" if h.saver else ""])
	pace.heat = h.level
	pace.saver = h.saver


## 切到后台再回来：头一帧隔了几分钟，头一秒多还在重新读东西，都不算
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_last_us = 0
		pace.restart()


## 换图：有 3D 的搭起来，没有的整层藏起来、2D 接手。
## 搭好的图按 id 留着（最多 KEEP_SETS 张，最久没去的先拆）：楼下 ↔ 楼里是一天来回好几趟的路，
## 每回都在主线程上整张重搭（几千个方块、一棵树十几团叶子）要卡一下。走到没有 3D 的图上也只是藏起来；
## 换成 2D、自动模式测出太卡，才真拆掉腾内存
func show_scene(sc: Dictionary) -> void:
	var id := str(sc.get("id", ""))
	if not supports(id):
		if want_3d():
			_hide_set()
		else:
			_clear()
		visible = false
		set_process(false)
		_live()
		return
	visible = true
	set_process(true)
	_live()
	var floors: Array = sc.get("floors", [760])
	ground_y = float(floors[-1])
	if id != scene_id or set3d == null:
		_hide_set()
		pool.clear()
		_shown_for = 0.0
		scene_id = id
		_redress()
		_zone = ""
		set3d = _sets.get(id)
		if set3d == null or not is_instance_valid(set3d):
			set3d = builder(id).new()
			set3d.stage = self
			root3d.add_child(set3d)
			set3d.build(sc, look, season)
			if set3d.has_method("boughs"):
				set3d.boughs(id)
			set3d.harden()
			Weld.weld(set3d, set3d._hard)
			_sets[id] = set3d
			_prime_lamps()
			# 刚搭了一张新图（头一回编它的 shader、建阴影图），这几秒不算：出生在楼里，一开局下楼正撞上测速窗口，
			# 搭街那几帧几百毫秒就能把平均拉过线、退回 2D 还记进设置
			pace.restart()
		_recent.erase(id)
		_recent.append(id)
		while _recent.size() > KEEP_SETS:
			var old: String = _recent.pop_front()
			if _sets.has(old) and is_instance_valid(_sets[old]):
				(_sets[old] as Node).queue_free()
			_sets.erase(old)
		if ease_in:
			Figure.trim(KEEP_FOLK)
		_lamps = set3d.lamps if "lamps" in set3d else []
		# 藏着的时候年代、季节可能变过：拿出来先对一遍
		if set3d.has_method("set_look"):
			set3d.set_look(look)
		if set3d.has_method("set_season"):
			set3d.set_season(season)
	set3d.visible = true
	_redress()
	_retone(true)
	_apply_time()
	_apply_season()
	recall()
	cine.enter(id)
	cine.tick(0.0, 0.0)
	# 当场就把镜头、人摆到位：不然头一帧（头一回还要编译 shader，卡好一会儿）用的是上一张图/原点的镜头，
	# 满屏灰地、看不见人，出口牌悬在半空
	if world != null:
		_sync_camera()
		_sync_actors(0.0)


## 街景正被整个盖着
func napping() -> bool:
	return not _covers.is_empty()


## 有别的东西把街景整个盖住了（双人戏、拼一片天、相册）：who 说一声，3D 就不画、人偶也不摆姿势，都掀开了才接着来
func nap(who: String, on: bool) -> void:
	if on:
		_covers[who] = true
	else:
		_covers.erase(who)
	_live()


## 这会儿看得见才画
func _live() -> void:
	var on := visible and _covers.is_empty()
	root3d.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for v: SubViewport in [vp, soft_vp, glow_vp]:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## 引擎给「身上照着灯」和「没照着灯」的同一样材质各编一份着色器，用到才编：白天进的街，天一黑几十盏灯一起亮，正玩着就卡一下。
## 刚搭好的头三帧挂一盏罩得住全场、暗得看不见的灯，趁着换图的工夫把有灯的那份也编了
func _prime_lamps() -> void:
	var l := OmniLight3D.new()
	l.omni_range = 80.0
	l.light_energy = 0.0001
	l.shadow_enabled = false
	l.position = Vector3(cam.position.x, 2.0, 2.0)
	root3d.add_child(l)
	if not is_inside_tree():
		l.queue_free()
		return
	for i in 3:
		await get_tree().process_frame
	if is_instance_valid(l):
		l.queue_free()


## 地方记得他们（traces3d.gd）：照手上这份人生，把两个人一起做过的事留下的痕迹摆到现在这张图上。账没变就不动
func recall() -> void:
	var main: Node = world.get_parent() if world != null else null
	if main != null and "life" in main:
		Traces.put(set3d, scene_id, main.life, season)
	nest(_nest)
	strung(_strung)


## 自己攒回来的东西（nest3d.gd）：WORLD.part_home 来了新的一份、换了图都来一趟。摆的没变就不动。fresh 是刚搬进来的那样
func nest(part: Dictionary, fresh := "") -> void:
	_nest = part
	if world != null:
		Nest.couplets(set3d, world.get_parent())
	if part.is_empty() or world == null:
		return
	Nest.put(set3d, scene_id, part, str(world.my_role) if "my_role" in world else "qing", world.get_parent(), season, fresh)


## 两个人合着做成的，夹在屋里的绳子上（pair3d.gd）：来了新的一份、换了图都来一趟，没变就不动
func strung(line: Dictionary) -> void:
	_strung = line
	var ids := Strung.put(set3d, scene_id, line)
	var all: Array = (line.get("ids", []) as Array).slice(-Strung.MOST)
	var lamps := " %d" % Strung.lit(line)
	if _strung_seen == "" and all.size() > 1:   # 才进来：早先挂着的不算新的
		_strung_seen = str(all) + lamps
	if not ids.is_empty() and str(ids) + lamps != _strung_seen:   # 新夹上去一样、小灯多了一档：退开几步，让人看见
		_strung_seen = str(ids) + lamps
		look_wide = LINE_LOOK


## 2D 的雨雪不该落进去的框（世界坐标像素）：只有敞着前脸的屋里（set3d.open_dry，学校教室剖面、车棚）。
## 屋里的盒子按 Z = 0 面换算（前脸离那个面不到半米，差几个像素）
func weather_mask() -> Array:
	var out: Array = []
	if set3d == null or not ("open_dry" in set3d):
		return out
	for i in set3d.open_dry:
		var lo: Vector3 = set3d._dry_lo[i]
		var hi: Vector3 = set3d._dry_hi[i]
		out.append(Rect2(lo.x * 100.0, ground_y - hi.y * 100.0, (hi.x - lo.x) * 100.0, (hi.y - lo.y) * 100.0))
	return out


## 眼前这张图收起来（留着下回用），街坊路人拆掉（下张图的人不一样）
func _hide_set() -> void:
	_stow_umbrella()
	if set3d != null and is_instance_valid(set3d):
		set3d.visible = false
	set3d = null
	scene_id = ""
	_lamps = []
	_free_folks()


## 全拆：换成 2D、自动模式退回 2D
func _clear() -> void:
	_stow_umbrella()
	for s in _sets.values():
		if is_instance_valid(s):
			(s as Node).queue_free()
	_sets.clear()
	_recent.clear()
	set3d = null
	scene_id = ""
	_lamps = []  # 路灯跟着 set3d 一起拆了；留着的话换图/退回 2D 以后 _apply_lamps 每帧碰已释放的灯
	_free_folks()


func _free_folks() -> void:
	_seat_of.clear()
	pool.clear()
	_up.clear()
	for f in folk_figs.values():
		f.queue_free()
	folk_figs.clear()


## 年代（街上的店招、空调、防盗窗）
func set_look(p_look: String) -> void:
	look = p_look
	if set3d != null and set3d.has_method("set_look"):
		set3d.set_look(look)


## 几岁了（五个阶段）：颜色跟着这个年纪的歌走，长大那一下慢慢换
func set_age(p_age: String) -> void:
	if p_age == age:
		return
	var first := age == ""
	age = p_age
	_fade = Mood.FADE
	_retone(first or Cine.steady)
	_apply_time()


## 人走进、走出有自己的歌的那一段（旱冰场）：颜色跟着歌换
func _walk_zone(x: float) -> void:
	var at := ""
	for z: Dictionary in (world.get("map") as Dictionary).get("zones", []) if world.get("map") is Dictionary else []:
		if Mood.ZONES.has(str(z.id)) and str(z.get("scene", "")) == scene_id and x >= float(z.rect[0]) and x < float(z.rect[0]) + float(z.rect[2]):
			at = str(z.id)
	if at == _zone:
		return
	_zone = at
	_fade = Mood.FADE_ZONE
	_retone(Cine.steady)
	_apply_time()


## 该用哪一套颜色（mood3d.gd）。换图当场换，长大走 Mood.FADE 秒
func _retone(at_once: bool) -> void:
	var want: String = Mood.pick(scene_id, age, _zone)
	if want != _mood:
		_mood = want
		_tone_from = {} if at_once else _tone
		_tone_t = 1.0 if at_once else 0.0
	elif at_once:
		_tone_t = 1.0
	_tone = Mood.mix(_tone_from, Mood.tone(_mood), smoothstep(0.0, 1.0, _tone_t))
	if set3d != null and set3d.has_method("set_tone"):
		set3d.set_tone(_tone)


## p_weather：这张图上正下着的（屋里的图是 ""，天不阴）；p_today：外头今天下的（楼里那张图下雪天楼顶、楼下照样积满）
func set_season(p_season: String, p_weather: String, p_today := "") -> void:
	if (p_season == "summer") != (season == "summer"):
		_free_folks()  # 街坊得换衣裳（_folk_look 里背心短裤只在夏天）
	season = p_season
	weather = p_weather
	today = p_today
	if not _borrowed.is_empty():
		_real.weather = p_weather
		_real.today = p_today
		weather = _borrowed.weather
		today = weather
	_redress()
	_apply_season()


## 天黑几成（0 白天，1 夜里）：拍照时能把钟拨到天亮以前，游戏里的一天从六点半才开始（print_light.gd）
static func night_at(m: float) -> float:
	return maxf(1.0 - smoothstep(300.0, 372.0, m), smoothstep(1090.0, 1200.0, m))


## 拍照时把钟点、天气借来用：只改画面，游戏里的钟照走。what = {minute, night, weather}；空的就是还回去
func borrow_air(what: Dictionary) -> void:
	if _borrowed.is_empty():
		if what.is_empty():
			return
		_real = {"minute": minute, "night": night, "weather": weather, "today": today}
	_borrowed = what
	var use := _real if what.is_empty() else what
	minute = float(use.minute)
	night = float(use.night)
	var was := weather
	weather = str(use.weather)
	today = str(use.get("today", weather))
	if weather != was:
		_apply_season()
	else:
		_apply_time()


## 该穿哪个季节的衣服：冬天进了屋脱掉大衣，穿春秋那身（楼里有暖气）。给了 role 就把 TA 的家境带在前头（rich_winter）
func clothes_season(role := "") -> String:
	if pool.suited(role):
		return "swim"
	var s := "autumn" if season == "winter" and scene_id in INDOOR_SETS else season
	var m := str(means.get(role, ""))
	return s if m == "" else m + "_" + s


## 两个人现在穿得起哪身（means3d.gd）：{ qing, mei }，"rich"、"poor" 或者 ""
func set_means(p_means: Dictionary) -> void:
	if means == p_means:
		return
	means = p_means
	_redress()


## 换了季、进出屋子：衣服不对的人拆掉，_sync_actors 照新的搭一个。换季、换图都在转场里头，看不见
func _redress() -> void:
	for r: String in figures.keys():
		var f: Node3D = figures[r]
		if f.wearing != Figure.outfit("%s_%s" % [r, f.stage], clothes_season(r)):
			f.queue_free()
			figures.erase(r)
	for n in folk_figs.keys():
		var f: Node3D = folk_figs[n]
		if f.wearing != Figure.outfit(f.wearing.trim_suffix("_" + f.wearing.get_slice("_", 2)), clothes_season()):
			f.queue_free()
			folk_figs.erase(n)


## 只换一个人的衣服（下水、上岸）：拆掉，_sync_actors 照 clothes_season 搭新的
func redress(r: String) -> void:
	var f: Node3D = figures.get(r)
	if f != null and f.wearing != Figure.outfit("%s_%s" % [r, f.stage], clothes_season(r)):
		f.queue_free()
		figures.erase(r)


## 刚到这张图：正做着的事接着做，不从头演
func fresh() -> bool:
	return _shown_for < 1.0


## 3D 小人眼下在离走路那条线 by 的地方，从那儿走回来
func come_back(r: String, by: Vector3) -> void:
	_off[r] = (_off.get(r, Vector3.ZERO) as Vector3) + by


## 积雪多厚（g_snow）：这张图上或外头今天下雪就积满，不下的冬天一层薄雪
func snow_cover() -> float:
	return 1.0 if "snow" in [weather, today] else (0.35 if season == "winter" else 0.0)


func _apply_season() -> void:
	Sky3D.place(sky, scene_id + season)
	RenderingServer.global_shader_parameter_set("g_wet", 1.0 if weather == "rain" else 0.0)
	RenderingServer.global_shader_parameter_set("g_snow", snow_cover())
	if set3d != null and set3d.has_method("set_season"):
		set3d.set_season(season)
	_apply_time()


## 时钟：太阳从左边（东）升起、右边落下；傍晚暖、夜里月光冷，路灯、亮窗、店里的灯一盏盏亮
func set_time(p_minute: float, p_night: float) -> void:
	if not _borrowed.is_empty():
		_real.minute = p_minute
		_real.night = p_night
		return
	minute = p_minute
	night = p_night
	if absf(minute - _lit.x) >= 0.2 or absf(night - _lit.y) >= 0.002:   # 钟每帧都在走，光差这么一点看不出来，不用每帧重算
		_apply_time()


## 一天的颜色（docs/ART_DIRECTION.md 第 5 节）：[几点, 主光, 影, 天顶, 半空, 天边, 云亮, 云影]，中间线性过渡。
## 主光 × 底色 = 亮面，影 × 底色 = 暗面，全是 sRGB 原值
const DAY := [
	[390.0, "#ffe3b8", "#5f6796", "#5a8fc0", "#a9cdd8", "#f6dfb8", "#f6f1e6", "#c9a9b0"],
	[540.0, "#fff0cc", "#5f689e", "#2f86c4", "#6fb9d8", "#d8ecea", "#f6f1e6", "#8fb2d6"],
	[720.0, "#fff6e0", "#5c659c", "#1f7cc0", "#58aed6", "#cfe8ea", "#fbf7ee", "#7fa8d4"],
	[900.0, "#ffe8b6", "#5c5690", "#2f79b4", "#7fb4c8", "#f2dfb4", "#f8efdc", "#9a94c0"],
	[1000.0, "#ffdb9a", "#5d4b88", "#5a4a8c", "#d9705a", "#f5b04a", "#ffd88a", "#8a4468"],
	[1080.0, "#ffc57a", "#574680", "#3a2c5c", "#b8405a", "#f5a13a", "#ffb860", "#5a2c5c"],
	[1150.0, "#e08a68", "#443a70", "#241c44", "#5c2c5e", "#c4506a", "#8a4468", "#2c2048"],
]
const NIGHT := ["#56649c", "#24203f", "#14122a", "#1f1d42", "#37366e", "#2f2e60", "#1a1836"]
const OVERCAST := ["#dcdedd", "#7c86ae", "#7583a4", "#97a6ba", "#c2ccd4", "#b4bfcc", "#8590aa"]
## 下雨、下雪各是各的天（docs/SCENE_CRAFT.md「第四轮」）。以前两样共用上面那套灰，看着只是把晴天调脏了。
## 雨：青绿的，叶子和砖淋湿了更浓，亮的只有天边一条；雪：天比地暗一档，雪才是画面里最亮的，影子蓝紫，天边透一点粉
const RAINY := ["#c4d8d2", "#46697a", "#3f6472", "#6f9698", "#c6d8c8", "#a3bcba", "#56757f"]
const SNOWY := ["#f8efec", "#7580c0", "#5468a2", "#7f95c4", "#e8cdd0", "#b4bcd6", "#6e7cb0"]


## 这会儿的七个颜色：主光、影、天顶、半空、天边、云亮、云影
static func palette_at(p_minute: float, p_night: float, overcast: float, falling := "") -> Array:
	var i := 0
	while i < DAY.size() - 2 and p_minute > float(DAY[i + 1][0]):
		i += 1
	var u := clampf((p_minute - float(DAY[i][0])) / (float(DAY[i + 1][0]) - float(DAY[i][0])), 0.0, 1.0)
	var out: Array = []
	for k in 7:
		var c := Color(str(DAY[i][k + 1])).lerp(Color(str(DAY[i + 1][k + 1])), u)
		# 阴天压灰，夜里压墨
		c = c.lerp(Color(str((RAINY if falling == "rain" else SNOWY if falling == "snow" else OVERCAST)[k])), overcast)
		out.append(c.lerp(Color(NIGHT[k]).lerp(Color(NIGHT[k]).lightened(0.05), overcast), p_night))
	return out


## 天亮着、灯也开着的那两阵：早上七点到七点五十陆续关，傍晚五点二十到六点二十陆续开
static func _early(m: float) -> float:
	return maxf(1.0 - smoothstep(420.0, 470.0, m), smoothstep(1040.0, 1100.0, m))


func _apply_time() -> void:
	if sun == null:
		return
	_lit = Vector2(minute, night)
	var t := clampf((minute - 330.0) / (1170.0 - 330.0), 0.0, 1.0)  # 5:30 日出 ~ 19:30 日落
	var elev := sin(t * PI)
	var rain := 1.0 if weather == "rain" else 0.0
	var snow := 1.0 if weather == "snow" else 0.0
	var overcast := maxf(rain * 0.9, maxf(snow * lerpf(0.72, 0.42, Look.dusk(minute)), 0.75 if weather == "cloudy" else 0.0))  # 光阴着不下，只有拍照时借得到
	var pal := Mood.tint(palette_at(minute, night, overcast, weather), _tone, Look.dusk(minute), night, overcast)
	pal[0] = moment.get("key", pal[0])
	var key: Color = pal[0]
	var shade: Color = pal[1]
	# 每张图一个主色：影子往它那边偏（夜里都是墨，偏得少）
	if SET_TINT.has(scene_id):
		var tint := Color(str(SET_TINT[scene_id]))
		var lum := shade.get_luminance() / maxf(tint.get_luminance(), 0.01)
		shade = shade.lerp(Color(minf(tint.r * lum, 1.0), minf(tint.g * lum, 1.0), minf(tint.b * lum, 1.0)), lerpf(0.36, 0.22, night))
	shade = Look.shade_for(scene_id, key, shade, minute, night, overcast, float(moment.get("ratio", 0.0)), _tone.ratio, 2.5 if scene_id in SLANT_SETS else (1.8 if snow < 0.5 else 3.6))
	var day_dir := Look.sun_dir(scene_id, minute, scene_id in SLANT_SETS, scene_id in CLASS_SETS)
	if set3d != null and "sun_to" in set3d and not set3d.sun_to.is_empty():
		var by_day: Vector3 = set3d.sun_to.get("day", day_dir)
		day_dir = by_day.normalized().slerp((set3d.sun_to.get("dusk", day_dir) as Vector3).normalized(), Look.dusk(minute))
	day_dir = moment.get("sun", day_dir)
	var moon_dir := Vector3(0.62, -0.80, -0.50).normalized()
	var dir := day_dir.slerp(moon_dir, night).normalized()
	sun.look_at_from_position(Vector3.ZERO, dir, Vector3.UP)
	# 太阳光 = 主光色 - 影色：叠上环境光正好是主光色（颜色是 sRGB 原值，GL Compatibility 直接相加）
	sun.light_color = Color(maxf(key.r - shade.r, 0.0), maxf(key.g - shade.g, 0.0), maxf(key.b - shade.b, 0.0))
	# 灯和太阳是加起来的：灯先亮的那一阵太阳收三成多，不然窗光照到的墙冲成柠檬黄
	var early := _early(minute) * (1.0 - night)
	sun.light_energy = 1.0 - (0.5 if minute < 720.0 else 0.22) * early  # 早上的主光更亮，多让一点
	if scene_id in SLANT_SETS:
		sun.light_energy *= 1.0 - 0.6 * night  # 屋里开着灯，地上的月光只留淡淡几道
	sun.shadow_opacity = 1.0 - (0.72 * rain + 0.40 * snow) * (1.0 - night)   # 下雨天的影子只剩脚底下一团，下雪天浅一档
	env.ambient_light_color = shade
	# 逆光的时候正脸朝着暗处，夜里站得离灯远也看不清脸：镜头这边补一点光，只照人（FIG_LAYER）。夜里脸得是画面里最亮的那一块，不能比身后的墙还暗
	var behind := clampf(dir.z * 1.4, 0.0, 1.0) * (1.0 - night)
	fill.visible = behind + night > 0.01
	fill.light_color = key.lerp(Color("#ffd9c4"), 0.5).lerp(Color(1.0, 0.86, 0.74), night)
	fill.light_energy = 0.42 * behind + 0.42 * night
	var duo: float = _tone.duo * (1.0 if scene_id == "arcade" else night)   # 旱冰场白天是敞亮的，等天黑
	var edge: Array = moment.get("rim", Look.rim(dir, key, minute, night, overcast, duo))
	rim.visible = true
	rim.look_at_from_position(Vector3.ZERO, edge[0], Vector3.UP)
	rim.light_color = (edge[1] as Color).lerp(Color("#a6e8c8"), 0.55 * rain * (1.0 - night))   # 雨天的边光是绿的：四下的湿叶子映过来的
	rim.light_energy = float(edge[2]) * (1.0 + 0.4 * _swell)
	var other: Array = Look.rim_b(edge[0], night, duo)
	rim_b.visible = not moment.has("rim") and float(other[2]) > 0.01
	if rim_b.visible:
		rim_b.look_at_from_position(Vector3.ZERO, other[0], Vector3.UP)
		rim_b.light_color = other[1]
		rim_b.light_energy = float(other[2]) * (1.0 + 0.4 * _swell)
	sky.set_shader_parameter("zenith", pal[2])
	sky.set_shader_parameter("mid", pal[3])
	sky.set_shader_parameter("horizon", pal[4])
	sky.set_shader_parameter("cloud_col", pal[5])
	sky.set_shader_parameter("cloud_shadow", pal[6])
	sky.set_shader_parameter("disc_col", Color("#f6f1e6").lerp(Color("#ffdf8c"), smoothstep(900.0, 1000.0, minute) * (1.0 - night)).lerp(pal[3], overcast))
	sky.set_shader_parameter("night_k", night * (1.0 - overcast))
	sky.set_shader_parameter("cloud_amt", lerpf(0.36, 0.28, night) + overcast * (0.4 if snow < 0.5 else 0.5))   # 夜里云少一点，天上留给星星和灯
	# 镜头朝 -Z，主灯从镜头后照人。天空把同一段日弧投在前方，水面也用这条弧线。
	var low := smoothstep(900.0, 1080.0, minute)
	var disc := Vector3(lerpf(-0.20, 0.17, t), lerpf(0.15, 0.055, low), -1.0)
	sky.set_shader_parameter("sun_dir", disc.lerp(Vector3(0.16, 0.13, -1.0), night).normalized())
	sky.set_shader_parameter("disc_r", lerpf(lerpf(0.022, 0.052, low), 0.034, night))
	sky.set_shader_parameter("sky_height", 0.22)
	sky.set_shader_parameter("town", 0.0 if scene_id in WILD else 1.0)
	sky.set_shader_parameter("galaxy", 1.0 if scene_id in DARK_SKY else 0.0)
	# 天没黑透，店里、家里的灯先亮，窗户也跟着亮几格
	early = _early(minute)
	RenderingServer.global_shader_parameter_set("g_night", clampf(maxf(night * 1.15 + maxf(overcast * 0.2, 0.36 * maxf(rain, snow)), early * 0.5), 0.0, 1.0))   # 下着雨雪的白天，窗户里也有几格亮着
	# 阴天、下雨下雪的白天：屋里早早开了灯，灯是暖的、窗外是冷的，不然一屋子一个灰
	_lamp_on = clampf(maxf((night - 0.15) / 0.45 + overcast * (0.75 if scene_id in SLANT_SETS else 0.4 + 0.35 * maxf(rain, snow)), early * 0.4), 0.0, 1.0)
	_lamp_on = float(moment.get("lamp", _lamp_on))
	_apply_lamps()
	if set3d != null and set3d.has_method("dim_bulbs"):
		set3d.dim_bulbs(float(moment.get("lamp", 1.0)))
	if set3d != null and "neon_lift" in set3d:
		set3d.neon_lift = 0.85 + 0.55 * _swell
	if set3d != null and set3d.has_method("set_mirror"):
		set3d.set_mirror(soft_vp.get_texture() if rain > 0.5 else null)
	if set3d != null and set3d.has_method("set_sky_tint"):
		set3d.set_sky_tint((pal[3] as Color).lerp(pal[2], 0.35))
		var clear := (1.0 - overcast) * (1.0 - night)
		set3d.set_beams(sun.light_color, clear * lerpf(1.0, 0.45, elev), clear * smoothstep(930.0, 1080.0, minute), _lamp_on)
	if set3d != null and set3d.has_method("air"):  # 自己有一套天光的图（山顶、河灯）：最后由它改
		set3d.air(self)
	_sun_skin = Look.sun_skin(sun.light_color, env.ambient_light_color, key, minute, night)
	for f in figures.values() + folk_figs.values():
		f.sunlit(_sun_skin)
	veil_col = (pal[0] as Color).lerp(pal[4], 0.45).lerp((pal[3] as Color).lerp(Color.WHITE, 0.45), night)
	veil_on = 0.12 if age == "childhood" else 0.27 + 0.13 * night   # 小孩的衣服亮，后头垫亮了反而糊在一起；夜里墙黑，大人的深色裤子要多垫一点
	if post != null:
		Look.dress(post, minute, night, overcast, scene_id in SLANT_SETS, _tone.vivid * (1.0 + 0.05 * _swell), [key, shade], 1.0 + 0.35 * _swell, snow)
		if set3d != null and set3d.has_method("develop"):   # 不管外头几点都一个样的屋子（水族馆）：调色也由它自己定
			set3d.develop(post)


func _process(delta: float) -> void:
	if world == null or set3d == null:
		return
	var now := Time.get_ticks_usec()
	_watch((now - _last_us) / 1000000.0 if _last_us > 0 else delta)
	_last_us = now
	look_wide = maxf(0.0, look_wide - delta)
	_feel_heat(delta)
	if lens != null:   # 凑近了拍，勾边的光得收着：平时那么亮是给小小的人看的，近了黑头发会照成白头发
		rim.light_energy = minf(rim.light_energy, 0.75)
		rim_b.light_energy = minf(rim_b.light_energy, 0.5)
	if set3d == null:  # 刚测出太卡、退回了 2D（fell_back 里已经把 3D 拆了）
		return
	var who = world.me() if world.has_method("me") else null
	if who != null:
		_walk_zone(who.position.x)
	if _tone_t < 1.0:
		_tone_t = minf(1.0, _tone_t + delta / _fade)
		_retone(false)
		_apply_time()
	if absf(swell - _swell) > 0.004:   # 副歌进来、出去的那一小节才重算
		_swell = move_toward(_swell, swell, delta * 1.6)
		_apply_time()
	cine.tick(delta, who.heading() if who != null else 0.0)
	_sync_camera()
	_shown_for += delta
	pool.watch(delta, str(world.my_role) if "my_role" in world else "")
	_sync_actors(delta)
	_sync_folks()
	if set3d.has_method("tick"):
		set3d.tick(delta, cam.global_position.x)
	_apply_lamps()


func _apply_lamps() -> void:
	# 夜里一个画面一盏主灯：人跟前那盏照旧，离得越远越让着它，黑的地方才有得看。
	# 屋里（pool 不到 1 的那几首歌）更狠：只留最近的一盏，走到两盏当中慢慢交接
	var single: bool = scene_id in SLANT_SETS and float(_tone.pool) < 1.0
	var near := INF
	if single and night > 0.0:
		for l in _lamps:
			if is_instance_valid(l[0]) and float(l[1]) > 0.0:
				near = minf(near, _off_centre(l[0]))
	for l in _lamps:
		if not is_instance_valid(l[0]):
			continue
		var light: Light3D = l[0]
		var on: float = _lamp_on * float(l[1]) * (set3d.lamp_share(light.position) if set3d != null and set3d.has_method("lamp_share") else 1.0)  # 白天不点：屋里靠窗光，灯一开就分不出亮暗
		if night > 0.0:
			var far := smoothstep(0.3, 1.8, _off_centre(light) - near) if single else smoothstep(3.0, 7.5, absf(light.position.x - cam.position.x))
			on *= lerpf(1.0, lerpf(1.0, float(_tone.lone), far), night)
		if light.has_meta("neon"):
			on *= 1.0 + 0.25 * _swell * float(_tone.neon)
		if light is OmniLight3D and scene_id in SLANT_SETS:  # 屋里的灯照得到多大一圈：中年的家、租的屋子只照亮跟前
			var full: float = light.get_meta("range", light.omni_range)
			light.set_meta("range", full)
			light.omni_range = full * lerpf(1.0, float(_tone.pool), night)
		light.visible = on > 0.02
		light.light_energy = on * float(light.get_meta("energy", 1.6))


## 平时那台镜头站在哪（eye）、画面正中是哪一点（at，Z = 0 的面上）。剧情镜头还镜头的时候也要问它。
## 推近是人往前走，不是拧变焦：取景框小几成，相机就近几成，张角不变。人大了，远处的楼和天在画面里还是原来那么大，只裁掉贴着人的那一圈
func usual_eye() -> Dictionary:
	var center: Vector2 = (world.camera as Camera2D).get_screen_center_position()
	var water := pool.reach()
	var at := to3d(center) + (water[0] as Vector3)
	var own: Dictionary = set3d.eye if set3d != null and "eye" in set3d else {}
	var off := Vector3(cine.side + float(own.get("side", 0.0)), LIFT + cine.lift + float(own.get("lift", 0.0)) + float(water[1]), DIST + cine.dist + float(own.get("dist", 0.0)) + float(water[2]))
	return {"at": at, "eye": at + off / closeness() + Vector3(0.0, BACK.y, BACK.x) * stand_back}


## 镜头比整幅近几倍（world_view 的 _push）
func closeness() -> float:
	return world.closeness() if world != null and world.has_method("closeness") else 1.0


## 一盏灯离画面当中多远（楼里上下两层都有灯，高低也算）
func _off_centre(light: Light3D) -> float:
	return Vector2(light.position.x - cam.position.x, light.position.y - cam.position.y).length()


## 2D 镜头看到的世界矩形 → 3D 相机（Z = 0 的面上逐像素重合）
func _sync_camera() -> void:
	if set3d != null and set3d.has_method("show_boughs"):
		set3d.show_boughs(lens == null)
	if lens != null:
		lens.aim(cam)
		vp.mesh_lod_threshold = lod_px()
		return
	# 手机上镜头推近了也还用整幅时的那一级：平常走路近一倍半，照像素算人和景一屏就多出五六万面，放大了比看不出差别；推拉的时候也不会一级一级地跳
	vp.mesh_lod_threshold = lod_px() * (closeness() if phone() else 1.0)
	if cam.projection != Camera3D.PROJECTION_FRUSTUM:  # 刚从别人手里接回来
		cam.projection = Camera3D.PROJECTION_FRUSTUM
		cam.near = NEAR
		cam.far = 260.0
	var c2: Camera2D = world.camera
	if c2 == null:
		return
	var center: Vector2 = c2.get_screen_center_position()
	var view: Vector2 = world.get_viewport_rect().size / c2.zoom
	var from := usual_eye()
	var off: Vector3 = from.eye - from.at
	cam.position = from.eye
	cam.rotation = Vector3.ZERO
	if set3d != null and set3d.has_method("ride_boughs"):
		set3d.ride_boughs(from.eye, Vector3(from.eye.x, WHOLE_MID + LIFT, DIST), closeness())
	cam.size = view.y / 100.0 * NEAR / off.z
	cam.frustum_offset = Vector2(-off.x, -off.y) * NEAR / off.z
	# 移轴对准自己站的那一层（楼里两层：在楼顶就对楼顶）
	var me = world.me() if world.has_method("me") else null
	var feet_y: float = me.position.y if me != null else ground_y
	if me != null and pool.swimming(world.my_role):
		feet_y += me.fig_dy + me._height() * FIG_SCALE * 0.4      # 人在水里，清楚的那条线跟过去
	post.set_shader_parameter("focus_y", focus_line(feet_y, center.y, view.y))
	post.set_shader_parameter("pool_x", clampf((_between() - center.x) / view.x + 0.5, 0.25, 0.75))


## 光往哪儿收：对门就在旁边（四米以内）取两个人当中，不然只跟着自己
func _between() -> float:
	var me = world.me() if world.has_method("me") else null
	if me == null:
		return world.camera.get_screen_center_position().x
	var x: float = me.position.x
	for a in world.actors.values():
		if a != me and a.visible and absf(a.position.y - me.position.y) < 60.0:
			x += (a.position.x - me.position.x) * 0.5 * (1.0 - smoothstep(240.0, 400.0, absf(a.position.x - me.position.x)))
	return x


## 移轴对准的那条线在屏幕上的高度（0 顶 1 底）：人身子的正中（地面往上半个大人），人比身后的墙清楚
static func focus_line(ground: float, center_y: float, view_y: float) -> float:
	var feet := (ground - center_y) / view_y + 0.5
	var body := 75.0 * FIG_SCALE / view_y
	return clampf(feet - body, 0.2, 0.9)


## 世界坐标（2D 像素）→ 3D
func to3d(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x / 100.0, (ground_y - p.y) / 100.0, z)


func _is_under_cover(pos: Vector3) -> bool:
	if scene_id in INDOOR_SETS:
		return true
	if set3d == null or not ("_dry_lo" in set3d) or not ("_dry_hi" in set3d):
		return false
	var los: PackedVector3Array = set3d._dry_lo
	var his: PackedVector3Array = set3d._dry_hi
	var n := mini(los.size(), his.size())
	# 敞口雨棚、教室沿用 2D 遮雨的投影。其余防雨盒只算人所在的 Z = 0，远处店铺不挡雨。
	for i in n:
		var lo: Vector3 = los[i]
		var hi: Vector3 = his[i]
		if i in set3d.open_dry or (lo.z <= 0.0 and hi.z >= 0.0):
			if pos.x >= lo.x and pos.x <= hi.x and pos.y + 0.25 >= lo.y and pos.y + 0.25 <= hi.y:
				return true
	return false


func _sync_actors(delta: float) -> void:
	for r in world.actors:
		var a = world.actors[r]
		var f: Node3D = figures.get(r)
		if f == null or f.stage != a.stage:
			if f != null:
				f.queue_free()
			f = Figure.new()
			root3d.add_child(f)
			f.scale = Vector3.ONE * FIG_SCALE
			f.build(r, a.stage, {"season": clothes_season(r)})
			figures[r] = f
			f.sunlit(_sun_skin)
		f.visible = a.visible and not riding.has(r)
		if (cast.get(r, {}) as Dictionary).has("walk"):
			f.position = f.follow(cast[r].at, delta, true)    # 戏里走过来的（director3d.gd 挪 at）：脚步照真走了多少迈
		else:
			_glide(r, a, f, delta)
		f.heading = INF
		f.face_to = 0 if a.face_to == 0 else (1 if a.face_to == 2 else -1)
		var lp: String = a._loop
		var em: String = a._emote
		var em_n: int = a.emote_n
		var posed: bool = not pose.is_empty() and not a.walking and not a.asleep
		if posed:
			lp = str(pose.get("loop", ""))
			em = str(pose.get("emote", ""))
			em_n = -1 - int(pose.get("n", 0))
			f.face_to = 0
		f.rotation.y = float((pose.get("turn", {}) as Dictionary).get(r, 0.0)) if posed and not pose.has("duet") and lp == "" else 0.0
		var part: Dictionary = cast.get(r, {})
		if not part.is_empty():
			lp = str(part.get("loop", ""))
			em = str(part.get("emote", ""))
			em_n = -100000 - int(part.get("n", 0))
			f.dir = int(part.get("dir", f.dir))
			f.face_to = 0
			f.rotation.y = float(part.get("turn", 0.0))
			f.visible = not part.get("gone", false)
			f.calm = part.get("calm", false)
			f.chat = move_toward(f.chat, 1.0 if part.get("chat", false) else 0.0, delta * 3.0)
		f.resting = _rests(r, a, f, delta, lp == "" and not posed and part.is_empty())
		if f.resting:
			lp = "gaze"
		if f.loop != lp:
			f.loop_t = 0.0
		f.loop = lp
		f.live = _live_of(r, str(a.doing)) if lp != "" and lp != "pass" else ""
		f.skill = _skill_of(r, str(a.doing))
		f.way = str(_hobby(r).get("way", ""))
		if not part.is_empty():
			f.posed = true
			f.live = lp if lp in Figure.Daily.ALL else ""
		if f.emote != em or f.emote_n != em_n:
			f.emote_t = 0.0
			f.restage()
		f.emote_n = em_n
		f.emote = em
		if posed and em != "":
			f.emote_t = minf(f.emote_t, float(pose.get("t", 1.0)))
		f.asleep = a.asleep and part.is_empty()
		f.air = {"season": season, "weather": weather, "night": night > 0.5, "inside": scene_id in INDOOR_SETS, "energy": a.needs.get("energy", 60.0), "hunger": a.needs.get("hunger", 60.0)}
		f.mood = a.heart()
		f.tired = clampf((32.0 - float(a.needs.get("energy", 60.0))) / 26.0, 0.0, 1.0)
		_take_seat(r, a, f, delta)
		_run_laps(r, a, f, delta, part.is_empty() and not posed)
		_face_off(r, a, f, delta, part.is_empty() and not posed)
		pool.tick(r, a, f, delta, part.is_empty() and not posed)
		if part.is_empty():
			var tag := pool.tag(r, a, f, a._height() * FIG_SCALE)       # 名字牌跟着坐到椅子上、跑远了、下了水的人
			a.fig_dx = tag[0]
			a.fig_dy = tag[1]
			a.fig_low = tag[2]
		if part.has("at"):
			if not part.has("walk"):
				f.walking = false
				f.position = part.at
			f.place = {}
			var mate: Dictionary = cast.get("mei" if r == "qing" else "qing", {})
			var two: bool = mate.has("at") and not mate.get("gone", false)
			var got := Contacts.at(scene_id, lp, f.position.x, float(mate.at.x) if two else INF, str(mate.get("loop", ""))) if lp != "" else {}
			if not got.is_empty():
				f.position = got.at
				f.place = got.place
		var look_p := 0.0
		if not f.walking and lp == "" and not a.asleep and a.visible:
			var other_r := "mei" if r == "qing" else "qing"
			if world.actors.has(other_r):
				var other = world.actors[other_r]
				if other.visible and absf(a.position.y - other.position.y) < 90.0:
					var dx: float = other.position.x - a.position.x
					if absf(dx) > 12.0 and absf(dx) < 280.0:
						look_p = clampf(dx / 90.0, -1.0, 1.0) * (1.0 - clampf((absf(dx) - 140.0) / 160.0, 0.0, 0.6))
		f.look_partner = look_p
		Note3D.sync(f, notes.get(r, []))
		if lp == "pass":
			f.pass_phase = a._pass_phase()
	var q: Node3D = figures.get("qing")
	var m: Node3D = figures.get("mei")
	if q != null and m != null:
		q.partner = m
		m.partner = q
		var near := q.visible and m.visible and q.position.distance_to(m.position) < (2.2 if pose.is_empty() else 5.0)
		q.mate = m.position if near else Vector3.INF
		m.mate = q.position if near else Vector3.INF
		var both: bool = near and q.loop != "" and m.loop != "" and not (q.walking or m.walking or q.asleep or m.asleep)
		q.duo_t = maxf(q.duo_t, 0.0) + delta if both else -1.0
		m.duo_t = q.duo_t
		# 牵着（duet/walk_ui.gd）：手牵手，老了是搀着；站着也不各演各的了
		var held: bool = near and bool(world.get("paired")) and q.loop == "" and m.loop == "" and not (q.asleep or m.asleep) and absf(q.position.y - m.position.y) < 0.1
		q.hand = ("arm" if q.stage == "old" else "pull" if q.stage == "childhood" else "hold") if held else ""
		m.hand = q.hand
		_duet(q, m, near and not held, delta)
		_abreast_now(q, m, near, delta)
		_faces.tick(delta, q, m, near, _duet_name != "" or not cast.is_empty())   # 演着戏，脸归戏管
	if _was_cast and cast.is_empty():      # 戏演完了，神气还回去
		for r: String in figures:
			figures[r].calm = false
			figures[r].posed = false
			figures[r].chat = 0.0
	_was_cast = not cast.is_empty()
	_sync_ball()
	_sync_umbrella(delta)
	_sync_veil()
	_sync_back(delta)


## 人身后虚一层（back_lens.gdshader，浅景深、明暗归拢）：后景糊成大块，人和脚底下的地不动。
## 镜头越近越虚，和真镜头一样；退到整幅（刚到一个地方那一眼、歇久了看风景）就全清楚。别人接管镜头（拍照、剧情）时歇着，他们有自己的虚实。
## 游戏得经得起逛风景截图：海边、河边和四处新风景（SCENIC）、走到取景点跟前（vistas.gd）、人站着看什么（gaze）的时候收掉，背景全清楚。
## 多读一次画面、多铺一屏，所以手机上少取几个点，画质降到最后两级就不要了。拍图、量画面要关掉它：命令行加 --no-back-lens
const BACK_LENS := preload("res://shaders/3d/back_lens.gdshader")
const TONE := preload("res://shaders/3d/figure_tone.gdshader")
const TONE_AT := [0.9, 0.6, 0.4]       ## 量人身上哪几处有多深：头、上身、大腿根（人高的几成）。再往下，走路时两腿分开，取到的是后头的墙
const BACK_AT := 0.6                   ## 立在人后头多远（米）
const BACK_PX := Vector2(3.6, 5.2)     ## 虚的圆半径（1080 高的像素）：镜头近到 BACK_RUN 倍、BACK_NEAR 倍的时候
const BACK_GATHER := 0.35
const BACK_APART := 0.35               ## 照衣服深浅，背后往反的方向让多少
const BACK_RUN := 1.3
const BACK_NEAR := 1.84                ## 小孩那么近
const BACK_FADE := 1.2                 ## 收掉、回来各走几秒
const SCENIC := ["seaside", "river", "greatwall", "lantern", "snowtown", "blossom", "campus", "steppe", "lijiang", "dunes", "beacon", "aquarium"]
static var back_lens := not "--no-back-lens" in OS.get_cmdline_user_args()
var _back: MeshInstance3D
var _tone_vp: SubViewport
var _tone_n := 0                       ## 量了几帧：头几帧当场换，后头慢慢跟
var _back_on := 0.0                    ## 这会儿真开着几成（没在画就是 0）
var _back_k := -1.0                    ## 这会儿开几成（-1 还没开过：头一帧不渐变）

func _sync_back(delta: float) -> void:
	var f: Node3D = figures.get(world.my_role)
	if _back == null:
		_back = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(400, 200)
		_back.mesh = quad
		_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = BACK_LENS
		m.render_priority = -7   # 紧跟在描边（-8）后头：身后的线盖掉，光柱、热气、玻璃、招牌字还在它上面
		m.set_shader_parameter("gather", BACK_GATHER)
		_tone_vp = SubViewport.new()
		_tone_vp.size = Vector2i(3, 2)
		_tone_vp.disable_3d = true
		_tone_vp.use_hdr_2d = true   # 每帧只盖上去一点点，八位的颜色存不下，会停在半路
		_tone_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		var dab := ColorRect.new()
		dab.size = Vector2(3, 2)
		var dm := ShaderMaterial.new()
		dm.shader = TONE
		dm.set_shader_parameter("soft", soft_vp.get_texture())
		dab.material = dm
		_tone_vp.add_child(dab)
		add_child(_tone_vp)
		m.set_shader_parameter("tones", _tone_vp.get_texture())
		m.set_shader_parameter("taps", 6 if phone() else 10)
		m.set_shader_parameter("soft", soft_vp.get_texture())
		_back.material_override = m
		root3d.add_child(_back)
	var me = world.me() if world.has_method("me") else null
	var want := 1.0 if me != null and back_soft(world.scene, me.position, me.loop_name()) and not pool.away() else 0.0
	_back_k = want if _back_k < 0.0 or Cine.steady else move_toward(_back_k, want, delta / BACK_FADE)
	var on := smoothstep(0.0, 1.0, _back_k) * back_open(closeness())
	_back.visible = back_lens and f != null and f.visible and lens == null and rung < 2 and on > 0.0
	_back_on = on if _back.visible else 0.0
	_tone_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _back.visible else SubViewport.UPDATE_DISABLED
	if not _back.visible:
		_tone_n = 0
		return
	_back.position = Vector3(_between() / 100.0, f.position.y, f.position.z - BACK_AT)
	var m := _back.material_override as ShaderMaterial
	m.set_shader_parameter("px", clampf(remap(closeness(), BACK_RUN, BACK_NEAR, BACK_PX.x, BACK_PX.y), BACK_PX.x, BACK_PX.y))
	m.set_shader_parameter("on", on)
	var who: Array[Vector4] = []
	var at := PackedVector2Array()
	var size := Vector2(vp.size)
	for r: String in ["qing", "mei"]:
		var g: Node3D = figures.get(r)
		var tall := (1.15 if age == "childhood" else 1.7) * FIG_SCALE
		var there := g != null and g.visible
		who.append(Vector4(g.position.x, g.position.y + tall * 0.6, g.position.z, tall * 0.6) if there else Vector4.ZERO)
		for y: float in TONE_AT:
			at.append(cam.unproject_position(g.position + Vector3(0.0, tall * y, 0.0)) / size if there else Vector2(0.5, 0.5))
	m.set_shader_parameter("who", who)
	m.set_shader_parameter("apart", BACK_APART)
	var tm := (_tone_vp.get_child(0) as ColorRect).material as ShaderMaterial
	tm.set_shader_parameter("at", at)
	tm.set_shader_parameter("keep", 1.0 if _tone_n < 4 else 1.0 - exp(-delta / 0.9))
	_tone_n += 1


## 照镜头远近开几成：退到 1.17 倍以内（world_view 的 PUSH_REST 是 1.15）全收掉，跑着的那么近就开足
static func back_open(near: float) -> float:
	return smoothstep(1.17, BACK_RUN, near)


## 身后该不该虚：看风景的地方、看风景的时候不虚
static func back_soft(sc: Dictionary, pos: Vector2, doing: String) -> bool:
	return not str(sc.id) in SCENIC and doing != "gaze" and Vistas.at(sc, pos).is_empty()


## 人背后垫一层薄气（veil.gdshader，空气透视）：人和背后的墙差不多深浅的时候，边认得出来。
## 一整片跟着两个人走，宽到看不出边；颜色是这会儿的天光，读起来是空气，不是打在身后的一盏灯
const VEIL := preload("res://shaders/3d/veil.gdshader")
const VEIL_BACK := 0.55                ## 立在人后头多远（米）
const VEIL_WITH_LENS := 0.35           ## 浅景深开着的时候只留这几成：那一层已经照衣服深浅让过了，两样叠着像蒙了雾
const VEIL_SIZE := Vector2(9.0, 2.6)   ## 宽几米，高是大人身高的几倍
var _veil: MeshInstance3D
var veil_col := Color.WHITE
var _sun_skin: Array = Look.FACE_NIGHT    ## 太阳那份光照在皮肤上收几成，亮面、暗面各一份（look3d.gd 的 sun_skin）
var veil_on := 0.0

func _sync_veil() -> void:
	var f: Node3D = figures.get(world.my_role)
	if _veil == null:
		_veil = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		_veil.mesh = quad
		_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = VEIL
		_veil.material_override = m
		root3d.add_child(_veil)
	_veil.visible = f != null and f.visible and lens == null and veil_on > 0.01 and not pool.away()   # 镜头绕到侧面去拍，板就露馅了
	if not _veil.visible:
		return
	var tall := 1.7 * FIG_SCALE
	_veil.position = Vector3(_between() / 100.0, f.position.y + tall * 0.62, f.position.z - VEIL_BACK)
	_veil.scale = Vector3(VEIL_SIZE.x, tall * VEIL_SIZE.y * 0.62, 1.0)
	var m := _veil.material_override as ShaderMaterial
	m.set_shader_parameter("col", veil_col)
	m.set_shader_parameter("on", veil_on * lerpf(1.0, VEIL_WITH_LENS, _back_on))


## 两个人朝一个方向挨着走：不排成一条线，横着隔开三四十厘米（放在景深上，侧面看才分得出两个人）；
## 步子一阵齐、一阵散，齐的时候挨着的那两条腿一起迈（两个人的步子差半步）。
## 街上量过的情侣就是这么走的：横着隔六十厘米、前后错三十，牵手时四成时间踩在一个点上（出处见 docs/MOTION.md「并肩」）
const ABREAST := 0.36
var _abreast := 0.0
var _step_t := 0.0

func _abreast_now(q: Node3D, m: Node3D, near: bool, delta: float) -> void:
	var both: bool = near and q.walking and m.walking and q.dir == m.dir and absf(q.position.y - m.position.y) < 0.1 or q.hand != ""
	_abreast = move_toward(_abreast, 1.0 if both else 0.0, delta * (1.6 if both else 0.9))
	if not both or not (q.walking and m.walking):
		_step_t = 0.0
		return
	_step_t += delta
	if (q.hand != "" or fmod(_step_t, 8.0) < 4.5) and absf(q.speed - m.speed) < 0.35:
		var gap := wrapf(m.phase + 0.5 - q.phase, -0.5, 0.5)
		q.phase = fposmod(q.phase + clampf(gap, -0.04 * delta, 0.04 * delta), 1.0)     # 一秒只挪百分之四步，脚看不出滑
		m.phase = fposmod(m.phase - clampf(gap, -0.04 * delta, 0.04 * delta), 1.0)


## 两个人站着没事、挨得近：等几秒，凑一块儿演一出（duo3d.gd），演完歇一阵再来。先走到合适的远近再开演；谁动一下就散。
## 只在自己这台上演着看，不走服务器
const Duo := preload("res://scripts/world3d/duo3d.gd")
const Regard := preload("res://scripts/world3d/regard3d.gd")
var _faces := Regard.new()      ## 两个人的脸怎么互相接
var _duet_name := ""
var _duet_t := 0.0
var _duet_wait := 3.5
var _duet_n := randi() % 97
var _duet_last := ""
var _ask := ""          ## 点了名要演的（拉钩）
var _ask_left := 0.0
var duet_hold := INF    ## 演到第几秒停住不往下走：镜头还对着呢，手先别松（director3d.gd）

func ask_duet(name: String, secs := 20.0) -> void:
	_ask = name
	_ask_left = secs


func _duet(q: Node3D, m: Node3D, near: bool, delta: float) -> void:
	_ask_left -= delta
	if not pose.is_empty():
		_hold_duet(q, m, near, delta)
		return
	var free := near and cast.is_empty() and absf(q.position.y - m.position.y) < 0.1     # 演着重场戏，两个人别自己闹起来
	for f: Node3D in [q, m]:
		free = free and f.visible and f.loop == "" and f.emote == "" and not f.asleep and not f.umbrella and f.umbrella_side == 0
	for r: String in ["qing", "mei"]:
		free = free and not world.actors[r].walking and world.actors[r].face_to == 0
	if not free:
		_duet_name = ""
		_duet_wait = maxf(_duet_wait, 3.0) if near else 3.5
	elif _duet_name == "" or _ask != "" and _ask_left > 0.0:    # 点了名的不等手上那出演完，当场换
		_duet_wait -= delta
		var asked := _ask != "" and _ask_left > 0.0
		if asked or _duet_wait <= 0.0:
			_duet_name = _ask if asked else (Duo.pick(q.stage, float(world.get("bond_close")) if "bond_close" in world else 0.0, _duet_last, randf()) if q.stage == m.stage else "")
			_ask = ""
			_duet_last = _duet_name
			_duet_t = 0.0
			_duet_n += 1
			_duet_wait = randf_range(6.0, 11.0)
	else:
		# 走到位了钟才走
		var gap: float = absf(q.position.x - m.position.x)
		if absf(gap - _duet_gap(q, m)) < 0.06:
			_duet_t = minf(_duet_t + delta, maxf(duet_hold, _duet_t))
		if _duet_t > float(Duo.SHOW[_duet_name].len):
			_duet_name = ""
	for f: Node3D in [q, m]:
		f.duet = _duet_name if _duet_t > 0.0 else ""
		f.duet_t = _duet_t
		f.tidy = false
		f.duet_n = _duet_n


## 拍照：点了哪一出就演哪一出，演到那一秒停住；没点的时候两个人都别自己演起来
func _hold_duet(q: Node3D, m: Node3D, near: bool, delta: float) -> void:
	var want := str(pose.get("duet", "")) if near and q.stage == m.stage else ""
	if want != _duet_name or int(pose.get("n", 0)) != _duet_n:
		_duet_t = 0.0
	_duet_name = want
	_duet_n = int(pose.get("n", 0))
	_duet_wait = 3.5
	if want != "" and absf(absf(q.position.x - m.position.x) - _duet_gap(q, m)) < 0.06:
		var stop := float(pose.get("t", 2.0))
		_duet_t = stop if _duet_t > stop else minf(_duet_t + delta, stop)
	for f: Node3D in [q, m]:
		f.duet = want if _duet_t > 0.0 else ""
		f.duet_t = _duet_t
		f.tidy = true
		f.duet_n = 0          # 谁先动手、猜拳谁赢定死：合影时两台机器洗出来才是同一张


## 这一出两个人站多远（米）
func duet_gap(name: String) -> float:
	return Duo.gap(name, figures.qing.stage) * (figures.qing.height + figures.mei.height) * 0.5 * FIG_SCALE


func _duet_gap(q: Node3D, m: Node3D) -> float:
	return Duo.gap(_duet_name, q.stage) * (q.height + m.height) * 0.5 * FIG_SCALE


## 3D 小人跟着 2D 的位置走（motion3d 的 follow）。落后的那一截告诉 2D，名字牌、气泡跟着人走
func _glide(r: String, a: Node2D, f: Node3D, delta: float) -> void:
	# 并排走：我往镜头这边让一步，TA 往里让一点（再往里就要踩着坐在铺子门口的街坊了）
	var apart := ABREAST * smoothstep(0.0, 1.0, _abreast)
	var at := to3d(a.position, 0.6 * apart if r == world.my_role else -0.08 - 0.4 * apart)
	f.dir = -1 if a._dir == 3 else 1
	f.position = f.follow(at, delta, a.walking, not a.visible or a.asleep)
	a.fig_dx = (f.position.x - at.x) * 100.0


## 做事时把人从走路那条线领到家具跟前（contacts3d 的表）：迈几步走过去，坐下；事做完了再走回来。
## 2D 那边的站位不动，只挪 3D 小人，所以联机、存档、名字牌都不受影响
## 歇脚：没事做、站了 REST_AFTER 秒，跟前有长椅、栏杆就自己过去坐下、倚着；一动、一招手、一开口就起来。只是看着的样子，不算在做事。
const REST_AFTER := 6.0
var _idle_for := {}      ## 谁站了多久
var _seat_of := {}       ## 谁歇在哪（Contacts.rest 给的），坐下就不换了，TA 走了我也接着坐
var _up := {}            ## 从长椅上站起来招手的：就站在椅子跟前，不必先走回路上
func _resting(r: String) -> bool:
	return _seat_of.has(r)


func _rests(r: String, a: Node2D, f: Node3D, delta: float, free: bool) -> bool:
	if a.walking or a._loop != "":
		_up.erase(r)
	free = free and a.visible and not a.walking and not a.asleep and a._emote == "" and a.face_to == 0 and not bool(world.get("paired"))
	free = free and (_ask == "" or _ask_left <= 0.0)      # 点了名要抱一下、敲三下：起来
	free = free and absf(f.position.y) < 0.2 and not f.umbrella and f.umbrella_side == 0 and (not weather in ["rain", "snow"] or scene_id in INDOOR_SETS)
	if not free:
		if _seat_of.erase(r) and a._emote != "":
			_up[r] = (_off.get(r, Vector3.ZERO) as Vector3) + Vector3(0.0, 0.0, 0.40)
		_idle_for[r] = -1.2 if r == "mei" else 0.0      # 两个人别一齐动身
		return false
	_idle_for[r] = float(_idle_for.get(r, 0.0)) + delta
	if _duet_name != "":      # 正演着对手戏，让它演完再过去坐
		return false
	if not _seat_of.has(r) and float(_idle_for[r]) > REST_AFTER:
		var to := "mei" if r == "qing" else "qing"
		var o: Node2D = world.actors.get(to)
		var by: float = o.position.x / 100.0 if o != null and o.visible and absf(o.position.x - a.position.x) < 260.0 else INF
		var got := Contacts.rest(scene_id, f.position.x, by, (_seat_of[to] as Dictionary).at if is_finite(by) and _seat_of.has(to) else Vector3.INF)
		if not got.is_empty():
			_seat_of[r] = got
			_up.erase(r)
	return _seat_of.has(r)


const SEAT_WALK := 1.9   ## 走去座位多快（米/秒）
var _off: Dictionary = {}   ## role -> 这会儿离走路那条线多远

func _take_seat(r: String, a: Node2D, f: Node3D, delta: float) -> void:
	var line := f.position
	var want := Vector3.ZERO
	var place := {}
	var ground := absf(line.y) < 0.2       # 座位、灶台都摆在平地上，楼上和台阶上没有
	var his := ""
	if a.visible and not f.walking and not a.asleep and f.loop != "" and f.loop != "pass" and (ground or _duet_name == "" and not _up.has(r)):
		var other_x := INF
		var o: Node2D = world.actors.get("mei" if r == "qing" else "qing")
		if o != null and o.visible and not o.walking and not o.asleep and absf(o.position.y - a.position.y) < 20.0 and absf(o.position.x - a.position.x) < 260.0:
			other_x = o.position.x / 100.0
			his = str(o._loop)
		var got: Dictionary = _seat_of[r] if ground and _resting(r) else Contacts.at(scene_id, f.loop, line.x, other_x, his) if ground and not _live_of(r, str(a.doing)) in UP else {}
		if not got.is_empty():
			want = (got.at as Vector3) - Vector3(line.x, 0.0, line.z)
			place = got.place
		elif is_finite(other_x) and _room_of(r, str(a.doing)) > 0.0 and _room_of(str(o.role), str(o.doing)) > 0.0 and (not ground or _live_of(str(o.role), str(o.doing)) in UP or Contacts.at(scene_id, his, other_x, line.x, f.loop).is_empty()):
			# 各人跟前各有一张台子、一个花架：往两边让，别叠在一块
			var right := line.x > other_x or line.x == other_x and r == "mei"
			want.x = maxf(maxf(_room_of(r, str(a.doing)), _room_of(str(o.role), str(o.doing))) - absf(line.x - other_x), 0.0) * (0.5 if right else -0.5)
	elif _up.has(r) and _duet_name == "" and a.visible and not a.asleep:
		want = _up[r]
	elif _duet_name != "" and figures.has("qing") and figures.has("mei"):
		# 演对手戏：两个人各让一半，凑到合适的远近
		var ox := to3d(world.actors["mei" if r == "qing" else "qing"].position).x
		want.x = (line.x + ox) * 0.5 + (1.0 if line.x > ox or line.x == ox and r == "mei" else -1.0) * _duet_gap(figures.qing, figures.mei) * 0.5 - line.x
	var off: Vector3 = _off.get(r, Vector3.ZERO)
	var gone := off.distance_to(want)
	if delta <= 0.0 or gone > 3.0:
		off = want
	elif gone > 0.001:
		var to := off.move_toward(want, delta * SEAT_WALK * (1.5 if a.walking else 1.0))
		if not a.walking and gone > 0.10:
			# 还没走到：迈步，脸朝着座位；到了再坐
			var d := want - off
			f.walking = true
			f.heading = atan2(d.x, d.z)
			f.speed = SEAT_WALK / FIG_SCALE
			f.push = 0.0
			f.phase = fmod(f.phase + (to - off).length() / (f._stride_len() * FIG_SCALE), 1.0)
		off = to
	_off[r] = off
	if place.has("board") and his == "chess" and f.loop == "chess":
		place = place.duplicate()
		place.mate = figures.get("mei" if r == "qing" else "qing")      # 对着下：两边走的是同一盘（leisure3d.gd）
	f.place = place
	# 自己带着台子、墙、花架的，占住跟前一块地：路过的人绕开走（_sync_folks）
	if a.visible and not f.walking and place.is_empty() and f.loop != "" and _room_of(r, str(a.doing)) > 0.0:
		_stands[r] = line.x + off.x
	else:
		_stands.erase(r)
	f.position = line + off


## 这会儿演哪一套长活儿（daily3d.gd、pursuit3d.gd）：停下来做爱好的照那种做法，平常的照行动
func _live_of(r: String, doing: String) -> String:
	var now := _hobby(r)
	var base := str(Figure.Daily.LIVE.get(doing, ""))
	return Figure.Daily.live_for(str(now.get("way", "")), str(now.get("id", "")), base)


## 这件事自己带着台子、墙的，两个人要隔开多远（米）；不带就是 0
func _room_of(r: String, doing: String) -> float:
	var live := _live_of(r, doing)
	return Chores.ROOM if live in Chores.ALL else Trades.ROOM if live in Trades.WIDE or live in Leisure.WIDE or live in Ink.WIDE + Figure.Daily.Pursuit.Pad.ALL else 0.0


## 手上熟不熟，0 生手到 1 老手：爱好看几级，上课看上到第几回，学会了的本事算熟，别的算一般
func _skill_of(r: String, doing: String) -> float:
	var now := _hobby(r)
	if not now.is_empty():
		var all: Variant = world.get("pursuit")
		var mine: Variant = all.get(r) if all is Dictionary else null
		var row: Variant = mine.get(now.id) if mine is Dictionary else null
		return clampf(float(row[0]) / 10.0, 0.0, 1.0) if row is Array and not row.is_empty() else 0.0
	var got: Variant = world.skills.get(r)
	var open: Variant = got.get("open") if got is Dictionary else null
	var step: Variant = open.get(doing) if open is Dictionary else null
	if step is Array and step.size() >= 2:
		return clampf(0.7 * float(step[0]) / maxf(float(step[1]), 1.0), 0.0, 0.7)
	return 0.5


## 爱好（WORLD.free，客户端存成 world_view 的 free_now，docs/PURSUITS.md）里这个人手上正做着的：{id, way, …}；没停下来、去吃饭了、睡了都是空的
func _hobby(r: String) -> Dictionary:
	var going: Variant = world.get("free_now")
	var who: Variant = going.get("who") if going is Dictionary else null
	var now: Variant = who.get(r) if who is Dictionary else null
	return now if now is Dictionary and str(now.get("st", "")) == "do" else {}


## 跑圈是真的在跑：绕着站的地方跑出去再跑回来（pursuit3d.gd 的 roam），2D 那边的站位不动。不跑了从跑到的地方走回来。
## 屋里、下雨打着伞、贴着地图边的时候原地颠着
var _far := {}      ## 谁这会儿跑出去多远（Vector3，米）
const TRACK_NEAR := 0.24     ## 跑道靠里那条直道离走路的线多远：TA 就站在线上，不能从身上穿过去

func _run_laps(r: String, a: Node2D, f: Node3D, delta: float, free: bool) -> void:
	var wide := float(world.scene.get("width", 0.0)) / 100.0
	var reach := minf(f.position.x, wide - f.position.x) - 0.6
	var on: bool = free and f.live == "laps" and a.visible and not a.walking and not a.asleep and f.place.is_empty() and not f.umbrella and f.umbrella_side == 0 \
		and absf(f.position.y) < 0.2 and reach > 1.0 and not scene_id in INDOOR_SETS and (f.walking == false or _far.has(r))
	f.jogging = on
	if not on:
		if _far.has(r):
			_off[r] = (_off.get(r, Vector3.ZERO) as Vector3) + (_far[r] as Vector3)     # 从这儿往回走
			f.position += _far[r]
			_far.erase(r)
			f._everyday().pursuit.rest()
		return
	var go: Dictionary = f._everyday().pursuit.roam(delta, f.dir, reach)
	var far: Vector3 = go.off
	far.z += TRACK_NEAR * float(go.out)
	_far[r] = far
	f.position += far
	var v := float(go.v) / FIG_SCALE
	f.walking = v > 0.12
	if f.walking:
		f.speed = v
		f.push = float(go.a) / FIG_SCALE
		f.heading = float(go.heading)
		f.winded = clampf(f.winded + delta, 0.0, 8.0)
		f.phase = fmod(f.phase + v * delta / f._stride_len(), 1.0)


## 两个人凑到一块儿做的：都在打乒乓球，各自往两头让开，隔着一张台子对打（pursuit3d.gd 的 _rally）；
## 都在写歌，凑过来肩挨着肩坐下，写一个本子上的事（music3d.gd 的 _score_two）。2D 那边的站位不动
var _aside := {}          ## 谁让开多远（米，左负右正）
var _rally_t := 0.0
const ACROSS := 1.30      ## 各离正当中多远

func _face_off(r: String, a: Node2D, f: Node3D, delta: float, free: bool) -> void:
	var o: Node3D = figures.get("mei" if r == "qing" else "qing")
	var b: Node2D = world.actors.get("mei" if r == "qing" else "qing")
	var wide := float(world.scene.get("width", 0.0)) / 100.0
	var on: bool = free and o != null and b != null and f.live in ["rally", "birdie", "score", "waltz", "sway", "show"] and o.live == f.live and a.visible and b.visible and not a.walking and not b.walking \
		and not a.asleep and not b.asleep and absf(a.position.x - b.position.x) < 320.0 and absf(a.position.y - b.position.y) < 20.0
	if on and f.live == "score":                  # 都有桌子椅子的各写各的；下着雨、站在台阶上的也不坐地下
		on = f.place.is_empty() and o.place.is_empty() and f.umbrella_side == 0 and not f.umbrella and not o.umbrella and absf(f.position.y) < 0.2
	var was: float = _aside.get(r, 0.0)
	var want := 0.0
	var side := 1.0
	if on:
		var gap := a.position.x - b.position.x
		side = signf(gap) if absf(gap) > 4.0 else (-1.0 if r == "qing" else 1.0)
		var half: float = _elbow(f, o) if f.live == "score" else Ballroom.near_of(f, o) * 0.25 * (f.height * f.scale.x + o.height * o.scale.x) if f.live in Ballroom.ALL else Curtain.NEAR * 0.25 * (f.height * f.scale.x + o.height * o.scale.x) if f.live in Curtain.ALL else (Figure.Daily.Pursuit.Birdie.FAR if f.live == "birdie" else ACROSS)
		var mid := clampf((a.position.x + b.position.x) / 200.0, half + 0.5, maxf(wide - half - 0.5, half + 0.5))
		want = mid + side * half - f.position.x
	var go := move_toward(was, want, delta * 1.3)
	if absf(go) < 0.001 and not on:
		if f.vs != null or _aside.has(r):
			f.vs = null
			_aside.erase(r)
		return
	_aside[r] = go
	f.position.x += go
	var step := absf(go - was) / maxf(delta, 0.001) / FIG_SCALE
	if step > 0.12:           # 迈两步走过去，不平着滑
		f.walking = true
		f.speed = step
		f.heading = signf(go - was) * PI * 0.5
		f.phase = fmod(f.phase + step * delta / f._stride_len(), 1.0)
	elif on:
		f.dir = -int(side)
	f.vs = o if on and absf(go - want) < 0.05 else null
	if r == "qing":
		_rally_t += delta
	f.vs_t = _rally_t


## 挨着坐，各离正当中多远：两个人的肩膀，再让出一只胳膊肘
static func _elbow(f: Node3D, o: Node3D) -> float:
	return 0.5 * f.scale.x * (float(f._spec.sh_half) + float(o._spec.sh_half) + 0.065 * (f.height + o.height))


func _stow_umbrella() -> void:
	for r in figures:
		if figures[r].umbrella:
			figures[r].umbrella = false
	_stow_shared()


func _stow_shared() -> void:
	if _umbrella == null or not _umbrella.visible:
		return
	_umbrella.hide()
	for f in figures.values():
		f.umbrella_side = 0
	if world != null and world.weather != null:
		world.weather.set_canopy(Vector4.ZERO)


func _sync_umbrella(delta: float) -> void:
	if weather != "rain" or set3d == null or pose.has("duet") or pose.has("emote") or pose.has("loop"):
		_stow_umbrella()
		return
	var q: Node3D = figures.get("qing")
	var m: Node3D = figures.get("mei")
	var wet_q: bool = q != null and q.visible and not q.asleep and not _is_under_cover(q.position)
	var wet_m: bool = m != null and m.visible and not m.asleep and not _is_under_cover(m.position)
	var who := Umbrella.holder(q, m) if wet_q and wet_m else null
	# 两把小伞与大伞互斥，换伞时同一帧就把原伞收走。
	if q != null:
		q.umbrella = wet_q and who == null
	if m != null:
		m.umbrella = wet_m and who == null
	if who == null:
		_stow_shared()
		return
	if _umbrella == null:
		_umbrella = Umbrella.new()
		root3d.add_child(_umbrella)
	var other := m if who == q else q
	other.umbrella_side = 0
	var canopy := _umbrella.share(who, other, ground_y, delta)
	if world != null and world.weather != null:
		world.weather.set_canopy(canopy)


## 两人对踢：球从出脚的人脚边滚到另一个人脚边（和 actor._draw_pass 一个算法）
func _sync_ball() -> void:
	var lead = null
	for a in world.actors.values():
		if a.pass_lead and a._loop == "pass" and a.pass_with != null and a.visible:
			lead = a
	_ball.visible = lead != null
	if lead == null:
		return
	var other = lead.pass_with
	var u := fmod(lead.pass_clock / lead.PASS_PERIOD, 1.0)
	var f := fmod(u * 2.0, 1.0)
	var mine := u < 0.5
	var h: float = lead._height() / 100.0
	var reach := h * 0.2
	var s := signf(other.position.x - lead.position.x)
	var a3 := to3d(lead.position) + Vector3(s * reach, 0, 0.12)
	var b3 := to3d(other.position) + Vector3(-s * reach, 0, 0.12)
	var from := a3 if mine else b3
	var to := b3 if mine else a3
	var e := 1.0 - pow(1.0 - f, 1.7)
	var p := from.lerp(to, e)
	var r := 0.085 * h / 1.7 + 0.015
	p.y += r + absf(sin(f * PI * 2.0)) * (1.0 - f) * h * 0.09
	_ball.position = p
	_ball.scale = Vector3.ONE * (r / 0.1)
	_ball.rotation.z = -(p.x - from.x) / r


## 街坊的模型放到后台读、一帧最多搭一个（手机上）。电脑上一口气搭好，截图、单测头一帧就要看见人
var ease_in := phone()
const KEEP_FOLK := 9     ## 手机上最多留几个人的模型（两位主角加眼前这张图和上一张图的街坊）


## 快要去那张图了：那边的街坊先读着（world_view 的 _prewarm，走到出口跟前就叫）
func warm_folks(list: Array) -> void:
	if ease_in:
		Figure.drop_line()
		for n: Dictionary in list:
			var lk := _folk_look(n)
			Figure.warm(str(lk.model), str(lk.get("season", "")))


func _exit_tree() -> void:
	Figure.settle()


var _stands := {}         ## 谁带着台子干活：站在哪（世界 x，米）

## 街坊、路人：2D 那边照旧管谁在、干活还是歇着、往哪边让；这里只换成 3D 小人
func _sync_folks() -> void:
	var street = world.street
	if street == null:
		return
	var shadow := _shadow_dir()
	var live := {}
	var nodes: Array = []
	nodes.append_array(street._people)
	nodes.append_array(street._walkers)
	var built := false
	for n in nodes:
		if not is_instance_valid(n):
			continue
		live[n] = true
		var f: Node3D = folk_figs.get(n)
		if f == null:
			var kind := ""
			if "speed" in n:
				var kinds: Array = street._index.get("walkers", [])
				kind = str(kinds[n._row]) if n._row < kinds.size() else ""
			var lk := _folk_look(n, kind)
			if ease_in and (built or not Figure.warm(str(lk.model), str(lk.get("season", "")))):
				continue  # 模型还在后台读，或者这一帧已经搭过一个了：晚几帧露面，别让整个画面顿一下
			built = true
			f = Figure.new()
			root3d.add_child(f)
			f.scale = Vector3.ONE * FIG_SCALE
			var st := str(lk.stage)
			lk.thrift = phone()
			f.build("folk", st, lk)
			var kin: Dictionary = n.look if "look" in n else {}  # 家里人：手上做什么跟着时辰走（kin.gd）
			f.set_meta("work", str(kin.work) if kin.has("work") else str(FOLK_WORK.get(str(n.get("id")) if "id" in n else "", "gaze")))
			folk_figs[n] = f
			f.sunlit(_sun_skin)
		var x: float = n.position.x
		var walker: bool = "speed" in n
		var walking := false
		var dir := 1
		var z := -0.4
		if "_sprite" in n and n._sprite != null and not walker:
			x += n._sprite.position.x
		if walker:
			walking = float(n._pause) <= 0.0
			dir = 1 if float(n.speed) > 0.0 else -1
			f.phase = fmod(float(n._phase) / 8.0, 1.0)
			# 后道、前道都走在人跟前那一溜空地上（z 0.4~1.1）：人身后 -1.15~-0.23 摆满了摊子、桌凳、冰柜、
			# 邮筒、树，原来后道放在 -0.75 正好从这些东西里头穿过去；再往前是路灯杆（1.14 起）
			# 镜头走近了，前头这两道也往里收，不然路过的人比主角大出一圈
			z = (0.6 if n.position.y < ground_y else 0.92) / closeness()
			var here := to3d(Vector2(x, ground_y)).x
			for r: String in _stands:
				z = lerpf(z, maxf(z, 1.02 if n.position.y < ground_y else 1.14), 1.0 - smoothstep(0.75, 1.70, absf(here - float(_stands[r]))))
			# 两道只隔三十来厘米：后道的人偶小一号（和 2D 里一样），迎面对穿时肩膀不打架，也读得出前后
			f.scale = Vector3.ONE * FIG_SCALE * (0.9 if n.position.y < ground_y else 1.0)
		elif "_flip" in n:
			dir = -1 if n._flip else 1
		f.position = to3d(Vector2(x, ground_y), z)
		f.walking = walking
		f.dir = dir
		var working: bool = bool(n.get("_working")) if "_working" in n else false
		var want := str(f.get_meta("work", "busy")) if working else ""
		if f.loop != want:
			f.loop_t = 0.0
		f.loop = want
		if "seated" in n:
			n.seated = f.props.has("own_stool") and (f.props.own_stool as Node3D).visible
		_folk_cull(f, n.visible and not hush, shadow)
	for n in folk_figs.keys():
		if not live.has(n):
			folk_figs[n].queue_free()
			folk_figs.erase(n)


## 街坊、路人出了镜头、影子也落不进来：整个藏起来，不进阴影图、不摆姿势。
## 远近的面数不用管：一个人只有三四张网格，导入时自带低模，引擎按屏幕大小自己换。
## folk_lod 关掉就谁都不藏（性能探针对比用）。
var folk_lod := true
const CULL_PAD := 0.9   ## 镜头框外再留这么宽（米）才算出了镜头：半个身子、伸出去的胳膊还在框里


func _folk_cull(f: Node3D, shown: bool, shadow: Vector2) -> void:
	if folk_lod and shown:
		var x := f.position.x
		var fr := _frame_x(f.position.z)
		var reach := x > fr.x - CULL_PAD and x < fr.y + CULL_PAD
		if not reach and shadow != Vector2.ZERO:
			# 影子从脚底拖到影子尖：这一截落没落进镜头（影子往后墙那边去，那儿镜头框更宽，按影子尖的深度量）
			var h: float = f.height * f.scale.y + 0.15
			var tip := x + shadow.x * h
			var fb := _frame_x(f.position.z + shadow.y * h)
			reach = maxf(x, tip) > fb.x - CULL_PAD and minf(x, tip) < fb.y + CULL_PAD
		shown = reach
	f.visible = shown
	f.set_process(shown or not folk_lod)  # 藏着的不摆姿势；再露面前姿势还是走之前的，几帧就追上（那时还在框外）


## 镜头框在 Z = z 那个面上的左右边（世界 x，米）
func _frame_x(z: float) -> Vector2:
	if lens != null:
		return Vector2(-INF, INF)
	var aspect := float(vp.size.x) / maxf(1.0, float(vp.size.y))
	var half := cam.size * 0.5 * aspect * maxf(cam.position.z - z, NEAR) / NEAR
	return Vector2(cam.position.x - half, cam.position.x + half)


## 太阳（夜里是月光）的影子往哪拖：人每高 1 米，影子尖在地上挪 (x, z) 米；太阳贴着地平线时按 6 倍封顶
func _shadow_dir() -> Vector2:
	if sun == null or not sun.shadow_enabled or not sun.visible:
		return Vector2.ZERO
	var d := -(sun.global_transform if sun.is_inside_tree() else sun.transform).basis.z
	if d.y > -0.02:
		return Vector2.ZERO
	var v := Vector2(d.x, d.z) / -d.y
	return v.limit_length(6.0)


## 街坊的身段：哪位穿什么。没写到的（和路人）按 id 随便挑一套
const FOLK_KIND := {
	"piano_teacher": "woman", "bath_uncle": "uncle", "site_worker": "worker", "greeter": "woman", "clerk": "woman", "guard_office": "worker",
	"dorm_ayi": "aunt", "stall_owner": "aunt", "coworker": "man", "postal": "worker", "er_nainai": "granny", "coal": "worker", "junk": "worker", "silou": "grandpa",
	"nurse": "woman", "porter": "worker", "queue_old": "granny", "soy_seller": "aunt", "veg_seller": "aunt", "wholesale_boss": "man", "scrap_buyer": "worker",
	"shed_ayi": "aunt", "stationery": "aunt", "dean": "man", "property": "man", "next_door": "woman", "dog_walker": "uncle", "conductor": "grandpa", "writer": "grandpa",
	"stroller": "granny", "kite_old": "grandpa", "guard": "worker", "teacher": "woman", "grandparents": "grandpa", "landlord": "aunt", "neighbor_rent": "man",
	"yam": "aunt", "photog": "man", "runner": "man", "shell_seller": "aunt", "lifeguard": "uncle", "angler": "grandpa", "inn_clerk": "woman",
	"shop_ayi": "aunt", "shop_clerk": "woman", "grinder": "worker", "barber": "man", "grandma_v": "granny", "gate_old": "grandpa", "cousin": "man",
	"cinema_usher": "woman", "rink_boss": "man", "compound_guard": "grandpa", "compound_coach": "man", "fair_sugar_man": "uncle", "fair_ring_man": "man",
	"fair_drum": "grandpa", "funfair_ticket": "woman", "funfair_operator": "worker", "lib_keeper": "woman", "lib_oldman": "grandpa", "station_boiler": "worker",
	"station_guard": "worker", "tongzi_ayi": "aunt", "tongzi_uncle": "worker", "villa_gardener": "uncle", "villa_driver": "man", "yard_dama": "aunt", "nook_landlord": "granny",
	"yard_laotou": "grandpa", "zoo_carrot": "aunt", "zoo_keeper": "worker", "store_toy_clerk": "woman", "store_ice_clerk": "aunt",
	"aq_ticket": "woman", "aq_diver": "man", "be_keeper": "grandpa", "be_boatman": "uncle", "own_landlord": "grandpa", "du_seller": "aunt", "du_driver": "uncle", "li_boatman": "grandpa", "li_noodle": "aunt", "step_host": "aunt", "step_herder": "uncle", "cam_teacher": "grandpa", "cam_bikes": "uncle", "lane_photo_man": "grandpa", "lane_barber_man": "man", "lane_bath_man": "grandpa", "hotel_doorman": "man", "hotel_waiter": "woman", "hotel_chef": "worker", "bus_conductor": "woman", "bus_granny": "granny", "arcade_boss": "uncle", "arcade_kid": "boy", "wall_badge": "aunt", "wall_photo": "man", "bloom_florist": "granny", "bloom_painter": "man", "snow_pear_seller": "granny", "snow_sledder": "grandpa", "bay_lamp_seller": "granny", "bay_boatman": "grandpa",
}
## 街坊干活时演哪套动作（motion3d 的 _pose_loop）：和 2D 小人（tools/art/folks.py）的营生对得上。没写到的就站着看街
const FOLK_WORK := {
	"piano_teacher": "talk", "bath_uncle": "carry", "site_worker": "carry", "greeter": "flyer", "clerk": "read", "guard_office": "gaze",
	"dorm_ayi": "knit", "stall_owner": "cook", "coworker": "type", "postal": "write", "er_nainai": "fan", "coal": "carry", "junk": "call", "silou": "read",
	"nurse": "write", "porter": "carry", "queue_old": "gaze", "soy_seller": "cook", "veg_seller": "call", "wholesale_boss": "talk", "scrap_buyer": "carry",
	"shed_ayi": "knit", "stationery": "read", "dean": "gaze", "property": "sweep", "next_door": "talk", "dog_walker": "gaze", "conductor": "conduct", "writer": "brush",
	"stroller": "gaze", "kite_old": "kite", "guard": "read", "teacher": "chalk", "grandparents": "gaze", "landlord": "fan", "neighbor_rent": "eat",
	"yam": "call", "photog": "camera", "runner": "exercise", "shell_seller": "call", "lifeguard": "gaze", "angler": "fish", "inn_clerk": "sweep",
	"shop_ayi": "knit", "shop_clerk": "talk", "grinder": "call", "barber": "sweep", "grandma_v": "fan", "gate_old": "fan", "cousin": "talk",
	"cinema_usher": "read", "rink_boss": "call", "compound_guard": "read", "compound_coach": "exercise", "fair_sugar_man": "cook", "fair_ring_man": "call",
	"fair_drum": "call", "funfair_ticket": "call", "funfair_operator": "gaze", "lib_keeper": "write", "lib_oldman": "read", "station_boiler": "sweep",
	"station_guard": "gaze", "tongzi_ayi": "cook", "tongzi_uncle": "carry", "villa_gardener": "sweep", "villa_driver": "read", "yard_dama": "carry", "nook_landlord": "sweep",
	"yard_laotou": "knit", "zoo_carrot": "call", "zoo_keeper": "sweep", "store_toy_clerk": "talk", "store_ice_clerk": "talk",
	"aq_ticket": "talk", "aq_diver": "gaze", "be_keeper": "gaze", "be_boatman": "carry", "own_landlord": "talk", "du_seller": "call", "du_driver": "gaze", "li_boatman": "gaze", "li_noodle": "cook", "step_host": "talk", "step_herder": "gaze", "cam_teacher": "talk", "cam_bikes": "gaze", "lane_photo_man": "camera", "lane_barber_man": "talk", "lane_bath_man": "fan", "hotel_doorman": "gaze", "hotel_waiter": "talk", "hotel_chef": "cook", "bus_conductor": "call", "bus_granny": "gaze", "arcade_boss": "talk", "arcade_kid": "gaze", "wall_badge": "call", "wall_photo": "camera", "bloom_florist": "knit", "bloom_painter": "write", "snow_pear_seller": "call", "snow_sledder": "gaze", "bay_lamp_seller": "knit", "bay_boatman": "gaze",
}
## 每种身段：岁数、身高（米）、上衣几种颜色、下装几种颜色。青和梅只留给两位主角，街坊一律收着
const FOLK_LOOK := {
	"man": ["middle", 1.70, ["#52688A", "#7C604B", "#4C6A58", "#8E7850", "#5A4A76"], ["#56504E", "#4A4440", "#34405A"]],
	"worker": ["middle", 1.70, ["#587A9E", "#56704A", "#6A6E7C"], ["#3A4A66", "#3D4A38", "#3B3C46"]],
	"uncle": ["old", 1.66, ["#7E8468", "#6A7C92", "#93785A"], ["#5C7452", "#4A5C86", "#86603E"]],
	"woman": ["young", 1.60, ["#E2C480", "#8CA8C8", "#E0B0A0", "#A89A58", "#9A86B8"], ["#4C4A74", "#3B3C46", "#6A4A40"]],
	"aunt": ["middle", 1.58, ["#9371A0", "#6B8AA8", "#B07C5C", "#74905A"], ["#3E3B48", "#3A3A3E"]],
	"granny": ["old", 1.50, ["#6F4F70", "#6E6438", "#44587A"], ["#34323C", "#3A3630"]],
	"grandpa": ["old", 1.60, ["#A98255", "#5E7488", "#786252"], ["#494A5A", "#43403C"]],
	"boy": ["childhood", 1.15, ["#EDBB67", "#74A0C4", "#C07A4A"], ["#4C6A92", "#6A5A48"]],
	"girl": ["childhood", 1.12, ["#F3E9D2", "#D8B0C4", "#EDBB67"], ["#6E91B8", "#8A6A5A"]],
}
## 屋里热，一年到头穿背心短裤的
const VEST_ALL_YEAR := ["bath_uncle"]


## 街坊长什么样：按 id 挑身段和一套颜色；同一个人每回来都一样
func _folk_look(n: Variant, walker := "") -> Dictionary:
	var id := str(n.get("id")) if "id" in n else str(n.get_instance_id())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var kind := str(FOLK_KIND.get(id, ""))
	if walker == "kid":
		kind = ["boy", "girl"][rng.randi() % 2]
	elif walker.contains("old"):
		kind = ["granny", "grandpa"][rng.randi() % 2]
	elif kind == "":
		kind = ["man", "woman", "man", "aunt", "worker", "woman", "uncle", "granny", "grandpa"][rng.randi() % 9]
	var kin: Dictionary = n.look if "look" in n else {}
	if not kin.is_empty():
		kind = str(kin.kind)
	var row: Array = FOLK_LOOK[kind]
	var top := Color(str(row[2][rng.randi() % row[2].size()]))
	if str(kin.get("top", "")) != "":
		top = Color(str(kin.top))  # 有名有姓的街坊：一辈子爱穿那个颜色（content/folk.yaml）
	var wear := "autumn" if season == "winter" and not kin.is_empty() and str(kin.get("top", "")) == "" else clothes_season()  # 家里人在自己家，不穿大衣
	if id in VEST_ALL_YEAR:
		wear = "summer"
	var thin := wear == "summer" and Figure.outfit("folk_" + kind, wear) != "folk_" + kind
	if thin:
		top = top.lerp(Color("#F4EEE1"), 0.62)  # 夏天的薄衣裳洗得发白，还认得出是谁爱穿的那个颜色
	var pal := {"top": "#" + top.to_html(false), "trim": "#" + top.darkened(0.08 if thin else 0.26).to_html(false), "bottom": row[3][rng.randi() % row[3].size()]}
	if kind == "granny":
		pal.erase("trim")  # 斜襟的滚边一直是深的
	elif kind == "woman" and wear != "winter":
		pal.inner = pal.top  # 平常那身是格子衫配裙子，衫子的颜色在 inner 那一格
	elif kind == "girl" and wear != "winter":
		pal.top = pal.bottom  # 背带裙上下是一块布
	return {
		"model": str(kin.face) if str(kin.get("face", "")) != "" else "folk_" + kind, "season": wear, "stage": row[0], "girl": kind in ["woman", "aunt", "granny", "girl"], "old": row[0] == "old",
		"height": float(kin.height) if float(kin.get("height", 0.0)) > 0.0 else float(row[1]) * rng.randf_range(0.965, 1.035),
		"pal": pal,
		"stance": {"man": "pockets", "grandpa": "behind", "granny": "clasp", "aunt": "", "woman": ["clasp", ""][rng.randi() % 2], "uncle": ["behind", "arms"][rng.randi() % 2]}.get(kind, ""),
	}


## 站在 x（米）那儿候着的司机：黑制服，两手背着（ui/lift_ui.gd）
func attendant(x: float) -> Node3D:
	var lk := _folk_look({"id": "villa_driver"})
	lk.pal = {"top": "#23222b", "trim": "#c9a45c", "bottom": "#23222b"}
	lk.stance = "behind"
	lk.thrift = phone()
	var f := Figure.new()
	root3d.add_child(f)
	f.scale = Vector3.ONE * FIG_SCALE
	f.build("folk", str(lk.stage), lk)
	f.position = Vector3(x, 0.0, -0.5)
	return f


## 截图、对比用：画面里有没有 3D
func active() -> bool:
	return visible and set3d != null
