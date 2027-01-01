extends RefCounted
## 做哪件事演哪套动作：行动 id（content/map.yaml）、爱好的做法 id → 动作名（就是 world/actor.gd 的 ACT_LOOP 里那些）。
## 横版的 world/actor.gd 和能走的城 walk/deeds/ 共用这一张表，加了新行动只在这儿配一回（unit_life.gd 看着）。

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
const SIT_ACTIONS := ["listen", "accompany", "tea_box"]
const WAVE_ACTIONS := ["knock", "valley_shout"]


## 身子底下那套：做法自己有的先用，没有照行动，都没有就是通用的在忙
static func of(act: String, way := "") -> String:
	if WAY_LOOP.has(way):
		return str(WAY_LOOP[way])
	if ACTION_LOOP.has(act):
		return str(ACTION_LOOP[act])
	if act in SIT_ACTIONS:
		return "sit"
	return "wave" if act in WAVE_ACTIONS else "busy"
