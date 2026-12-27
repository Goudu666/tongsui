extends Node2D
## 河畔里的一个孩子（会长大）。本地玩家沿寻路的路径走；对方按服务器广播插值。
## 外观是微缩模型小人的侧视精灵表 res://art/actors/{role}_{stage}.png（tools/art/diorama：three.js 离线渲染，
## 姿势借 tools/art/actors.py 的骨架）：
##   8 列 × 5 行，每格 200×220 世界像素（贴图 2 倍，渲染图平滑、带 mipmap 缩下来），脚底在格子里的 (100, 206)，人朝右（朝左翻转）
##   行 0：走一整步 8 帧
##   行 1：0~3 站着喘气（3 眨眼），4~7 在忙
##   行 2：0~1 坐着，2~3 睡觉，4~7 挥手
##   行 3：0~3 高兴（蹦一下），4~7 泄气；行 4：0~3 击掌，4~7 不好意思（挠头）
## 每个行动还有一张专属动作表 {role}_{stage}_act.png（同一套渲染，动作借 tools/art/actor_acts.py，1.5 倍）：
##   11 行 × 两套 4 帧循环，顺序见 ACT_LOOP；行动 id 怎么对到哪一套见 ACTION_LOOP / DUTY_LOOP
##   两个人一起踢球时不颠球、换成 pass：面对面对着踢一个球（球由 pass_lead 那个人画，钟是 pass_clock）
## 头顶的情绪气泡（bubble.gd）：做事时按这套动作冒（FAMILY_BUBBLES），做完一回按 did 的需求变化反应（react），
## 闲着按精力和心情冒（needs）；碰面招手、搭伴击掌由 world_view 叫
## 精灵按世界像素原大画：不管 world_view 把这个节点放大多少，人还是那么高（名字牌跟着节点放大）。
## 没有贴图时退回 M0 的墨线简笔。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Bubble := preload("res://scripts/ui/bubble.gd")
const Overlay := preload("res://scripts/ui/overlay.gd")
const WALK_SPEED := 330.0  ## 略低于服务器限速
## 三挡：平常走、小跑、跑起来（像素每秒，130 像素 = 人自己的一米）。跟前几步走着去，远了才跑，孩子没走几步就跑。
## far：这一趟超过多远就小跑、超过多远就跑（像素）。走着的数是照真人的舒服步速定的（world3d/walks3d.gd 的 v）
const PACE := {
	"childhood": {"walk": 150.0, "jog": 265.0, "run": WALK_SPEED, "far": [200.0, 420.0]},
	"teen": {"walk": 165.0, "jog": 275.0, "run": WALK_SPEED, "far": [360.0, 760.0]},
	"young": {"walk": 165.0, "jog": 280.0, "run": WALK_SPEED, "far": [420.0, 860.0]},
	"middle": {"walk": 158.0, "jog": 275.0, "run": WALK_SPEED, "far": [460.0, 960.0]},
	"old": {"walk": 122.0, "jog": 190.0, "run": 270.0, "far": [380.0, 900.0]},
}
const HURRY_TAP := 0.6     ## 走着的时候这么快又点了一下：催他跑起来
const SLOW_DOWN := 90.0    ## 跑到离终点这么近就收步，走着到
const BESIDE := 150.0      ## 那位离我这么近、同一个方向走着：我照他的步子走，不抢到前头
var walk_k := 1.0          ## 走路快几成：「腿脚快」这个习惯（ui/habit_ui.gd 给，1.4 封顶，在服务器的限速以内）
const RESUME_MAX := 3      ## 站住以后被服务器往回截，最多重新朝终点走几回
const CELL := Vector2(200, 220)
const FOOT := Vector2(100, 206)
const COLS := 8
const ROWS := 5
const ACT_ROWS := 11
const ACT_ART_SCALE := 1.5
## 每个年纪的身高（世界像素，梅比青矮 6）、走一整步前进多远
const HEIGHT := {"childhood": 112.0, "teen": 152.0, "young": 172.0, "middle": 170.0, "old": 160.0}
const STRIDE := {"childhood": 74.0, "teen": 104.0, "young": 120.0, "middle": 112.0, "old": 78.0}
const ART_SCALE := 2.0
const BODY_3D_K := 1.3  ## 3D 人偶的个子 ÷ 2D 精灵的个子（= stage3d.FIG_SCALE）
const STAGES := ["childhood", "teen", "young", "middle", "old"]
const STAGE_FILE := {"childhood": "child", "teen": "teen", "young": "young", "middle": "middle", "old": "old"}
## 专属动作表里的顺序（和 tools/art/actor_acts.py 的 ACTS 一致：第 i 套在第 i/2 行、第 (i%2)×4 列起）
const ACT_LOOP := ["write", "read", "eat", "type", "kick", "hop", "fix", "carry", "cook", "fish",
	"chess", "talk", "sing", "piano", "kite", "gaze", "wash", "exercise", "chalk", "brush", "pass"]
## 两个人一起踢球：面对面对着踢一个球（world_view._pair_faces 配对）。一来一回 PASS_PERIOD 秒，两人按同一个钟走
const PASS_PERIOD := 1.9
## 行动 id（content/map.yaml）→ 哪一套动作。没写的：SIT_ACTIONS 坐着，WAVE_ACTIONS 招手，其余是通用的"在忙"
## 爱好里有几种做法，借来那件行动的动作对不上手上的事：按做法 id 另挑一套（声音还照那件行动）。没写的照行动
const WAY_LOOP := {
	"ph_snap": "camera", "ph_light": "camera", "ph_place": "camera", "ph_ta": "camera", "ph_street": "camera", "ph_series": "camera", "ph_teach": "camera",
	"ph_dark": "wash", "ck_noodle": "wash",
	"gr_sprout": "busy", "gr_water": "busy", "gr_prune": "busy", "gr_split": "busy", "gr_seed": "busy", "gr_pot": "busy", "gr_two": "busy", "gr_tree": "busy", "gr_roof": "busy",
}
const ACTION_LOOP := {
	"study": "write", "club_math": "write", "tutor": "write", "lang_class": "write", "night_class": "write",
	"old_lessons": "write", "letter": "write",
	"picture_book": "read", "read": "read", "read_store": "read",
	"eat": "eat", "eat_out": "eat", "dine": "eat", "dine_west": "eat", "night_snack": "eat", "banquet": "eat",
	"overtime": "type",
	"ball": "kick", "club_sport": "kick",
	"play_alley": "hop",
	"work": "fix", "side_fix": "fix",
	"help_out": "carry", "night_shift": "carry",
	"cook": "cook", "night_market": "cook",
	"fish": "fish", "chess": "chess",
	"chat": "talk", "club_campus": "talk", "side_tutor": "talk",
	"perform": "sing", "choir": "sing", "broadcast": "sing", "club_art": "sing",
	"piano": "piano",
	"puppet_try": "gaze", "puppet_cut": "brush", "puppet_voice": "sing", "puppet_show": "sing", "puppet_paid": "sing",
	"puppet_free": "talk", "puppet_gig": "sing", "puppet_teach": "talk", "puppet_return": "sing", "puppet_finish": "sing",
	"play_river": "kite", "play_roof": "kite",
	"walk_river": "gaze", "rail_talk": "gaze", "balcony": "gaze", "window_shop": "gaze",
	"wash": "wash", "factory_bath": "wash",
	"morning_walk": "exercise", "run_dawn": "exercise", "swim_class": "exercise",
	"blackboard": "chalk", "ground_write": "brush",
	# 点位菜单上后添的（PR #57）
	"pancake": "cook", "tea_runner": "carry", "mall_clerk": "talk", "river_run": "exercise", "laps": "exercise",
	"hopscotch": "hop", "sketch": "brush", "coal": "carry", "cards": "chess", "teach_chess": "chess",
	"flowers": "gaze", "boat": "gaze", "huqin": "sing",
	# 后半生押时间（content/events/later.yaml）
	"old_breakfast": "cook", "old_bikes": "fix", "mind_kids": "talk", "grandkid_park": "kite",
	"kid_homework": "write", "kid_run": "kick", "kid_listen": "talk", "kid_class": "read",
	"square_dance": "exercise", "pair_cook": "cook", "gk_pickup": "talk",
	# 门外的世界：早市、海边、乡下、看病、给住院的家里人送饭（content/maps/{market,seaside,village}.yaml、map.yaml 末尾）
	"soy_milk": "eat", "stall_sell": "talk", "market_walk": "gaze", "buy_veg": "talk", "haul_crate": "carry", "scrap_sell": "carry",
	"shell_buy": "talk", "sea_swim": "exercise", "sand_castle": "brush", "tide_dig": "brush", "ship_watch": "gaze",
	"feed_chicken": "carry", "farm_help": "carry", "creek_fish": "fish", "star_night": "gaze",
	"see_doctor": "gaze", "ward_meal": "eat",
	# 碰得上面的地方：庙会、电影院、图书馆、火车站、游乐场、动物园、百货大楼、老街、饭店、公交车、游戏厅、长城、河湾、雪乡、花堤、大学、草原、漓江、月牙泉、自己的店、灯塔岛、水族馆（content/maps/{fair,cinema,library,station,funfair,zoo,store,lane,hotel,bus,arcade,greatwall,lantern,snowtown,blossom,campus,steppe,lijiang,dunes}.yaml）
	"fair_walk": "gaze", "sugar_draw": "brush", "ring_toss": "kick", "stage_crawl": "gaze", "opera_watch": "gaze",
	"poster_look": "gaze", "film": "gaze", "skate": "exercise", "rink_watch": "gaze", "step_sit": "talk",
	"borrow_book": "read", "lib_read": "read", "paper_read": "read",
	"wait_sit": "talk", "board_read": "gaze", "carry_bags": "carry", "train_watch": "gaze",
	"fence_watch": "gaze", "merry_ride": "gaze", "cotton_candy": "eat", "wheel_ride": "gaze", "balloon_shoot": "gaze",
	"monkey_watch": "gaze", "elephant_feed": "eat", "panda_watch": "gaze",
	"window_train": "gaze", "cloth_look": "gaze", "toy_look": "gaze", "toy_buy": "carry", "candy_weigh": "eat", "ice_cream": "eat", "soda_share": "eat",
	"photo_window": "gaze", "photo_take": "gaze", "haircut": "gaze", "bath_soak": "gaze", "bath_tea": "eat",
	"arcade_watch": "gaze", "arcade_play": "type", "claw_try": "gaze", "dance_pad": "hop", "net_surf": "type",
	"lane_stroll": "gaze", "bloom_look": "gaze", "swing_sit": "talk", "wreath_buy": "carry",
	"ginkgo_walk": "gaze", "class_listen": "write", "lab_note": "write",
	"sand_listen": "gaze", "apricot_water": "eat", "camel_ride": "gaze", "sand_slide": "gaze", "dune_sunset": "gaze", "sand_stars": "gaze", "penguin_watch": "gaze", "penguin_feed": "gaze", "tank_watch": "gaze", "whale_wait": "gaze", "star_touch": "gaze", "jelly_watch": "gaze", "sea_far": "gaze", "beacon_turn": "gaze", "beacon_cat": "gaze", "beacon_chess": "chess", "lens_wipe": "wash",
	"hill_name": "gaze", "raft_ride": "gaze", "li_fish": "fish", "rice_noodle": "eat", "fisher_lamp": "gaze",
	"milk_tea": "eat", "grass_cloud": "gaze", "star_count": "gaze", "horse_brush": "chalk", "ovoo_round": "gaze",
	"fire_warm": "talk", "snow_gaze": "gaze", "pear_bite": "eat", "wood_split": "carry",
	"lamp_float": "brush", "lamp_watch": "gaze",
	"cloud_watch": "gaze", "wall_climb": "exercise", "badge_buy": "carry",
	"bus_look": "gaze", "bus_disc": "gaze", "seat_yield": "gaze", "bus_round": "gaze",
	"wedding_watch": "gaze", "feast": "eat", "dish_wash": "wash", "staff_meal": "eat",
	# 家里的东西（content/home.yaml）：看电视、听广播是望着；游戏机、电脑是手上忙；糊纸盒是刷浆糊；攒钱买的是搬回家
	"hm_tv": "gaze", "hm_radio": "gaze", "hm_console": "type", "hm_books": "read", "hm_tape": "read",
	"hm_pc": "type", "hm_pc_game": "type", "hm_milk": "eat", "hm_piece": "brush",
	"buy_console": "carry", "buy_tape": "carry", "buy_pc": "carry",
	# 人际圈子（content/circle.yaml）：攒门路的几样
	"class_help": "chalk", "help_neighbor": "carry", "visit_kin": "talk", "treat": "eat",
	# 本事（content/skills.yaml）：上课的几样，开夜班出租是手上忙
	"learn_swim": "exercise", "learn_taiji": "exercise", "learn_cook": "cook", "english_corner": "read", "learn_english": "read",
	"learn_computer": "type", "learn_ledger": "write", "learn_craft": "fix", "learn_drive": "type", "night_cab": "type",
	"side_books": "write", "side_translate": "write", "side_typing": "type", "side_overhaul": "fix", "side_feast": "cook",
	"learn_brush": "brush", "learn_music": "piano", "learn_music_tea": "sing", "learn_abacus": "write", "learn_run": "exercise",
	"side_couplets": "brush", "side_music": "sing",
	# 头等人家才有的享福事、穷人家孩子的招（docs/BIRTH.md 第十节）
	"vl_ride": "gaze", "vl_hide": "hop", "vl_sweets": "eat", "vl_morning": "eat", "vl_film": "gaze", "vl_night": "gaze",
	"vl_elephant": "eat", "vl_outfit": "gaze", "vl_treat": "eat", "vl_dance": "exercise", "vl_sparks": "gaze", "vl_drive": "type",
	"pr_sneak": "gaze", "pr_scrap": "fix", "pr_feast": "eat",
}
## 上学 / 上班（duty）按在哪个点上：坐办公桌敲电脑、修车铺修车、早点铺出摊…（没写的就招手进门）
const DUTY_LOOP := {
	"office_desk": "type", "bike_bench": "fix", "breakfast_stall": "cook", "class_desk": "write",
	"middle_desk": "write", "away_work": "carry", "river_bridge": "carry", "uni_gate": "read",
	"veg_stall": "talk",  # 清贫人家的孩子歇着的日子在早市帮家里看摊（tracks.yaml 的 restDuty）
}
const SIT_ACTIONS := ["listen", "accompany", "tea_box"]
const WAVE_ACTIONS := ["knock", "valley_shout"]
## 两个人一起做这几样时面对面（world_view 把两人错开得远一点）
const FACE_LOOPS := ["talk", "chess", "eat", "gaze"]
## 做事时头顶冒什么（第一个先冒，之后随机）
const FAMILY_BUBBLES := {
	"write": ["dots", "bulb"], "read": ["dots", "spark"], "eat": ["steam", "heart"], "type": ["dots", "sweat"],
	"kick": ["note", "spark"], "hop": ["note", "spark"], "fix": ["sweat", "spark"], "carry": ["sweat", "sweat"],
	"cook": ["steam", "heart"], "fish": ["dots", "bang"], "chess": ["ask", "bulb"], "talk": ["dots", "note"],
	"sing": ["note", "note"], "piano": ["note", "spark"], "kite": ["note", "spark"], "gaze": ["dots", "heart"],
	"wash": ["spark", "note"], "exercise": ["sweat", "note"], "chalk": ["dots", "spark"], "brush": ["dots", "spark"],
	"sit": ["dots", "heart"], "busy": ["dots", "sweat"], "wave": ["bang", "note"],
}
## 情绪动作在基础表里的位置 [行, 起始列]
const EMOTE_CELL := {"joy": [3, 0], "sad": [3, 4], "five": [4, 0], "shy": [4, 4], "wave": [2, 4], "laugh": [3, 0], "mad": [3, 4],
	"win": [3, 0], "yes": [3, 0], "relief": [3, 0], "good": [3, 0], "warm": [3, 0], "bad": [3, 4], "fail": [3, 4], "miss": [3, 4], "grief": [3, 4]}   ## 后两行是大事过后的那几出（drama3d.gd），平面画面里借用高兴、泄气的格子

var role := "qing"
var display_name := ""
var is_local := false
var hand := false  ## 正和 TA 牵着（duet/walk_ui.gd）
var led := false  ## 照着心思过（ui/focus_ui.gd）：自己这个人也由服务器领着走，和对门一样从插值缓冲里取位置
var net_target := Vector2.ZERO   ## 远端：插值缓冲算出的位置（已经是平滑的）
var snap_remote := false         ## 下一帧直接跳到 net_target（重连快照）
var action_label := ""
var way := ""                    ## 停下来在做的爱好是哪种做法（没在做是 ""）
var doing := ""                  ## 正在做的行动 id（没在做是 ""）
var at_spot := ""                ## 在哪个点位上做
var together := false            ## 这一次是两个人搭伴做的（长得快）
var asleep := false
var walking := false
var going := 0.0                 ## 这会儿横着走多快（像素每秒，带方向，抹平过）
var _gear := 0                   ## 第几挡：0 走 1 小跑 2 跑（_set_off 定）
var _set_t := -9.0
var stage := "childhood"
var needs: Dictionary = {}       ## 我的饱腹 / 精力 / 心情 / 清洁（world_view 从 WORLD.needs 喂；闲着时冒气泡用）
var face_to := 0                 ## 0 按走的方向；2 朝右 3 朝左（搭伴面对面、碰面招手时 world_view 设）
var neighbor: Node2D  ## 对门也在跟前时，头顶两个气泡往两边让
var no_tag := false              ## 底下已经有一条字幕写着是谁（ui/after_me.gd）：脚下的名字不画，免得压掉半截
var quiet_label := false         ## 搭伴挨着做同一件事：「一起……中」只让一个人写（world_view 设）
var tag_k := 1.0                 ## 名字牌缩到几成（world_view.gd 按镜头远近给，屏幕上总是一般大小）
var tag_dx := 0.0                ## 两人挨得太近时名字牌往两边让一让（画布坐标）
var fig_dy := 0.0                ## 3D 小人在水里、比站着的地方高低多少（世界像素，pool3d.gd 给）
var fig_low := 0.0               ## 露在水面上的只有脑袋：比站着矮多少，脚下的名字跟着提上来
var ashore := false              ## 镜头跟着另一个人下水去了，这个人还在岸上：名字和「……中」不画，免得孤零零挂着
var fig_dx := 0.0                ## 3D 小人比这个节点落后多少（世界像素，stage3d 的 _glide 给）：名字牌、气泡跟着人
var label_dx := 0.0              ## 「一起……中」挪到两人中间写
var label_dy := 0.0              ## 两人挨着各做各的：一个人的那行字抬高一行，不叠在一起
## 兼容旧接口：直接设目标 = 走直线过去
var far_k := 1.0                ## 这一下点得算多远（world_view 点地的时候给镜头近了几倍）：点在画面边上就是催他跑，不管镜头近不近
var walk_target := Vector2.ZERO:
	set(v):
		walk_target = v
		_set_off(v)
		_path = PackedVector2Array([v])
		_dest = v
		_resume = RESUME_MAX

var _path := PackedVector2Array()
var _dest := Vector2.ZERO  ## 这一趟要走到哪儿（路径的终点）。被服务器截了一步，人还是要走到这儿
var _resume := 0           ## 站住了又被服务器往回截，还能接着走几回（见 nudge）
var _t := 0.0
var _dir := 2       ## 2 朝右 3 朝左（侧视只有左右，竖着挪的时候保持原来的朝向）
var _phase := 0.0   ## 走路走到一步里的哪儿（0~8 帧）
var _idle := 0.0    ## 站着、坐着、在忙的小动作
var _sprite: Sprite2D
var _over: Node2D  ## 字和气泡那层（overlay.gd，z 71）
var _ball: Node2D  ## 对着踢的那个球（领头的那个人画）
var _ball_on := false  ## 上一帧画没画球
var _last_pos := Vector2.ZERO
var _base_tex: Texture2D
var _act_tex: Texture2D
var _sheets := "-"       ## 现在读着的是哪一套表（基础表的路径；"" = 3D 的图上放掉了；"-" 还没读过）
var _on_act := false     ## 现在贴的是专属动作表
var pass_with: Node2D = null  ## 对着踢球的那个人（不是 null 时，"kick" 换成 "pass"）
var pass_lead := false        ## 球由我来画、钟由我来走（两人里只一个）
## 这张图是实时 3D（world3d/stage3d.gd）：身子由 3D 小人演，这里不画精灵、影子和球，只留名字牌、在做什么、气泡。
## 两张精灵表也不读：一个人一个年纪两张，解开带 mipmap 共 80 MB 显存，3D 的图上一眼都看不见；回到 2D 的图再读
var body_3d := false:
	set(v):
		body_3d = v
		_sync_sheets()
		queue_redraw()
static var pass_clock := 0.0  ## 对着踢的钟：游戏时间（不用墙上的钟：卡顿、录屏时两人和球都还对得上）
var _loop := ""          ## 现在演的是哪一套（ACT_LOOP 里的名字，或 sit / wave / busy）
var _loop_t := 0.0
var _emote := ""         ## 正在演的情绪动作（EMOTE_CELL）
var _emote_left := 0.0
var emote_n := 0      ## 演过几出了：同一个动作接着再来一遍，也得从头演（stage3d.gd 看这个数）
var _bubbles: Array = [] ## [{kind, t, life}]，最多两个，后来的顶掉先来的
var _bubble_wait := 0.0  ## 下一个"做事气泡"还要等多久
var _idle_wait := 4.0    ## 下一个"闲着气泡"还要等多久


func setup(p_role: String, p_name: String, p_local: bool, pos: Vector2) -> void:
	role = p_role
	display_name = p_name
	is_local = p_local
	position = pos
	_last_pos = pos
	walk_target = pos
	net_target = pos
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.hframes = COLS
	_sprite.vframes = ROWS
	_sprite.scale = Vector2.ONE / ART_SCALE
	_sprite.offset = -FOOT * ART_SCALE
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_sprite)
	_over = Overlay.new(_draw_over)
	add_child(_over)
	# 对着踢的那个球：比人高一层（压在两人脚上），但还在夜版底下
	_ball = Overlay.new(_draw_pass)
	_ball.z_as_relative = true
	_ball.z_index = 1
	add_child(_ball)
	set_stage(stage)


## 按人生阶段换外观（LifeTime.at(turn).stage）
func set_stage(p_stage: String) -> void:
	stage = p_stage if p_stage in STAGES else "childhood"
	_sync_sheets()


## 这个年纪的两张精灵表在哪：基础表、专属动作表
func sheet_paths() -> Array:
	var name := "%s_%s" % [role, STAGE_FILE[stage]]
	return ["res://art/actors/%s.png" % name, "res://art/actors/%s_act.png" % name]


## 精灵表跟上现在的年纪和画法：2D 画身子就读这个年纪的两张（已经是就不动），3D 演身子就放掉
func _sync_sheets() -> void:
	if _sprite == null:
		return
	var paths := sheet_paths()
	var want := "" if body_3d else str(paths[0])
	if want != _sheets:
		_sheets = want
		_base_tex = null
		_act_tex = null
		if want != "":
			_base_tex = load(paths[0]) if ResourceLoader.exists(paths[0]) else null
			_act_tex = load(paths[1]) if ResourceLoader.exists(paths[1]) else null
		_sprite.texture = null
		_on_act = true  # 让 _use_sheet 一定换一次
		_use_sheet(false)
	_sprite.visible = _base_tex != null and not body_3d


func set_path(points: PackedVector2Array) -> void:
	if not points.is_empty():
		_set_off(points[points.size() - 1])
	_path = points
	if not points.is_empty():
		_dest = points[points.size() - 1]
		_resume = RESUME_MAX


## 服务器校正：人和还没走完的路一起平移，不会被拽回去再走一遍
## 服务器的校正（world_view._reconcile 算出来的差，一帧吃一点）。
## 人和半路的拐点跟着挪，终点不挪：手机卡一下（两次上报之间走得比服务器的限速远），服务器把那一步截短，
## 原来连终点一起挪，人就停在离点的地方差十几个像素的位置，再也不走了。现在接着走到点的那个地方。
## 已经站住了才被截回来的，重新朝终点走；最多 RESUME_MAX 回，服务器要是一直不放行（不该有），不来回拉锯。
func nudge(step: Vector2) -> void:
	position += step
	for i in _path.size() - 1:
		_path[i] += step
	if _path.is_empty() and _resume > 0 and position.distance_to(_dest) > 1.0:
		_resume -= 1
		_path = PackedVector2Array([_dest])


## 起步那一下定挡：这一趟多远。路上改了主意接着算；离得不远又紧跟着点一下，就是催他快点
func _set_off(to: Vector2) -> void:
	var gap := position.distance_to(to) * far_k
	var far: Array = PACE[stage].far
	var g := 2 if gap > float(far[1]) else (1 if gap > float(far[0]) else 0)
	if not _path.is_empty() and gap > 30.0 and signf(to.x - position.x) == signf(_path[_path.size() - 1].x - position.x):
		g = mini(2, maxi(g, _gear + 1)) if _t - _set_t < HURRY_TAP else maxi(g, _gear)
	_gear = g
	_set_t = _t


## 这会儿走多快（像素每秒）
func pace() -> float:
	var p: Dictionary = PACE[stage]
	var v: float = [p.walk, p.jog, p.run][_gear]
	var left := position.distance_to(_path[_path.size() - 1]) if not _path.is_empty() else 0.0
	if _gear > 0:
		v = lerpf(float(p.walk), v, clampf(left / SLOW_DOWN, 0.0, 1.0))
		if is_instance_valid(neighbor) and neighbor.visible and neighbor.walking and _t - _set_t > HURRY_TAP and left > SLOW_DOWN:
			var gap: Vector2 = neighbor.position - position
			var his: float = neighbor.going
			if absf(gap.y) < 40.0 and absf(gap.x) < BESIDE and his * (_path[_path.size() - 1].x - position.x) > 0.0 and absf(his) < v:
				v = maxf(float(p.walk), absf(his))
	if hand and stage == "old":
		v = minf(v, float(p.walk))   # 老了，搀着，谁也不赶
	return v * walk_k


## 本地角色沿路径走 delta 秒（_process 每帧调；单测直接调）
func advance(delta: float) -> void:
	var busy := action_label != "" or asleep
	var budget := pace() * delta
	while not busy and budget > 0.0 and not _path.is_empty():
		var to := _path[0] - position
		if to.length() <= budget:
			position = _path[0]
			budget -= to.length()
			_path.remove_at(0)
		else:
			position += to.normalized() * budget
			budget = 0.0


func _process(delta: float) -> void:
	_t += delta
	var before := position
	if is_local and not led:
		advance(delta)
	else:
		if snap_remote or position.distance_to(net_target) > 500.0:
			position = net_target
			before = position  # 瞬移不算走路
			snap_remote = false
		else:
			# 缓冲给出的已经是匀速轨迹，这里只做很轻的平滑，抹掉帧间的小抖动
			position = position.lerp(net_target, 1.0 - exp(-25.0 * delta))
	var v := (position - before) / maxf(delta, 0.001)
	walking = absf(v.x) > 25.0
	going = lerpf(going, v.x, 1.0 - exp(-10.0 * delta))
	if walking:
		_dir = 2 if v.x > 0 else 3
		# 按走了多远翻帧：一整步 8 帧，脚底基本不打滑
		_phase += absf(v.x) * delta / float(STRIDE.get(stage, 110.0)) * 8.0
	else:
		_phase = 0.0
	_idle += delta
	_loop_t += delta
	_tick_moods(delta)
	# 精灵按世界原大：抵消掉节点自己的放大
	var art := ACT_ART_SCALE if _on_act else ART_SCALE
	if _sprite != null and not is_equal_approx(_sprite.scale.x * scale.x, 1.0 / art):
		_sprite.scale = Vector2.ONE / (art * maxf(scale.x, 0.01))
	if pass_lead and _loop == "pass":
		pass_clock += delta
	_update_frame()
	queue_redraw()
	if _over != null:
		_over.position = Vector2(fig_dx, fig_dy) / maxf(scale.x, 0.01) if body_3d else Vector2.ZERO
		_over.queue_redraw()
	# 球那层：对着踢时每帧重画；刚解对那一帧也再画一次，把上一帧留下的球擦掉
	var ball_on := pass_lead and _loop == "pass"
	if _ball != null and (ball_on or _ball_on):
		_ball.queue_redraw()
	_ball_on = ball_on


## 贴哪张表：基础表（走、站、坐、睡、招手、情绪）还是专属动作表
func _use_sheet(act: bool) -> void:
	if _sprite == null:
		return
	act = act and _act_tex != null
	if act == _on_act and _sprite.texture != null:
		return
	_on_act = act
	_sprite.texture = _act_tex if act else _base_tex
	_sprite.vframes = ACT_ROWS if act else ROWS
	var art := ACT_ART_SCALE if act else ART_SCALE
	_sprite.offset = -FOOT * art
	_sprite.scale = Vector2.ONE / (art * maxf(scale.x, 0.01))


## 正在做的这件事演哪一套："" 没在做；ACT_LOOP 里的名字；或 sit / wave / busy
func loop_name() -> String:
	var lp := base_loop()
	return "pass" if lp == "kick" and pass_with != null else lp


## 不看搭伴、光按在做什么挑的那一套
func base_loop() -> String:
	if asleep or action_label == "":
		return ""
	if doing.begins_with("kin_"):   # 做成了一样，两个人凑到一块儿：手上空着，动作由 stage3d 的双人戏演
		return ""
	if doing == "duty":
		return str(DUTY_LOOP.get(at_spot, "wave"))
	if WAY_LOOP.has(way):
		return str(WAY_LOOP[way])
	if ACTION_LOOP.has(doing):
		return str(ACTION_LOOP[doing])
	if doing in SIT_ACTIONS:
		return "sit"
	if doing in WAVE_ACTIONS:
		return "wave"
	return "busy"


## 演一个情绪动作（joy 高兴 / sad 泄气 / five 击掌 / shy 挠头 / wave 招手），走路和睡觉时不演
func play_emote(name: String, secs := 1.3) -> void:
	if not EMOTE_CELL.has(name):
		return
	_emote = name
	_emote_left = secs
	emote_n += 1
	_idle = 0.0


## 心里那点事：刚出的大事留下的劲头（-1 到 1），过一阵自己淡下去
const FEEL := {"win": [1.0, 5.0], "yes": [0.75, 2.8], "relief": [0.8, 3.6], "good": [0.55, 1.6], "warm": [0.85, 2.6], "bad": [-0.7, 3.2], "fail": [-1.0, 5.4], "miss": [-0.65, 3.4], "grief": [-1.0, 6.0]}
const FEEL_FADE := 26.0
var _glow := 0.0

## 刚看完一张结果卡（main.gd）：人在街上把这股劲演完，之后一阵子走路站着都带着它
func feel(what: String) -> void:
	if not FEEL.has(what):
		return
	_glow = FEEL[what][0]
	if not asleep and action_label == "":
		play_emote(what, FEEL[what][1])


## 这会儿心情多好（-1 到 1）：平日的底子加上刚出的那件事
func heart() -> float:
	return clampf((float(needs.get("mood", 60.0)) - 58.0) / 34.0 * (1.0 - 0.8 * absf(_glow)) + _glow, -1.0, 1.0)


## 头顶冒一个气泡（bubble.gd 的 kind）
func bubble(kind: String, life := 1.8) -> void:
	if kind == "pair" and quiet_label:
		return  # 两个人挨着：两个圆让另一个人冒一个就够了
	if not _bubbles.is_empty() and str(_bubbles[-1].kind) == kind and float(_bubbles[-1].t) < 0.6:
		return
	_bubbles.append({"kind": kind, "t": 0.0, "life": life})
	while _bubbles.size() > 2:
		_bubbles.pop_front()


## 刚当场做完一回（服务器的 did）：看需求和属性怎么变的，脸上、头顶给个反应
func react(did: Dictionary) -> void:
	var nd: Dictionary = did.get("nd", {}) if did.get("nd") is Dictionary else {}
	var mood := float(nd.get("mood", 0.0))
	var energy := float(nd.get("energy", 0.0))
	var st: Dictionary = did.get("s", {}) if did.get("s") is Dictionary else {}
	var grew := 0.0
	for k in st:
		grew += maxf(0.0, float(st[k]))
	if bool(did.get("tg", false)):
		bubble("pair", 2.0)
	elif mood <= -3.0:
		play_emote("sad", 1.4)
		bubble("cloud", 1.8)
	elif mood >= 4.0 or grew >= 1.5:
		play_emote("joy", 1.1)
		bubble("heart" if mood >= 4.0 else "spark", 1.6)
	elif energy <= -10.0:
		bubble("sweat", 1.6)
	else:
		bubble("spark", 1.3)


func _tick_moods(delta: float) -> void:
	for b in _bubbles:
		b.t = float(b.t) + delta
	_glow = move_toward(_glow * exp(-delta / FEEL_FADE), 0.0, delta * 0.004)
	_bubbles = _bubbles.filter(func(b): return float(b.t) < float(b.life))
	if _emote_left > 0.0:
		_emote_left -= delta
		if _emote_left <= 0.0:
			_emote = ""
			face_to = 0 if action_label == "" else face_to
	var lp := loop_name()
	if lp != _loop:
		_loop = lp
		_loop_t = 0.0
		_bubble_wait = 0.5
		if lp != "":
			_emote = ""
			_emote_left = 0.0
	if not visible:
		return
	if lp != "":
		_bubble_wait -= delta
		if _bubble_wait <= 0.0:
			var kinds: Array = FAMILY_BUBBLES.get(lp, ["dots"])
			var first := _loop_t < 1.0
			var kind: String = "pair" if together and (first or randf() < 0.35) else str(kinds[0] if first else kinds[randi() % kinds.size()])
			bubble(kind, 1.7)
			_bubble_wait = randf_range(3.2, 5.2)
		_idle_wait = randf_range(4.0, 7.0)
		return
	if asleep:
		return
	# 闲着：累了、心里不痛快就冒一下，偶尔还泄口气
	_idle_wait -= delta
	if _idle_wait > 0.0 or walking or _emote != "":
		return
	_idle_wait = randf_range(6.0, 10.0)
	var en := float(needs.get("energy", 60.0))
	var md := float(needs.get("mood", 60.0))
	var hu := float(needs.get("hunger", 60.0))
	if en < 22.0:
		bubble("zzz", 2.0)
		play_emote("sad", 1.2)
	elif md < 30.0:
		bubble("cloud", 2.0)
		play_emote("mad" if randf() < 0.35 else "sad", 1.8)
	elif hu < 25.0:
		bubble("steam", 1.8)
	elif md > 78.0 and randf() < 0.5:
		bubble("note", 1.6)
		play_emote("laugh", 1.7)


func _update_frame() -> void:
	if _sprite == null or _base_tex == null:
		return
	var row := 1
	var col := 0
	var lp := _loop
	var dir := _dir
	if face_to != 0 and not walking:
		dir = face_to
	_sprite.flip_h = dir == 3
	if lp != "" and lp in ACT_LOOP and _act_tex != null:
		# 专属动作：一圈 4 帧，节奏按这套动作的性子（钓鱼慢、颠球快）
		_use_sheet(true)
		var i := ACT_LOOP.find(lp)
		if lp == "pass":
			# 对着踢：球到脚边那一下才出脚（按球走到哪挑帧，不按节拍轮播）
			var ph := _pass_phase()
			var c := 2 if ph < 0.1 else (3 if ph < 0.24 else (1 if ph > 0.84 else 0))
			_sprite.frame = (i / 2) * COLS + (i % 2) * 4 + c
			return
		var fps: float = {"fish": 2.2, "gaze": 1.8, "read": 1.6, "kick": 6.0, "hop": 6.5, "exercise": 2.6, "chess": 2.4, "piano": 6.0}.get(lp, 4.5)
		_sprite.frame = (i / 2) * COLS + (i % 2) * 4 + int(_loop_t * fps) % 4
		return
	_use_sheet(false)
	if asleep:
		row = 2
		col = 2 + int(_idle / 1.6) % 2
	elif lp == "sit":
		row = 2
		col = int(_idle / 0.7) % 2
	elif lp == "wave":
		row = 2
		col = 4 + int(_idle * 7.0) % 4
	elif lp != "":
		col = 4 + int(_idle * 5.0) % 4
	elif walking:
		row = 0
		col = int(_phase) % 8
	elif _emote != "":
		var cell: Array = EMOTE_CELL[_emote]
		row = int(cell[0])
		var fps2 := 7.0 if _emote == "wave" else 5.5
		var k := int((_idle) * fps2)
		# 高兴、击掌演一遍就停在最后一帧附近；泄气、挠头来回
		if _emote in ["joy", "five"]:
			k = mini(k, 3) if k < 8 else 3
		col = int(cell[1]) + k % 4
	else:
		# 站着：慢慢喘气，隔几秒眨一下眼
		var k := int(_idle * 2.2) % 4
		col = 3 if fmod(_idle + float(role.length()), 4.3) < 0.14 else (k if k < 3 else 1)
	_sprite.frame = row * COLS + col


## 对着踢这一圈走到哪了：0 = 正好轮到我出脚（领头的在 0，另一个差半圈）
func _pass_phase() -> float:
	var u := fmod(pass_clock / PASS_PERIOD, 1.0)
	return u if pass_lead else fmod(u + 0.5, 1.0)


## 两人中间那一个球：从出脚的人脚边滚到另一个人脚边，先弹两下再贴地滚，越滚越慢；转着
func _draw_pass(cv: CanvasItem) -> void:
	if body_3d or not pass_lead or _loop != "pass" or _sprite == null or not _sprite.visible:
		return
	if pass_with == null or not is_instance_valid(pass_with) or not pass_with.visible:
		return
	var u := fmod(pass_clock / PASS_PERIOD, 1.0)
	var f := fmod(u * 2.0, 1.0)
	var mine := u < 0.5  # 前半圈从我脚下出去，后半圈从对面回来
	var k := 1.0 / maxf(scale.x, 0.01)
	var h := _height()
	var r := 8.5 * h / 170.0 + 1.5
	var reach := h * 0.2
	var me := Vector2(signf(pass_with.position.x - position.x) * reach, 0.0)
	var other := (pass_with.position - position) * k + Vector2(-signf(pass_with.position.x - position.x) * reach, 0.0)
	var a := me if mine else other
	var b := other if mine else me
	var e := 1.0 - pow(1.0 - f, 1.7)
	var x := lerpf(a.x, b.x, e)
	var hop := absf(sin(f * PI * 2.0)) * (1.0 - f) * h * 0.09
	var at := Vector2(x, lerpf(a.y, b.y, e) - r - hop)
	# 影子：球离地越高越小
	cv.draw_set_transform(Vector2(x, lerpf(a.y, b.y, e) + 1.0), 0.0, Vector2(1.0, 0.3))
	cv.draw_circle(Vector2.ZERO, r * (1.1 - hop / (h * 0.09 + 0.01) * 0.3), Color(P.INK, 0.2))
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	cv.draw_circle(at, r, P.PAPER_HI)
	var spin := (x - a.x) / r * signf(b.x - a.x)
	var pent := PackedVector2Array()
	for i in 5:
		pent.append(at + Vector2.from_angle(spin + i * TAU / 5.0) * r * 0.4)
	cv.draw_colored_polygon(pent, P.INK)
	for i in 3:
		var d := Vector2.from_angle(spin + i * TAU / 3.0 + 0.6)
		cv.draw_line(at + d * r * 0.44, at + d * r * 0.92, P.INK, 1.0, true)
	cv.draw_arc(at, r, 0.0, TAU, 20, P.INK, 1.6, true)


func _draw() -> void:
	if body_3d:
		return
	var c := P.role_color(role)
	# 脚下的影子（墨网点的感觉：半透明墨）
	var w := 26.0 if stage == "childhood" else 32.0
	draw_set_transform(Vector2(4, 2), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, w, Color(P.INK, 0.16))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _sprite == null or not _sprite.visible:
		_draw_fallback(c)


## 名字牌、"正在做什么"、气泡：画在 overlay.gd 那层（z 71），不被夜色和光与空气压灰
func _draw_over(cv: CanvasItem) -> void:
	if _sprite == null or (not _sprite.visible and not body_3d):
		return
	var c := P.role_color(role)
	# 实时 3D 的人偶比 2D 精灵高两成（stage3d.FIG_SCALE），头发还蓬出去一截：字和气泡跟着抬，别盖在脸上
	var head := -_height() * (BODY_3D_K if body_3d else 1.0) / maxf(scale.x, 0.01) - (24.0 if body_3d else 14.0)
	if not no_tag and not ashore:
		_name_tag(cv, c)
	if asleep:
		_text(cv, "z z", Vector2(34, head + 30 + sin(_t * 2.0) * 6.0), 28, P.INK_SOFT)
	elif action_label != "" and not quiet_label and not ashore:
		_doing_tag(cv, Vector2(label_dx, label_dy + head - 18 + sin(_t * 3.0) * 3.0), P.OVERLAP if together else P.INK)
	_draw_bubbles(cv, head, c)


## 正往哪边走（-1 左 / 1 右，站着是 0）：3D 的镜头跟着往那边让一点
func heading() -> float:
	return 0.0 if not walking else (1.0 if _dir == 2 else -1.0)


## 两人面对面时，气泡往外让。按眼前的位置算，插值、离线逛逛、两个人恰好站在同一点也管用。
func bubble_side() -> float:
	if is_instance_valid(neighbor) and neighbor.visible and absf(position.y - neighbor.position.y) < 120.0 and absf(position.x - neighbor.position.x) < scale.x * 138.0:
		if is_equal_approx(position.x, neighbor.position.x):
			return -1.0 if role == "qing" else 1.0
		return -1.0 if position.x < neighbor.position.x else 1.0
	return 1.0 if (face_to if face_to != 0 and not walking else _dir) == 2 else -1.0


func _draw_bubbles(cv: CanvasItem, head: float, c: Color) -> void:
	if _bubbles.is_empty():
		return
	var side := bubble_side()
	var k := tag_k / maxf(scale.x, 0.01)   # 跟名字牌一样，镜头推近了不跟着变大
	var lift := 18.0 + 44.0 * k - label_dy if action_label != "" and not quiet_label else 10.0
	for i in _bubbles.size():
		var b: Dictionary = _bubbles[i]
		var at := Vector2(side * (34.0 + i * 10.0), head - lift - i * 46.0 * k)
		Bubble.draw(cv, str(b.kind), at, 22.0 * k, c, float(b.t), float(b.life), -side)


func _doing_text() -> String:
	var tail := "…" if action_label.contains("，") else "中…"  # 「上学，回来帮家里收摊」这种半句话后头接不了「中」
	return ("一起" if together else "") + action_label + tail


const NAME_FS := 26


## 名字牌占的地方（相对脚下那一点）：点位的牌子靠它让开（world_view.gd → body_rects）
func name_box() -> Rect2:
	var w := P.display().get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FS).x
	var k := tag_k / maxf(scale.x, 0.01)
	return Rect2((-w / 2.0 - 16.0) * k + tag_dx, 14.0 - fig_low / maxf(scale.x, 0.01), (w + 32.0) * k, 36.0 * k)


## 脚下的名字：自己的是整块专色反白，对门的是白纸黑字、边是 TA 的颜色
func _name_tag(cv: CanvasItem, c: Color) -> void:
	var box := name_box()
	var k := tag_k / maxf(scale.x, 0.01)
	cv.draw_set_transform(box.position, 0.0, Vector2(k, k))
	var r := Rect2(Vector2.ZERO, box.size / k)
	Paper.sheet(cv.get_canvas_item(), r, c if is_local else P.PAPER_HI, P.INK if is_local else c, P.SHADE, Vector2(2, 4), 2.6)
	cv.draw_string(P.display(), Vector2(16.0, r.get_center().y + NAME_FS * 0.36), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FS, P.PAPER_HI if is_local else P.INK)
	cv.draw_set_transform(Vector2.ZERO)


## 头顶上「写作业中…」：一小片白纸，墨边
func _doing_tag(cv: CanvasItem, at: Vector2, ink: Color) -> void:
	var f := P.display()
	var s := _doing_text()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var k := tag_k / maxf(scale.x, 0.01)
	cv.draw_set_transform(at, 0.0, Vector2(k, k))
	Paper.sheet(cv.get_canvas_item(), Rect2(-w / 2.0 - 14.0, -18.0, w + 28.0, 36.0), P.PAPER_HI, ink, P.SHADE, Vector2(2, 4), 2.4)
	cv.draw_string(f, Vector2(-w / 2.0, 9.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
	cv.draw_set_transform(Vector2.ZERO)


## 精灵里的人有多高（世界像素）
func _height() -> float:
	return float(HEIGHT.get(stage, 160.0)) - (6.0 if role == "mei" else 0.0)


func _draw_fallback(c: Color) -> void:
	var bob := sin(_t * 12.0) * 4.0 if walking else 0.0
	if asleep:
		draw_circle(Vector2(0, -24), 26.0, Color(c, 0.85))
		draw_arc(Vector2(0, -24), 26.0, 0, TAU, 32, P.INK, 3.0)
		_text(self, "z z", Vector2(30, -64 + sin(_t * 2.0) * 6.0), 30, P.INK_SOFT)
		return
	var body := Rect2(Vector2(-20, -40 + bob), Vector2(40, 44))
	draw_rect(Rect2(body.position + Vector2(3, 2), body.size), Color(c, 0.9))
	draw_rect(body, P.INK, false, 3.0)
	draw_circle(Vector2(3, -64 + bob), 22.0, Color(c, 0.9))
	draw_arc(Vector2(0, -66 + bob), 22.0, 0, TAU, 32, P.INK, 3.0)
	draw_circle(Vector2(-7, -68 + bob), 2.5, P.INK)
	draw_circle(Vector2(7, -68 + bob), 2.5, P.INK)
	_text(self, display_name, Vector2(0, 36), 28, c)
	if action_label != "":
		_text(self, _doing_text(), Vector2(0, -104 + sin(_t * 3.0) * 3.0), 26, P.OVERLAP if together else P.INK_SOFT)


## rim > 0：字外面描一圈纸色（像印在一小条贴纸上），压在夜色、网点、光柱上都读得出
func _text(cv: CanvasItem, s: String, at: Vector2, size: int, color: Color, rim := 0) -> void:
	var f := P.font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if rim > 0:
		cv.draw_string_outline(f, at - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, rim, Color(P.PAPER_HI, 0.9))
	cv.draw_string(f, at - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
