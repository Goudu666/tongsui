extends Node
## 《同岁》的声音导演：配乐、环境音、音效三样都归它管。
##
## 游戏代码不需要知道它的存在。它挂在主场景下面，自己带一个观察者（main_observer.gd）
## 去看主场景的状态和联机信号，再翻译成下面这几个接口。以后主场景重构了，
## 只要换掉观察者，或者直接调这些接口：
##   set_scene(name)                      title / roll / life / ending
##   set_life(...)                        每帧：人在哪儿、几点、哪个阶段、两人多近、默契多少
##   cue(name) / act(action_id)           界面音、行动音
##   sting(kind)                          默契乐句
##   reveal_cue(cue, db, pitch)           关口揭晓那把尺子的声音：音效照放，再起高光（rise / pass / top / miss）
##   grow(stage)                          长大：放 grow_<阶段>，这一段配乐收掉，放完从新阶段开始
##   step(role, pos, moved, mine)         脚步（没有 3D 小人时，按走了多远数步子）
##   footfall(role, pos, mine, gain, run)  脚步（3D 小人的脚真落地那一下）
##   ending_time() / ending_restart()     结局曲放到第几秒、从头再放（一生回放对拍子）
##
## 设计说明见 docs/AUDIO.md；素材由 tools/audio/build_audio.py 生成。

const SongBook := preload("res://scripts/ui/song_book.gd")
const MusicPlayer := preload("res://scripts/audio/music_player.gd")
const Soundscape := preload("res://scripts/audio/soundscape.gd")
const WorkSound := preload("res://scripts/audio/work_sound.gd")
const Observer := preload("res://scripts/audio/main_observer.gd")
## 三条总线和每个音效的音量（BUS_DB / CUE_DB）：改音量只改那一个文件
const Mix := preload("res://scripts/audio/mix_table.gd")

const SFX_DIR := "res://audio/sfx/"
const MANIFEST := "res://audio/manifest.json"
const SETTINGS := "user://audio.cfg"
const STAGE_FILE := {"childhood": "child", "teen": "teen", "young": "young", "middle": "middle", "old": "old"}
## 一步多长（像素）。小孩步子碎，老人步子慢
const STRIDE := {"child": 44.0, "teen": 54.0, "young": 60.0, "middle": 60.0, "old": 48.0}
const STEP_PITCH := {"child": 1.18, "teen": 1.06, "young": 1.0, "middle": 0.96, "old": 0.92}
## 行动 → 声音（素材在 sfx/act_*.ogg，做法在 tools/audio/tongsui_audio/foley.py）。没写在这儿的行动用自己的名字
const ACT_ALIAS := {
	# 头等人家的享福事、穷人家孩子的招（docs/BIRTH.md 第十节）
	"vl_ride": "ignition", "vl_drive": "ignition", "vl_hide": "hop", "vl_sweets": "munch", "vl_morning": "feast", "vl_treat": "feast", "pr_feast": "feast",
	"vl_film": "cinema", "pr_sneak": "cinema", "vl_night": "cabin", "vl_elephant": "munch", "vl_outfit": "shop", "vl_dance": "claps", "vl_sparks": "oh",
	"pr_scrap": "work",
	# 吃喝
	"soy_milk": "drink", "soda_share": "drink", "hm_milk": "drink",
	"dine": "feast", "dine_west": "feast", "banquet": "feast", "treat": "feast", "staff_meal": "feast", "ward_meal": "feast",
	"pancake": "eat_out", "night_snack": "eat_out",
	"pair_cook": "cook", "learn_cook": "cook", "old_breakfast": "cook", "side_feast": "cook",
	"ice_cream": "spoon", "sugar_draw": "spoon",
	"bath_tea": "listen", "tea_box": "listen", "tea_runner": "listen",
	# 纸笔、书本、桌子上的活
	"kid_homework": "study", "club_math": "study", "tutor": "study", "lang_class": "study", "night_class": "study", "kid_class": "study", "side_tutor": "study", "letter": "study", "sketch": "study", "old_lessons": "study",
	"picture_book": "read", "read_store": "read", "lib_read": "read", "class_listen": "study", "lab_note": "study", "borrow_book": "read", "hm_books": "read",
	"paper_read": "newspaper", "board_read": "newspaper", "poster_look": "newspaper", "window_shop": "newspaper",
	"ground_write": "brush", "learn_brush": "brush", "side_couplets": "brush",
	"blackboard": "chalk",
	"learn_ledger": "abacus", "learn_abacus": "abacus", "side_books": "abacus",
	"overtime": "typing", "side_translate": "typing", "side_typing": "typing", "learn_computer": "typing", "net_surf": "typing", "hm_pc": "typing", "hm_pc_game": "typing",
	"english_corner": "cassette", "learn_english": "cassette", "hm_tape": "cassette",
	"see_doctor": "stamp",
	# 水
	"factory_bath": "bath",
	"bath_soak": "wash", "accompany": "wash",
	"swim_class": "swim", "learn_swim": "swim", "sea_swim": "swim",
	"creek_fish": "wade", "tide_dig": "wade", "lamp_float": "wade",
	"boat": "row",
	# 跑跑跳跳、玩
	"hopscotch": "hop",
	"run_dawn": "run", "river_run": "run", "laps": "run", "club_sport": "run", "learn_run": "run", "kid_run": "run", "mind_kids": "run",
	"walk_river": "stroll", "morning_walk": "stroll", "grandkid_park": "stroll", "gk_pickup": "stroll", "market_walk": "stroll", "fair_walk": "stroll", "visit_kin": "stroll", "wall_climb": "stroll",
	"teach_chess": "chess",
	"hm_console": "gamepad", "arcade_play": "gamepad", "arcade_watch": "gamepad",
	"claw_try": "claw",
	"merry_ride": "carousel", "window_train": "carousel",
	"wheel_ride": "cabin",
	"ring_toss": "rings",
	"balloon_shoot": "shoot",
	"sand_castle": "sand",
	# 干活
	"side_fix": "work", "learn_craft": "work", "side_overhaul": "work", "old_bikes": "work",
	"learn_drive": "ignition", "night_cab": "ignition",
	"night_shift": "heave", "haul_crate": "heave", "carry_bags": "heave", "coal": "heave", "help_neighbor": "heave",
	"farm_help": "hoe",
	"feed_chicken": "feed",
	"help_out": "sweep", "class_help": "sweep",
	"hm_piece": "craft", "puppet_cut": "craft",
	"flowers": "water",
	"photo_take": "photo",
	"mall_clerk": "shop", "night_market": "shop", "stall_sell": "shop", "buy_veg": "shop", "scrap_sell": "shop", "shell_buy": "shop", "cotton_candy": "shop", "candy_weigh": "shop", "cloth_look": "shop", "toy_look": "shop", "toy_buy": "shop", "badge_buy": "shop", "buy_console": "shop", "buy_tape": "shop", "buy_pc": "shop",
	# 坐着看着、说话
	"puppet_free": "chat", "puppet_teach": "chat",
	"rail_talk": "sit", "balcony": "sit", "ship_watch": "sit", "train_watch": "sit", "step_sit": "sit", "wait_sit": "sit", "star_night": "sit", "cloud_watch": "sit", "lamp_watch": "sit", "lane_stroll": "stroll", "ginkgo_walk": "stroll", "bloom_look": "sit", "swing_sit": "sit", "wreath_buy": "shop", "snow_gaze": "sit", "fire_warm": "sit", "milk_tea": "drink", "rice_noodle": "eat", "sand_listen": "sit", "apricot_water": "iced", "camel_ride": "camel", "sand_slide": "slide", "dune_sunset": "sit", "sand_stars": "sit", "penguin_watch": "oh", "penguin_feed": "penguin", "tank_watch": "sit", "whale_wait": "sit", "star_touch": "wade", "jelly_watch": "sit", "sea_far": "sit", "beacon_turn": "sit", "beacon_cat": "catpet", "beacon_chess": "chess", "lens_wipe": "wipe", "hill_name": "sit", "raft_ride": "raft", "li_fish": "fish", "fisher_lamp": "sit", "grass_cloud": "sit", "star_count": "sit", "horse_brush": "groom", "ovoo_round": "stroll", "pear_bite": "munch", "wood_split": "heave", "photo_window": "sit", "panda_watch": "sit", "rink_watch": "sit",
	"bus_look": "bus", "bus_disc": "bus", "seat_yield": "bus", "bus_round": "bus",
	"fence_watch": "oh", "monkey_watch": "oh", "wedding_watch": "oh", "stage_crawl": "oh", "valley_shout": "oh",
	"elephant_feed": "munch",
	"hm_tv": "tv",
	"hm_radio": "radio",
	"film": "cinema",
	# 台上、乐器
	"club_art": "perform", "club_campus": "perform", "opera_watch": "perform", "kid_listen": "perform", "puppet_show": "perform", "puppet_paid": "perform", "puppet_gig": "perform", "puppet_return": "perform", "puppet_finish": "perform",
	"broadcast": "mic",
	"learn_music": "huqin", "learn_music_tea": "huqin", "side_music": "huqin",
	"choir": "sing", "puppet_voice": "sing",
	"square_dance": "claps", "puppet_try": "claps",
	"learn_taiji": "taiji"
}
## 做得久的事隔这么多秒再轻轻响一声（倒水、翻页、敲键盘不会只有一下）；这几样只响一下
const ACT_AGAIN := Vector2(7.0, 12.0)
const ACT_ONCE := ["sleep", "duty", "knock", "photo_take", "bus_look", "bus_round", "bus_disc", "seat_yield"]
## 每种地面录了几步（foley.py 的 STEP_TAKES）
const STEP_TAKES := 5
## 揭晓：名次章的音高（reveal.gd 砸横章那一下），认它来起 top
const TOP_PITCH := 1.12
## 揭晓的声音隔这么久没来，下一颗算盘珠就算新的一回揭晓
const REVEAL_GAP := 4.0
## 三条总线的音量（0~1），玩家在菜单（ui/system_menu.gd）里拖。乘在混音表的总线音量上，存在 SETTINGS 里
const VOLUME_BUSES := ["Music", "Ambience", "Sfx"]

var music: MusicPlayer
var scape: Soundscape
var work: WorkSound       ## 一直做一件事的声音：弹琴、翻书、拍球
var volume := {"Music": 1.0, "Ambience": 1.0, "Sfx": 1.0}

var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _steps: Array[AudioStreamPlayer] = []
var _step_i := 0
var _cache: Dictionary = {}
var _walked := {}
var _stage := "child"
var _look := "child"  ## 声景按哪个年代（STAGE_FILE 的值）：era.look，没有就是 _stage
var _map: Dictionary = {}
var _scene_of := {}               ## 地点 → 在哪张图上（找地方的歌用）
var _focus := 0.0
const STILL_DB := 42.0   ## 静下来时环境声沉多少
var _still := 0.0
var _still_left := 0.0
var _reveal_at := -100.0  ## 上一下揭晓的声音是什么时候（秒）
var _rose := false        ## 这一回揭晓的 rise 起过了
var _took_over_at := -100.0  ## 上一回揭晓的高光真响起来是什么时候
var _weather := ""
var _here := Vector2.ZERO  ## 我在哪儿
var _space := {}           ## 这会儿的回声：{size, damp, wet}（一点点挪过去，跨门槛不咔哒）
var _last_step := {}       ## 角色 -> 上一步用的第几个素材
var _theirs_pan: AudioEffectPanner
var _theirs_cut: AudioEffectLowPassFilter


func _ready() -> void:
	_make_buses()
	music = MusicPlayer.new()
	scape = Soundscape.new()
	add_child(music)
	add_child(scape)
	work = WorkSound.new()
	work.audio = self
	add_child(work)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if FileAccess.file_exists(MANIFEST) else null
	music.manifest = parsed if parsed is Dictionary else {}
	for i in 10:
		_pool.append(_player("Sfx"))
	for i in 6:
		_steps.append(_player("Steps"))
	_load_settings()
	_apply_volume()
	var host := get_parent()
	if host != null and host.get_script() != null and "modal_body" in host:
		var ob := Observer.new()
		ob.name = "Observer"
		add_child(ob)
		ob.attach(host, self)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# ---------------------------------------------------------------- 总线 ----

func _make_buses() -> void:
	for bus_name in Mix.BUS_DB:  # 总线的音量也照表（原来只有 Ambience 在 set_life 里设了，Music / Sfx 一直是 0）
		AudioServer.set_bus_volume_db(_bus(bus_name, "Master"), float(Mix.BUS_DB[bus_name]))
	# 身边的声音（脚步、手上的活）走 Steps，挂这间屋子的回声；对门那个人的先过 Theirs：偏在那一边，远了发闷
	_room_fx(_bus("Steps", "Sfx"))
	var theirs := _bus("Theirs", "Steps")
	if AudioServer.get_bus_effect_count(theirs) == 0:
		AudioServer.add_bus_effect(theirs, AudioEffectLowPassFilter.new())
		AudioServer.add_bus_effect(theirs, AudioEffectPanner.new())
	_theirs_cut = AudioServer.get_bus_effect(theirs, 0)
	_theirs_pan = AudioServer.get_bus_effect(theirs, 1)
	# 环境里的单发和有位置的声音走 Room（soundscape.gd 往里接），同一间屋子同一种回声
	_room_fx(_bus(Soundscape.ROOM, "Ambience"))
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim: AudioEffect = ClassDB.instantiate("AudioEffectHardLimiter") if ClassDB.class_exists("AudioEffectHardLimiter") else AudioEffectLimiter.new()
		AudioServer.add_bus_effect(0, lim)


func _room_fx(bus: int) -> void:
	if AudioServer.get_bus_effect_count(bus) > 0:
		return
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.5
	rv.damping = 0.6
	rv.hipass = 0.12
	rv.wet = 0.0
	rv.dry = 1.0
	AudioServer.add_bus_effect(bus, rv)
	AudioServer.set_bus_effect_enabled(bus, 0, false)


## 走进哪间屋子就换成哪种回声（声景表的 spaces）：楼道硬、长；澡堂瓷砖亮；家里短而软；室外没有
func _step_space(delta: float, want: Dictionary) -> void:
	var k := 1.0 - exp(-delta * 5.0)
	var wet := lerpf(float(_space.get("wet", 0.0)), float(want.get("wet", 0.0)), k)
	_space["wet"] = wet
	if not want.is_empty():  # 出了门让尾巴带着原来那间屋子的样子散掉
		_space["size"] = lerpf(float(_space.get("size", want.size)), float(want.size), k)
		_space["damp"] = lerpf(float(_space.get("damp", want.damp)), float(want.damp), k)
	for bus_name: String in ["Steps", Soundscape.ROOM]:
		var b := AudioServer.get_bus_index(bus_name)
		var on := wet > 0.012
		if AudioServer.is_bus_effect_enabled(b, 0) != on:
			AudioServer.set_bus_effect_enabled(b, 0, on)
		if on:
			var rv: AudioEffectReverb = AudioServer.get_bus_effect(b, 0)
			rv.wet = wet
			rv.room_size = float(_space.get("size", 0.5))
			rv.damping = float(_space.get("damp", 0.6))


func _bus(bus_name: String, send: String) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, send)
	return i


# ---------------------------------------------------------------- 设置 ----

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) != OK:
		return
	# 以前右上角是一颗三档的按钮（乐 → 响 → 静）：老存档换算成三条音量
	var old := int(cfg.get_value("audio", "level", 0))
	for bus in VOLUME_BUSES:
		var muted: bool = old >= 2 or (old >= 1 and bus == "Music")
		volume[bus] = clampf(float(cfg.get_value("audio", bus.to_lower(), 0.0 if muted else 1.0)), 0.0, 1.0)


## 菜单里拖音量：v 是 0~1。save = 松手了才写盘（拖的时候每帧都写太勤）
func set_volume(bus: String, v: float, save := true) -> void:
	if not volume.has(bus):
		return
	volume[bus] = clampf(v, 0.0, 1.0)
	_apply_volume()
	if save:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS)
		for b in VOLUME_BUSES:
			cfg.set_value("audio", b.to_lower(), volume[b])
		if cfg.has_section_key("audio", "level"):
			cfg.erase_section_key("audio", "level")
		cfg.save(SETTINGS)


## 拖到底就是关掉（静音），不然按耳朵的感觉换成分贝：上半截变化细，下半截一下子小下去
func _user_db(bus: String) -> float:
	return linear_to_db(maxf(float(volume[bus]), 0.001))


func _apply_volume() -> void:
	for bus in VOLUME_BUSES:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		AudioServer.set_bus_mute(i, float(volume[bus]) <= 0.01)
		AudioServer.set_bus_volume_db(i, float(Mix.BUS_DB[bus]) + _user_db(bus) - (6.0 * _focus if bus == "Ambience" else 0.0) - (STILL_DB * _still if bus in ["Ambience", "Music"] else 0.0))


# ---------------------------------------------------------------- 接口 ----

func set_scene(scene: String) -> void:
	music.set_mode(scene)
	scape.active = scene == "life"


## 结局曲放到第几秒；没在放是 -1。一生回放（ui/life_replay.gd）的钟跟着它走
func ending_time() -> float:
	return music.ending_time()


## 结局曲从头再放
func ending_restart() -> void:
	music.restart_ending()


## 河畔里每帧的状态。weather：rain / snow / catkin / leaf / ""（world.weather.kind，屋里的图没有天气）
func set_life(map: Dictionary, my_role: String, me_pos: Vector2, other_pos: Variant, partner_live: bool,
		turn: int, stage: String, season: String, minute: float, school_day: bool, sync: float, focus: bool,
		weather := "", look := "") -> void:
	if not scape.is_setup or not is_same(map, _map):  # 内容热更新后地图会换一份（比如多了茶馆）
		_map = map
		scape.setup(map)
		_scene_of.clear()
		for z in map.zones:
			_scene_of[str(z.id)] = str(z.get("scene", ""))
	_stage = STAGE_FILE.get(stage, "child")
	_step_place(scape.zone_at(me_pos))
	music.set_stage(_stage)
	var near := 0.0
	if other_pos is Vector2:
		near = 1.0 - smoothstep(260.0, 1300.0, me_pos.distance_to(other_pos))
	music.set_mix(my_role, near, partner_live, sync, minute, weather)
	# 声景（街上的叫卖、车、广播）跟着年代走：服务器给了 era.look 用它，不然跟着人生阶段（音乐、脚步还是跟着岁数）
	_look = STAGE_FILE.get(look, _stage) if look != "" else _stage
	scape.update(get_process_delta_time(), me_pos, minute, _look, season, school_day, weather)
	# 弹窗（事件、一天结束）出来的时候，把环境音让一让
	_focus = move_toward(_focus, 1.0 if focus else 0.0, get_process_delta_time() * 2.0)
	_step_still(get_process_delta_time())
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), Mix.BUS_DB.Ambience + _user_db("Ambience") - 6.0 * _focus - STILL_DB * _still)
	_weather = weather
	_here = me_pos
	_step_space(get_process_delta_time(), scape.space_at(me_pos))
	if other_pos is Vector2:
		var dx: float = other_pos.x - me_pos.x
		_theirs_pan.pan = clampf(dx / Soundscape.PAN_WIDTH, -1.0, 1.0) * Soundscape.PAN_MAX
		_theirs_cut.cutoff_hz = clampf(16000.0 * exp(-absf(dx) / 900.0), 900.0, 16000.0)
	# 走到戏台、旱冰场跟前，那儿有现成的音乐：配乐让开。自己手上弹着琴也一样
	music.give_way(maxf(scape.music_near, work.playing))


## 走到有自己的歌的地方：配乐换成它，现场本来的音乐让给它。两个地点之间的空当算还在原来那儿
func _step_place(zone: String) -> void:
	if not _scene_of.has(zone):
		return
	var id := SongBook.place_song(zone, _scene_of[zone])
	scape.muted = SongBook.list[id].place.get("instead_of", []) if id != "" else []
	music.set_place(id, not scape.muted.is_empty())


## 没进河畔里的时候（菜单页）也要每帧调一次，让环境音淡出去
func idle() -> void:
	if scape.is_setup:
		scape.update(get_process_delta_time(), Vector2.ZERO, 720.0, _look, "spring", false)
	music.give_way(0.0)
	_step_space(get_process_delta_time(), {})
	_step_still(get_process_delta_time())
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), Mix.BUS_DB.Ambience + _user_db("Ambience") - STILL_DB * _still)


## 四下里静下来这么多秒（「敲三下」的产房和最后一回，docs/KNOCK.md）：配乐和街上的声音都沉到听不见，到时候自己回来
func still(seconds: float) -> void:
	_still_left = seconds


func _step_still(delta: float) -> void:
	_still_left = maxf(0.0, _still_left - delta)
	var was := _still
	_still = move_toward(_still, 1.0 if _still_left > 0.0 else 0.0, delta * (1.4 if _still_left > 0.0 else 0.4))
	if _still != was:  # 环境声每帧都在别处写，这里只管配乐
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), float(Mix.BUS_DB.Music) + _user_db("Music") - STILL_DB * _still)


func cue(cue_name: String, db := 0.0, pitch := 1.0, bus := "Sfx") -> void:
	var s := _load(cue_name)
	if s == null:
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.bus = bus
	p.stream = s
	p.volume_db = float(Mix.CUE_DB.get(cue_name, -6.0)) + db
	p.pitch_scale = pitch
	p.play()


## 开始做一件事（吃饭、写作业、放鸽子……）。mine=false 是对方在做，轻一点，从 TA 那边来。
## again：还在做，隔一阵又响一声，再轻一点
func act(action_id: String, mine := true, near := 1.0, again := false) -> void:
	var cue_name := act_cue(action_id, _stage)
	var db := -8.0 if again else 0.0
	var pitch := randf_range(0.97, 1.03)
	if mine:
		cue(cue_name, db - 4.0, pitch, "Steps")
	elif near > 0.15:
		cue(cue_name, db - 10.0 + linear_to_db(near), pitch, "Theirs")


## 一个行动在这个阶段（STAGE_FILE 的值）用哪条音效：查 ACT_ALIAS，没写的用自己的名字。
## 单测按这张映射查素材（tests/unit_audio.gd），所以新加行动要么有 sfx/act_<id>.ogg，要么在这里有去处
static func act_cue(action_id: String, stage_file: String) -> String:
	if action_id == "duty":  # 「该干的事」：小时候是上学，长大了是上班
		return "act_school" if stage_file in ["child", "teen"] else "act_stamp"
	return "act_" + str(ACT_ALIAS.get(action_id, action_id))


func sting(kind: String, db := 0.0) -> void:
	music.sting(kind, db)


## 单放一段音乐，正放着的硬切让开（投胎抽到上两等人家放 "rich"）：先静 gap 秒再砸下来。没有这一段返回 false，原来的声音照放
func burst(name: String, gap := 0.3) -> bool:
	return music.burst(name, gap)


## 菜单里换新歌 / 老歌
func reload_songs() -> void:
	music.reload_songs()


func hush(rest_seconds := 6.0) -> void:
	music.hush(rest_seconds)


## 关口揭晓：我那把尺子（ui/reveal.gd）的声音从这里过。音效照放，再按这一下是什么起高光：
##   第一颗算盘珠 → <阶段>_rise（一次揭晓只起一回）；够线 pass → _pass；差一点 miss → _miss；
##   名次章（seal，音高 1.12）→ _top。对方那把尺子仍然走 cue，不起高光
func reveal_cue(cue_name: String, db := 0.0, pitch := 1.0) -> void:
	cue(cue_name, db, pitch)
	var now := Time.get_ticks_msec() / 1000.0
	if now - _reveal_at > REVEAL_GAP:
		_rose = false  # 隔了这么久，是新的一回揭晓了
	_reveal_at = now
	var hl := ""
	match cue_name:
		"bead":
			if not _rose:
				_rose = true
				hl = _stage + "_rise"
		"pass", "miss":
			hl = "%s_%s" % [_stage, cue_name]
		"seal":
			if absf(pitch - TOP_PITCH) < 0.02:
				hl = _stage + "_top"
	# 只有结果（够线 / 差一点 / 名次）真响起来才算接管：走的路没有线时尺子只数珠子、不出结果，
	# 那就还让观察者补上日志里那句乐句，rise 由 end_reveal 收掉
	if hl != "" and music.highlight(hl) and cue_name != "bead":
		_took_over_at = now


## 这一回揭晓没有结果音（走的路没有线）：悬着的 rise 收掉，别断在半空
func end_reveal() -> void:
	music.fade_highlights(["rise"], 0.4)


## 刚才几秒里揭晓的高光有没有真响起来（观察者用：接管了，日志里「关口」那句乐句就不再叠一遍；
## 老素材没有高光文件，就还是那句乐句）
func reveal_active(within := REVEAL_GAP) -> bool:
	return Time.get_ticks_msec() / 1000.0 - _took_over_at < within


## 长大了：stage 是 LifeTime 的阶段名（childhood / teen ...）或者文件名（child / teen ...）都行
func grow(stage: String) -> void:
	var s: String = STAGE_FILE.get(stage, stage)
	_stage = s
	music.grow(s)


## 没有 3D 小人时的脚步：走够一步响一下。moved：这一帧走了多远；gain 0~1：离听的人多近
func step(role: String, pos: Vector2, moved: float, mine: bool, gain := 1.0) -> void:
	_walked[role] = float(_walked.get(role, 0.0)) + moved
	if _walked[role] < float(STRIDE[_stage]):
		return
	_walked[role] = 0.0
	footfall(role, pos, mine, gain)


## 一只脚落地。踩的是什么看声景表的 floors（下雨踩水、下雪踩雪）；五个素材轮着挑，不连着用同一个，
## 音高和轻重再各偏一点点。run：跑着；soft：站住时并过去的那半步
func footfall(role: String, pos: Vector2, mine: bool, gain := 1.0, run := false, soft := false) -> void:
	if gain < 0.08:
		return
	var i := randi() % (STEP_TAKES - 1)
	if i >= int(_last_step.get(role, STEP_TAKES)):
		i += 1
	_last_step[role] = i
	var s := _load("step_%s_%d" % [scape.floor_at(pos, _weather), i])
	if s == null:
		return
	var p := _steps[_step_i]
	_step_i = (_step_i + 1) % _steps.size()
	p.bus = "Steps" if mine else "Theirs"
	p.stream = s
	p.volume_db = (-9.0 if mine else -13.0) + linear_to_db(gain) + (2.5 if run else 0.0) - (7.0 if soft else 0.0) + randf_range(-1.2, 1.2)
	p.pitch_scale = float(STEP_PITCH[_stage]) * randf_range(0.94, 1.06) * (1.04 if run else 1.0)
	p.play()


func _load(cue_name: String) -> AudioStream:
	if _cache.has(cue_name):
		return _cache[cue_name]
	var path := SFX_DIR + cue_name + ".ogg"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_cache[cue_name] = s
	return s
