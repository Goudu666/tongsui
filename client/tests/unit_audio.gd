extends SceneTree
## 声音的单测（不需要服务器，也不需要声卡）：
##   - 清单里的文件都在，能被引擎当成音频读进来
##   - 每个人生阶段的八条分轨（bed qing mei he qing_b mei_b morn eve）一样长（差一个采样都会越放越错位）
##   - 关口揭晓和长大的高光文件都在
##   - 声景表引用的声音和地点都存在，五个阶段的密度都填了
##   - 地点权重：站在里面是 1，走远了归 0
##   - 配乐播放器：一段放完会歇，换阶段不报错；时段 / 天气的混音往对的方向走；A / B 曲轮着放；
##     高光压低配乐、rise 被 pass 淡掉、top 从 pass 接上；长大时这一段收掉、放完从新阶段开始
##   - 新歌（song_book.gd）：歌单里的文件都在、分轨等长、段落在曲子里；没有的年纪退回老的；
##     入夜撤鼓换 night；过线和长大以后从副歌头上进来；菜单里换一下马上换过来；rich 硬切投胎的曲子、放完再回来
##   - 导演：揭晓一回只起一回 rise；观察者：揭晓接管了就不再叠「关口」乐句，阶段往后走才算长大
##   - 观察者依赖的主场景属性、联机信号、按钮字样都还在
## 跑法：godot --headless --path client -s res://tests/unit_audio.gd

const Soundscape := preload("res://scripts/audio/soundscape.gd")
const SHOPS: Dictionary = preload("res://scripts/world3d/ownshop3d.gd").SKIN      ## 自己的店有哪几种
const MusicPlayer := preload("res://scripts/audio/music_player.gd")
const Director := preload("res://scripts/audio/audio_director.gd")
const SongBook := preload("res://scripts/ui/song_book.gd")
const Observer := preload("res://scripts/audio/main_observer.gd")

var _failures := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)  # 等场景树转起来，播放器才能真的 play


func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/manifest.json"))
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/soundscape.json"))

	# 文件
	var count := 0
	for rel in manifest.files:
		var s: Variant = load("res://audio/" + rel)
		_ok(s is AudioStream, "读不进来：" + rel)
		if s is AudioStream:
			_ok(absf(s.get_length() - float(manifest.files[rel].seconds)) < 0.05, "长度对不上：" + rel)
			count += 1
	print("[audio] %d 个声音文件" % count)

	# 分轨等长
	for stage in ["child", "teen", "young", "middle", "old"]:
		_ok(manifest.stages.has(stage), "清单里没有阶段 " + stage)
		var listed: Variant = manifest.stages.get(stage, {}).get("stems")
		_ok(listed is Array, "清单里 %s 没写 stems（分轨的名字）" % stage)
		var lens := []
		for stem in MusicPlayer.STEMS:
			_ok(listed is Array and stem in listed, "清单里 %s 的 stems 少了 %s" % [stage, stem])
			var rel := "music/%s_%s.ogg" % [stage, stem]
			_ok(manifest.files.has(rel), "缺分轨 " + rel)
			if manifest.files.has(rel):
				lens.append(float(manifest.files[rel].seconds))
				_ok(bool(manifest.files[rel].get("loop", false)), "分轨要标成循环：" + rel)
		if not lens.is_empty():
			_ok(lens.max() - lens.min() < 0.0005, "%s 的分轨不一样长：%s" % [stage, lens])
			_ok(absf(float(lens[0]) - float(manifest.stages.get(stage, {}).get("seconds", 0.0))) < 0.01, "%s 的分轨和 stages.seconds 对不上" % stage)
		# 关口揭晓的高光（数分时 rise、够线 pass、名次 top、差一点 miss）
		for kind in ["rise", "pass", "top", "miss"]:
			var rel := "music/%s_%s.ogg" % [stage, kind]
			_ok(manifest.files.has(rel), "缺揭晓的高光 " + rel)
			_ok(not bool(manifest.files.get(rel, {}).get("loop", false)), "高光不该循环：" + rel)
		if stage != "child":
			_ok(manifest.files.has("music/grow_%s.ogg" % stage), "缺长大的高光 grow_" + stage)
		for kind in ["call_qing", "call_mei", "resonance", "mismatch"]:
			_ok(manifest.files.has("music/%s_%s.ogg" % [stage, kind]), "缺默契乐句 %s_%s" % [stage, kind])
	for stage in Director.STAGE_FILE.values():
		_ok(manifest.stages.has(stage), "STAGE_FILE 指向不存在的阶段 " + stage)

	# 声景表
	var zone_ids := ["in", "out"]
	for z in content.map.zones:
		zone_ids.append(str(z.id))
	for z in table.indoor:
		_ok(z in zone_ids, "indoor 里的地点不存在：" + str(z))
	for cfg in table.beds:
		_ok(manifest.files.has("amb/%s.ogg" % cfg.file), "声景表引用了不存在的循环：" + str(cfg.file))
		_ok(bool(manifest.files.get("amb/%s.ogg" % cfg.file, {}).get("loop", false)), "不是循环素材：" + str(cfg.file))
		_check_cfg(cfg, zone_ids)
	for cfg in table.shots:
		for f in cfg.files:
			_ok(manifest.files.has("amb/%s.ogg" % f), "声景表引用了不存在的单发声：" + str(f))
		_ok(cfg.has("every") or cfg.has("at"), "单发声要有 every 或 at：" + str(cfg.files))
		_check_cfg(cfg, zone_ids)

	_check_places(table, manifest, content.map)

	# 行动音：地图上的每个行动，在每个阶段都落在一条真有的声音上（按导演的映射查：duty 分上学 / 上班，没有自己声音的借一条近的）
	for a in content.map.actions:
		for stage in Director.STAGE_FILE.values():
			var cue_name: String = Director.act_cue(str(a.id), stage)
			_ok(manifest.files.has("sfx/%s.ogg" % cue_name), "行动没有声音：%s（%s 阶段落在 %s）" % [a.id, stage, cue_name])
	for from in Director.ACT_ALIAS:
		_ok(manifest.files.has("sfx/act_%s.ogg" % Director.ACT_ALIAS[from]), "ACT_ALIAS 把 %s 指到了不存在的声音" % from)
		_ok(not manifest.files.has("sfx/act_%s.ogg" % from), "%s 有自己的声音，不该再借别的" % from)

	# 观察者的依赖：它读的属性、听的信号、认的按钮字样都还在。
	# 观察者对不上就不出声、不报错，所以改名要在这里变成红的，不能等人发现游戏哑了一块
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var net_src := FileAccess.get_file_as_string("res://scripts/net/lifeline_client.gd")
	var world_src := FileAccess.get_file_as_string("res://scripts/world/world_view.gd")
	var weather_src := FileAccess.get_file_as_string("res://scripts/world/weather.gd")
	var handlers := (Observer as Script).get_script_method_list().map(func(m): return m.name)
	for prop in Observer.WORLD_READS:
		_ok(_declares(world_src, "var", prop), "world_view.gd 里没有属性 %s 了（见 main_observer.gd 的 WORLD_READS）" % prop)
	var stage3d_src := FileAccess.get_file_as_string("res://scripts/world3d/stage3d.gd")
	for prop in Observer.STAGE3D_READS:
		_ok(_declares(stage3d_src, "var", prop), "stage3d.gd 里没有属性 %s 了（见 main_observer.gd 的 STAGE3D_READS）" % prop)
	_ok(stage3d_src.contains("\nfunc active("), "stage3d.gd 里没有 active() 了：脚步要靠它知道有没有 3D 小人")
	var motion_src := FileAccess.get_file_as_string("res://scripts/world3d/motion3d.gd")
	for prop in Observer.FIGURE_READS:
		_ok(_declares(motion_src, "var", prop), "motion3d.gd 里没有属性 %s 了（见 main_observer.gd 的 FIGURE_READS）" % prop)
	for prop in Observer.WEATHER_READS:
		_ok(_declares(weather_src, "var", prop), "weather.gd 里没有属性 %s 了（见 main_observer.gd 的 WEATHER_READS）" % prop)
	for st in Observer.STAGE_ORDER:
		_ok(Director.STAGE_FILE.has(st), "STAGE_ORDER 里的阶段 %s 不在导演的 STAGE_FILE 里" % st)
	for prop in Observer.READS:
		_ok(_declares(main_src, "var", prop), "main.gd 里没有属性 %s 了（见 main_observer.gd 的 READS）" % prop)
	var replay_src := FileAccess.get_file_as_string("res://scripts/ui/life_replay.gd")
	for prop in Observer.REPLAY_PROPS:
		_ok(_declares(replay_src, "var", prop), "life_replay.gd 里没有属性 %s 了（见 main_observer.gd 的 REPLAY_PROPS）" % prop)
	for sig in Observer.SIGNALS:
		_ok(_declares(net_src, "signal", sig), "lifeline_client.gd 里没有信号 %s 了（见 main_observer.gd 的 SIGNALS）" % sig)
		_ok(handlers.has("_on_" + sig), "main_observer.gd 少了 _on_%s" % sig)
	# 页面一块块从 main.gd 搬进了 ui/ 下的帮手（lobby_pages.gd、roll_page.gd……）：页面名和按钮上的字在 main.gd 和 ui/ 里一起找
	var ui_src := main_src
	for f in DirAccess.get_files_at("res://scripts/ui"):
		if f.ends_with(".gd"):
			ui_src += FileAccess.get_file_as_string("res://scripts/ui".path_join(f))
	for page in Observer.PAGE_SCENE:
		_ok(ui_src.contains("\"%s\"" % page), "main.gd 和 ui/ 里没有叫 %s 的页面了（见 main_observer.gd 的 PAGE_SCENE）" % page)
	for pair in Observer.TEXT_KINDS:
		_ok(ui_src.contains(pair[0]), "main.gd 和 ui/ 里没有带「%s」的按钮了（见 main_observer.gd 的 TEXT_KINDS）" % pair[0])

	# 地点权重
	var scape := Soundscape.new()
	root.add_child(scape)
	scape.setup(content.map)
	var river: Variant = null
	for z in content.map.zones:
		if z.id == "river":
			river = Rect2(z.rect[0], z.rect[1], z.rect[2], z.rect[3])
	var w: Dictionary = scape.zone_weights(river.get_center(), 420.0)
	_ok(is_equal_approx(w.river, 1.0) and is_equal_approx(w.out, 1.0), "站在河边，河的分量应该是 1")
	w = scape.zone_weights(river.position - Vector2(2000, 0), 420.0)
	_ok(is_zero_approx(w.river), "离河两千像素，河的分量应该是 0")
	_ok(scape.is_indoor(Vector2(740, 470)) and not scape.is_indoor(river.get_center()), "楼道是室内，河边是室外")
	_ok(is_equal_approx(Soundscape._hours({"hours": [[390, 610]]}, 500.0), 1.0), "时段里面应该是 1")
	_ok(is_zero_approx(Soundscape._hours({"hours": [[390, 610]]}, 700.0)), "时段外面应该是 0")
	# 14 张图的新增铺底声：各自站在对应地点时权重应大于 0
	var zone_centers := {}
	for z: Variant in content.map.zones:
		var zd: Dictionary = z
		zone_centers[str(zd.id)] = Rect2(zd.rect[0], zd.rect[1], zd.rect[2], zd.rect[3]).get_center()
	var bed_checks: Array = [
		["sea_surf", "sand"],
		["creek_babble", "creek"],
		["field_breeze", "cornfield"],
		["lake_lap", "lake_path"],
		["ward_hush", "ward"],
		["station_hum", "station"],
	]
	scape._weather = ""
	for pair: Variant in bed_checks:
		var p: Array = pair
		var bed_name: String = str(p[0])
		var zid: String = str(p[1])
		_ok(zone_centers.has(zid), "缺少测试地点：" + zid)
		if not zone_centers.has(zid):
			continue
		var found := false
		var bw := 0.0
		scape._zw.clear()
		for cfg: Variant in table.beds:
			var c: Dictionary = cfg
			if str(c.get("file", "")) == bed_name:
				found = true
				bw = maxf(bw, scape._weight(c, zone_centers[zid], 500.0, 0, "summer"))
		_ok(found and bw > 0.0, "新铺底声 %s 在 %s 的权重应该大于 0（实测 %.3f）" % [bed_name, zid, bw])
	# 离城远的地方听不见城里：车流、汽车喇叭、学校的铃传不到长城和草原，风和虫声还在
	for zid: String in ["wall_high", "snow_yard", "sand", "step_ovoo", "li_pier", "du_slope", "be_meadow"]:
		_ok(zone_centers.has(zid), "缺少测试地点：" + zid)
		for cfg: Dictionary in table.beds + table.shots:
			var f := str(cfg.get("file", (cfg.get("files", [""]) as Array)[0]))
			scape._zw.clear()
			if f in ["traffic", "horn_car", "school_bell", "beeper"]:
				_ok(is_zero_approx(scape._weight(cfg, zone_centers.get(zid, Vector2.ZERO), 560.0, 2, "summer")), "%s 不该听见 %s" % [zid, f])
			elif f == "air_day":
				_ok(scape._weight(cfg, zone_centers.get(zid, Vector2.ZERO), 560.0, 2, "summer") > 0.3, "%s 白天该有风声" % zid)
	# 自己的店：开的是哪一种，那间铺子里就是哪一种的声音；没开、搭在 TA 那边的不响
	for kind: String in SHOPS:
		if kind == "":
			continue
		scape.keep_shops({"qing": {"shop": {"k": kind}}, "mei": {"shop": {"k": kind, "ta": true}}})
		var in_mine := 0
		for cfg: Dictionary in table.beds + table.shots:
			for zid: String in ["own_left", "own_right"]:
				scape._zw.clear()
				var loud: float = scape._weight(cfg, zone_centers[zid], 700.0, 2, "summer") if cfg.zones.keys().any(func(k: String) -> bool: return k.begins_with("shop_")) else 0.0
				if zid == "own_left" and loud > 0.2:
					in_mine += 1
				_ok(zid == "own_left" or loud < 0.01, "TA 守着青的店，右边那间是空的，不该有 %s 的声音" % kind)
		_ok(in_mine >= 2, "%s 开着门，店里一点自己的声音都没有" % kind)
	scape.keep_shops({})
	_ok(scape.shops.is_empty(), "关了门，声音该停")
	scape._zw.clear()
	_check_lanes(scape)
	# 跑一整天：各种地点、各个阶段，不能报错
	scape.active = true
	for stage in Soundscape.STAGES:
		var minute := 390.0
		while minute < 1320.0:
			scape.update(0.25, Vector2(randf() * 2400.0, randf() * 1600.0), minute, stage, ["spring", "summer", "autumn", "winter"][int(minute) % 4], true)
			minute += 7.0

	# 配乐播放器。先量老的那套（没有新歌的时候、菜单里选了老歌的时候放的就是它），新歌在 _check_songs
	SongBook.load_list()
	SongBook.on = false
	var music := MusicPlayer.new()
	music.manifest = manifest
	root.add_child(music)
	music.set_mode("title")
	music._process(0.1)
	music.set_mode("life")
	music.set_stage("child")
	music.set_mix("qing", 1.0, true, 40.0, 500.0)
	for i in 40:
		music._process(0.1)
	_ok(music.is_playing_piece(), "进了河畔里几秒之后应该开始放一段")
	_ok(music._target.mei > -1.0 and music._target.he > -6.0, "两人同框、默契 40：梅的旋律和「合」都应该出来")
	music.set_mix("qing", 0.0, true, 40.0, 500.0)
	_ok(music._target.mei < -12.0 and music._target.he < -40.0, "两人离得远：梅的旋律退到背景，「合」听不见")
	music.set_mix("qing", 1.0, true, 40.0, 1290.0)
	_ok(music._target.bed <= -59.0, "夜里伴奏撤掉，只剩两个人的旋律")
	music.sting("resonance")
	music.set_stage("old")
	for i in 700:
		music._process(0.1)
	_ok(music.stage == "old", "这一段放完之后应该换成老年的编曲")
	music.set_mode("ending")
	for i in 30:
		music._process(0.1)
	_ok(not music.is_playing_piece(), "到了结局，分轨应该停下")
	music.queue_free()

	_check_mix(manifest)
	_check_rotation(manifest)
	_check_highlight(manifest)
	_check_grow(manifest)
	_check_director()
	_check_observer()
	_check_feet()
	_check_give_way(manifest)
	_check_song_list()
	_check_songs(manifest)
	_check_two_songs(manifest)

	print("%s unit_audio.gd：%d 个声音文件、声景表、配乐播放器" % ["✓" if _failures == 0 else "✗", count])
	quit(1 if _failures > 0 else 0)


## 时段 / 天气：目标音量往对的方向走。只看 _target（每条分轨的目标 dB），不用声卡
func _check_mix(manifest: Dictionary) -> void:
	var m := MusicPlayer.new()
	m.manifest = manifest
	root.add_child(m)
	var at := func(minute: float, weather: String) -> Dictionary:
		m.set_mix("qing", 0.5, true, 40.0, minute, weather)
		return m._target.duplicate()
	var dawn: Dictionary = at.call(420.0, "")       # 早上 7 点
	var day: Dictionary = at.call(600.0, "")        # 上午 10 点
	var dusk: Dictionary = at.call(1020.0, "")      # 傍晚 5 点
	var night: Dictionary = at.call(1260.0, "")     # 晚上 9 点
	_ok(dawn.morn > night.morn + 20.0, "早上 morn 应该比晚上响：%.1f / %.1f" % [dawn.morn, night.morn])
	_ok(dawn.morn > -3.0 and dawn.bed < day.bed - 2.0, "早上 morn 浮着、bed 轻：morn %.1f bed %.1f（白天 %.1f）" % [dawn.morn, dawn.bed, day.bed])
	_ok(day.morn < -20.0 and day.eve < -20.0, "上午两层都退下去：morn %.1f eve %.1f" % [day.morn, day.eve])
	_ok(dusk.eve > day.eve + 15.0 and dusk.bed < day.bed - 3.0, "傍晚 eve 进、bed 退：eve %.1f bed %.1f" % [dusk.eve, dusk.bed])
	_ok(night.bed <= MusicPlayer.SILENT + 1.0 and night.eve > -1.0, "晚上 bed 静、eve 托着：bed %.1f eve %.1f" % [night.bed, night.eve])
	_ok(night.qing > -3.0, "晚上自己的旋律还在：%.1f" % night.qing)
	var rain_dawn: Dictionary = at.call(420.0, "rain")
	var rain_day: Dictionary = at.call(600.0, "rain")
	_ok(rain_day.eve > day.eve + 15.0, "下雨 eve 上去：%.1f → %.1f" % [day.eve, rain_day.eve])
	_ok(rain_dawn.morn < dawn.morn - 20.0, "下雨 morn 下来：%.1f → %.1f" % [dawn.morn, rain_dawn.morn])
	_ok(rain_day.bed < day.bed, "下雨 bed 让一点")
	var snow_day: Dictionary = at.call(600.0, "snow")
	_ok(snow_day.morn > day.morn + 15.0 and snow_day.bed < day.bed - 2.0, "下雪 morn 上、bed 退：morn %.1f bed %.1f" % [snow_day.morn, snow_day.bed])
	# 天气不碰两条旋律的远近
	_ok(is_equal_approx(rain_day.mei, day.mei) and is_equal_approx(snow_day.he, day.he), "天气不该改两条旋律和「合」")

	# Music 总线：下雨挂上低通和混响，慢慢变；天晴了关掉。效果器只建一次
	if AudioServer.get_bus_index(MusicPlayer.BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, MusicPlayer.BUS)
	var bus := AudioServer.get_bus_index(MusicPlayer.BUS)
	m._setup_fx()
	var n_fx := AudioServer.get_bus_effect_count(bus)
	_ok(m._lpf != null and m._rev != null, "Music 总线上应该挂了低通和混响")
	m.set_mix("qing", 0.5, true, 40.0, 600.0, "rain")
	m._step_fx(0.5)
	_ok(m._lpf.cutoff_hz > 8000.0, "低通不该一下子掉下来（要慢慢挪）：%.0f Hz" % m._lpf.cutoff_hz)
	for i in 120:
		m._step_fx(0.1)
	_ok(m._lpf.cutoff_hz < 4000.0 and AudioServer.is_bus_effect_enabled(bus, m._lpf_i), "下雨十几秒后低通应该落到 4 kHz 以下：%.0f" % m._lpf.cutoff_hz)
	_ok(m._rev.wet > 0.1 and AudioServer.is_bus_effect_enabled(bus, m._rev_i), "下雨混响多一点：wet %.2f" % m._rev.wet)
	m.set_mix("qing", 0.5, true, 40.0, 600.0, "")
	for i in 200:
		m._step_fx(0.1)
	_ok(not AudioServer.is_bus_effect_enabled(bus, m._lpf_i) and not AudioServer.is_bus_effect_enabled(bus, m._rev_i), "天晴了低通和混响都关掉")
	# 下着雨离开河畔里（走完一生进结局）：低通和混响拨回去
	m.set_mode("life")
	m.set_mix("qing", 0.5, true, 40.0, 600.0, "rain")
	for i in 60:
		m._step_fx(0.1)
	m.set_mode("ending")
	_ok(is_equal_approx(m._cut_target, 20000.0) and is_equal_approx(m._wet_target, 0.0), "离开河畔里低通和混响的目标要拨回去")
	for i in 200:
		m._step_fx(0.1)
	_ok(not AudioServer.is_bus_effect_enabled(bus, m._lpf_i) and not AudioServer.is_bus_effect_enabled(bus, m._rev_i), "结局那首不该带着雨天的低通")
	var m2 := MusicPlayer.new()
	root.add_child(m2)
	_ok(AudioServer.get_bus_effect_count(bus) == n_fx and m2._lpf == m._lpf, "再建一个播放器不该重复挂效果器")
	m.queue_free()
	m2.queue_free()


## A / B 曲轮着放，第五段只放伴奏
func _check_rotation(manifest: Dictionary) -> void:
	var m := MusicPlayer.new()
	m.manifest = manifest
	m.rest_range = Vector2(0.2, 0.3)
	root.add_child(m)
	m.set_mode("life")
	m.set_stage("child")
	m.set_mix("qing", 1.0, true, 40.0, 600.0)
	_ok(m._names.size() == MusicPlayer.STEMS.size(), "童年应该八条分轨都进了同步流：%s" % [m._names])
	var seen := []
	var was := false
	var checked := {}
	for i in 3000:
		m._process(0.1)
		if m.is_playing_piece() and not was:
			seen.append(m.variant())
		was = m.is_playing_piece()
		if was and not checked.has(m.variant()):
			checked[m.variant()] = true
			match m.variant():
				"a":
					_ok(m._stem_db("qing") == m._target.qing and m._stem_db("qing_b") <= MusicPlayer.SILENT, "A 曲：qing 响、qing_b 不响")
				"b":
					_ok(m._stem_db("mei_b") == m._target.mei and m._stem_db("mei") <= MusicPlayer.SILENT, "B 曲：mei_b 响、mei 不响")
				"bed":
					for k in ["qing", "mei", "qing_b", "mei_b"]:
						_ok(m._stem_db(k) <= MusicPlayer.SILENT, "只放伴奏那一段 %s 不该响" % k)
					_ok(m._stem_db("bed") == m._target.bed, "只放伴奏那一段 bed 照常")
		if seen.size() >= 6:
			break
	_ok(seen.slice(0, 6) == ["a", "b", "a", "b", "bed", "a"], "一段一段应该是 A B A B 伴奏 A：%s" % [seen])
	m.queue_free()


## 高光：压低配乐、rise 被 pass 淡掉、top 从 pass 接上、放完压低收回来
func _check_highlight(manifest: Dictionary) -> void:
	var m := MusicPlayer.new()
	m.manifest = manifest
	root.add_child(m)
	m.set_mode("life")
	m.set_stage("young")
	for i in 40:
		m._process(0.1)
	_ok(m.is_playing_piece(), "高光之前先放着一段")
	_ok(m.highlight("young_rise"), "young_rise 应该放得出来")
	m._process(0.05)
	_ok(m.highlight_playing("rise"), "rise 在响")
	for i in 10:
		m._process(0.05)
	_ok(m._duck_db < -11.0 and m._stems.volume_db < -11.0, "揭晓的高光响着，配乐压 12 dB：%.1f" % m._duck_db)
	_ok(m.highlight("young_pass"), "young_pass 应该放得出来")
	for i in 3:
		m._process(0.05)
	_ok(not m.highlight_playing("rise") and m.highlight_playing("pass"), "pass 来了 rise 0.12 秒内淡掉")
	var rise_on := false
	for h in m._hl:
		rise_on = rise_on or (h.kind == "rise" and h.p.playing)
	_ok(not rise_on, "rise 淡完了就停")
	m.highlight("young_top")
	for i in 3:
		m._process(0.05)
	_ok(m.highlight_playing("top") and not m.highlight_playing("pass"), "名次章来了：top 接上，pass 让开")
	for h in m._hl:  # 当作都放完了
		h.p.stop()
	for i in 30:
		m._process(0.1)
	_ok(m._duck_db > -0.5, "高光放完，配乐回来：%.1f" % m._duck_db)
	_ok(not m.highlight("young_nope"), "没有的高光不出声、不报错")
	m.queue_free()


## 长大：这一段收掉，长大那段放完，新阶段从头起（A 曲）
func _check_grow(manifest: Dictionary) -> void:
	var m := MusicPlayer.new()
	m.manifest = manifest
	root.add_child(m)
	m.set_mode("life")
	m.set_stage("child")
	for i in 40:
		m._process(0.1)
	_ok(m.is_playing_piece() and m.stage == "child", "长大之前童年在放")
	var grow_len := float(manifest.files.get("music/grow_teen.ogg", {}).get("seconds", 0.0))
	m.grow("teen")
	for i in 20:
		m._process(0.1)
	_ok(not m.is_playing_piece(), "长大：童年这一段两秒内收掉")
	var t := 2.0
	while t < grow_len - 0.5:
		m._process(0.1)
		t += 0.1
		_ok(not m.is_playing_piece(), "长大那段放完之前不起新的一段（%.1f 秒）" % t)
		if m.is_playing_piece():
			break
	for i in 10:
		m._process(0.1)
	_ok(m.is_playing_piece() and m.stage == "teen" and m.variant() == "a", "长大放完，少年的第一段（A 曲）接着起：%s %s" % [m.stage, m.variant()])
	# 长大的时候正赶上关口（hush 30 秒）：长大那段放完也不起新的一段
	m.grow("young")
	m.hush(30.0)
	for i in 120:
		m._process(0.1)
	_ok(not m.is_playing_piece(), "长大撞上关口：关口的静不能被长大吃掉")
	# 几秒里长大两回：旧的那段让开，不叠着响
	m.grow("middle")
	m.grow("old")
	m._process(0.3)
	var grows := 0
	for h in m._hl:
		grows += 1 if h.kind == "grow" and h.busy() and h.to > MusicPlayer.SILENT + 1.0 else 0
	_ok(grows == 1, "连着长大两回只留新的一段：%d" % grows)
	m.set_mode("title")
	m._process(0.5)
	_ok(not m.highlight_playing() and m._hl.all(func(h): return not h.busy() or h.to <= MusicPlayer.SILENT + 1.0), "离开河畔里，高光跟着收掉")
	m.queue_free()


## 歌单和文件对得上（还没有新歌的时候是空的，也算过）
func _check_song_list() -> void:
	SongBook.load_list()
	for id in SongBook.list:
		var s: Dictionary = SongBook.list[id]
		var files: Array = s.stems.map(func(k): return "%s_%s" % [id, k]) if not s.stems.is_empty() else [id]
		for k in s.stems:
			_ok(k in MusicPlayer.SONG_STEMS, "新歌 %s 的分轨叫 %s，播放器不认得" % [id, k])
		for f in files:
			var a: Variant = load("%s%s.ogg" % [SongBook.DIR, f])
			_ok(a is AudioStream and absf(a.get_length() - float(s.seconds)) < 0.0005, "新歌 %s 缺了，或者长度和歌单对不上" % f)
		if s.has("age"):
			_ok(s.age in Director.STAGE_FILE.values() and SongBook.list.has(s.age), "新歌 %s 说是 %s 的第二首，没有那个年纪" % [id, s.age])
		if id in Director.STAGE_FILE.values() or s.has("age"):
			_ok(SongBook.section_at(s, "chorus") > 0.0, "新歌 %s 没写副歌从哪儿起" % id)
	for f in SongBook.shorts:
		_ok(load("%s%s.ogg" % [SongBook.DIR, f]) is AudioStream, "新歌里短的 %s 缺了" % f)
	# 安装包里不带老的那套（export_presets.cfg），所以老的有的，新歌一首都不能少
	for file in DirAccess.get_files_at(MusicPlayer.DIR):
		var old := file.get_basename()
		if file.get_extension() != "ogg" or SongBook.shorts.has(old):
			continue
		_ok(SongBook.list.has(old.get_slice("_", 0)), "老的那套有 %s，新歌里没有：装到手机上这儿就没声音了" % old)


## 新歌怎么放。拿老素材冒充一首（塞进播放器的缓存里），不管新歌写没写好都能测
func _check_songs(manifest: Dictionary) -> void:
	var keep := [SongBook.list, SongBook.shorts, SongBook.on]
	var seconds := float(manifest.stages.young.seconds)
	SongBook.on = true
	SongBook.shorts = {}
	SongBook.list = {"young": {"seconds": seconds, "bpm": 100.0, "beats": 4, "bars": 16, "stems": ["drums", "base", "qing", "mei", "night"],
		"sections": [{"name": "intro", "bar": 0}, {"name": "chorus", "bar": 8}]}}
	var m := MusicPlayer.new()
	m.manifest = manifest
	root.add_child(m)
	for k in SongBook.list.young.stems:
		m._cache["songs/young_" + k] = m._load("young_" + ("bed" if k in ["drums", "base", "night"] else k), true)
	m.set_mode("life")
	m.set_stage("child")
	_ok(m._song.is_empty() and "bed" in m._names, "童年还没有新歌：放老的那套")
	m.set_stage("young")
	_ok(not m._song.is_empty() and "drums" in m._names and not "bed" in m._names, "青年有新歌：放新的")
	m.set_mix("qing", 1.0, true, 40.0, 600.0)
	_ok(m._target.drums > -3.0 and m._target.night < -20.0, "白天鼓在、night 不响：%.1f / %.1f" % [m._target.drums, m._target.night])
	m.set_mix("qing", 1.0, true, 40.0, 1260.0)
	_ok(m._target.drums <= MusicPlayer.SILENT + 1.0 and m._target.night > -1.0, "入夜撤鼓，night 顶上：%.1f / %.1f" % [m._target.drums, m._target.night])
	m.set_mix("qing", 1.0, true, 40.0, 600.0, "rain")
	_ok(m._target.drums < -5.0 and m._target.night > -3.0 and m._target.base > -3.0, "下雨鼓退一半，和弦还在")
	m.set_mix("qing", 1.0, true, 40.0, 600.0)
	for i in 40:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._t < 5.0, "从头放起")
	m._variant = "soft"
	_ok(m._stem_db("drums") <= MusicPlayer.SILENT and m._stem_db("qing") > -3.0 and m._stem_db("night") > -5.0, "不带鼓的那种放法：鼓撤掉，主旋律还在")
	m._variant = "bed"
	_ok(m._stem_db("drums") > -3.0 and m._stem_db("qing") <= MusicPlayer.SILENT, "不带主旋律的那种放法")
	m._variant = "a"

	# 过线：收干净，高光放开的时候从副歌头上进来
	m.highlight("young_pass")
	var left := float(manifest.files["music/young_pass.ogg"].seconds) - MusicPlayer.HL_RELEASE
	m._process(0.1)
	for i in int(left * 10.0) - 3:
		m._process(0.1)
	_ok(not m.is_playing_piece(), "过线：副歌进来之前先收干净")
	for i in 5:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._t >= 19.2 and m._t < 20.0 and m.variant() == "a", "过线：从副歌头上（第 8 小节，19.2 秒）进来：%.2f" % m._t)

	# 菜单里换成老的：这一段收掉，马上起老的那套；再换回来
	SongBook.on = false
	m.reload_songs()
	for i in 25:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._song.is_empty() and "bed" in m._names, "换成老歌，两秒半里换过来")
	SongBook.on = true
	m.reload_songs()
	for i in 25:
		m._process(0.1)
	_ok(m.is_playing_piece() and not m._song.is_empty(), "换回新歌也一样")

	# 长大：长大那段放完，从新阶段的副歌进来
	m._apply_stage("teen")
	m._state = MusicPlayer.REST
	m._stems.stop()
	m.grow("young")
	for i in int(float(manifest.files["music/grow_young.ogg"].seconds) * 10.0) + 3:
		m._process(0.1)
	_ok(m.is_playing_piece() and m.stage == "young" and m._t >= 19.2, "长大：从副歌头上进来：%s %.2f" % [m.stage, m._t])

	# 地方的歌：到了旱冰场换成它，走了换回来；写明地点的比写整张图的优先
	SongBook.list["wave"] = {"seconds": seconds, "bpm": 100.0, "beats": 4, "bars": 16, "stems": ["drums", "base"], "place": {"zones": ["rink"], "instead_of": ["mus_disco"]}}
	SongBook.list["film"] = {"stems": [], "place": {"scenes": ["cinema"]}}
	_ok(SongBook.place_song("rink", "cinema") == "wave" and SongBook.place_song("cinema_door", "cinema") == "film" and SongBook.place_song("river", "river") == "", "哪个地方放哪首")
	for k in ["drums", "base"]:
		m._cache["songs/wave_" + k] = m._load("teen_bed", true)
	m.set_place("wave", true)
	for i in 35:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._names == ["drums", "base"] and m._t < 2.0, "到了旱冰场，三秒半里换成那儿的歌，从头放：%s %.1f" % [m._names, m._t])
	m._apply_stage("young")
	m._state = MusicPlayer.REST
	m.highlight("young_pass")
	for i in int(left * 10.0) + 3:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._t < 2.0, "这首没写副歌：过线以后从头进")
	m.set_place("")
	for i in 35:
		m._process(0.1)
	_ok(m.is_playing_piece() and "qing" in m._names, "走了换回青年那首")
	# 没顶掉现场音乐的（家、海边）：放一遍就换回本年纪的，八分钟里再来不打断
	SongBook.list["yard"] = {"seconds": seconds, "bpm": 100.0, "beats": 4, "bars": 16, "stems": ["drums", "base"], "place": {"scenes": ["yard"]}}
	for k in ["drums", "base"]:
		m._cache["songs/yard_" + k] = m._load("teen_bed", true)
	var was: String = m._place_now
	m.set_place("yard")
	for i in 50:
		m._process(0.1)
	m.set_place("")
	for i in 100:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._place_now == was and m._piece_target > MusicPlayer.SILENT, "只在大杂院待了五秒：正放着的不打断")
	m.set_place("yard")
	for i in int(MusicPlayer.PLACE_IN * 10.0) + 35:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._place_now == "yard", "头一回进大杂院，待住了：放那儿的歌")
	m._t = m._len
	m._process(0.1)
	m._rest = 0.1
	for i in 5:
		m._process(0.1)
	_ok(m.is_playing_piece() and m._place_now == "" and "qing" in m._names, "放过一遍，人还在院里，下一段是青年那首")
	m.set_place("")
	m.set_place("yard")
	m._process(0.1)
	_ok(m.is_playing_piece() and m._piece_target > MusicPlayer.SILENT, "刚放过又回来：正放着的不打断")
	m.set_place("")
	for i in int(MusicPlayer.PLACE_OUT * 10.0) + 1:
		m._process(0.1)
	m._clock += MusicPlayer.PLACE_AGAIN
	m.set_place("yard")
	for i in int(MusicPlayer.PLACE_IN * 10.0) + 35:
		m._process(0.1)
	_ok(m._place_now == "yard", "隔久了再来，又放那儿的歌")
	m.set_place("")
	SongBook.on = false
	_ok(SongBook.place_song("rink", "cinema") == "", "选了老歌，地方的歌也不放")
	SongBook.on = true
	var d := Director.new()
	root.add_child(d)
	d._scene_of = {"rink": "cinema", "river": "river"}
	d._step_place("rink")
	_ok(d.music._place == "wave" and d.scape.muted == ["mus_disco"], "导演：到了旱冰场，现场的迪斯科让给新歌")
	d._step_place("out")
	_ok(d.music._place == "wave", "两个地点之间的空当不换歌")
	d._step_place("river")
	_ok(d.music._place == "" and d.scape.muted.is_empty(), "到了河边都还回去")
	d.queue_free()

	# 投胎抽到好人家：没有 rich 就什么也不动；有的话硬切，放完再从头
	m.set_mode("roll")
	for i in 30:
		m._process(0.1)
	_ok(m._single.playing, "投胎的曲子在放")
	_ok(not m.burst("no_such") and m._single.playing, "没有这一段：返回 false，投胎的曲子照放")
	SongBook.shorts = {"rich": {}}
	m._cache["songs/rich"] = m._load("young_pass")
	_ok(m.burst("rich") and not m._single.playing and not m.highlight_playing("rich"), "投胎的曲子当场停，先空半拍")
	m._process(0.35)
	_ok(m.highlight_playing("rich"), "空半拍以后 rich 砸下来")
	m._process(0.5)
	_ok(not m._single.playing, "rich 放着的时候投胎的曲子不响")
	for i in 60:
		m._process(0.1)
	_ok(m._single.playing, "rich 放完，投胎的曲子回来")
	m.queue_free()
	SongBook.list = keep[0]
	SongBook.shorts = keep[1]
	SongBook.on = keep[2]


## 一个年纪两首：一段一首换着来，同一首隔一回换一种放法；入夜只放有 night 分轨的那首
func _check_two_songs(manifest: Dictionary) -> void:
	var keep := [SongBook.list, SongBook.shorts, SongBook.on]
	var seconds := float(manifest.stages.young.seconds)
	var sections := [{"name": "intro", "bar": 0}, {"name": "chorus", "bar": 8}]
	SongBook.on = true
	SongBook.shorts = {}
	SongBook.list = {
		"young": {"seconds": seconds, "bpm": 100.0, "beats": 4, "bars": 16, "stems": ["drums", "base", "qing", "mei", "night"], "sections": sections},
		"young2": {"age": "young", "seconds": seconds, "bpm": 100.0, "beats": 3, "bars": 16, "stems": ["drums", "base", "qing", "mei"], "sections": sections}}
	_ok(SongBook.turn("young", 0) == ["young", 0] and SongBook.turn("young", 1) == ["young2", 0] and SongBook.turn("young", 2) == ["young", 1], "两首轮着来")
	_ok(SongBook.turn("young", 1, true) == ["young", 1] and SongBook.turn("teen", 3) == ["teen", 3], "入夜只放头一首；只有一首的就是它")
	SongBook.list["night9"] = {"night": ["young", "old"], "seconds": seconds, "bpm": 80.0, "beats": 4, "bars": 12, "stems": ["base", "qing", "mei", "he"], "sections": sections}
	_ok(SongBook.turn("young", 1, true) == ["night9", 0] and SongBook.turn("young", 2, true) == ["young", 1] and SongBook.turn("young", 2) == ["young", 1], "夜里的歌：入夜和头一首轮着，白天不放")
	_ok(SongBook.turn("teen", 1, true) == ["teen", 1], "不是写给这个年纪的夜歌不放")
	SongBook.list.erase("night9")
	var m := MusicPlayer.new()
	m.manifest = manifest
	root.add_child(m)
	for id in SongBook.list:
		for k in SongBook.list[id].stems:
			m._cache["songs/%s_%s" % [id, k]] = m._load("young_" + ("bed" if k in ["drums", "base", "night"] else k), true)
	m.set_mode("life")
	m.set_stage("young")
	var heard: Array = []
	for i in 6:
		if i == 5:
			m._minute = 1200.0
		m._rest = 0.0
		m._process(0.1)
		heard.append("%s %s" % [m._id, m.variant()])
		m._t = m._len
		m._piece_db = MusicPlayer.SILENT
		m._process(0.1)
	_ok(heard == ["young a", "young2 a", "young soft", "young2 bed", "young a", "young soft"], "五段白天、一段晚上：%s" % [heard])
	m.queue_free()
	SongBook.list = keep[0]
	SongBook.shorts = keep[1]
	SongBook.on = keep[2]


## 导演：一回揭晓只起一回 rise；pass / miss / 名次章各起各的
func _check_director() -> void:
	var d := Director.new()
	root.add_child(d)
	d._stage = "middle"
	for i in 8:
		d.reveal_cue("bead", -2.0, 1.0 + 0.05 * i)
	var rises := 0
	for h in d.music._hl:
		rises += 1 if h.kind == "rise" and h.p.playing else 0
	_ok(rises == 1, "一回揭晓只起一回 rise：%d" % rises)
	_ok(not d.reveal_active(), "只数了珠子（走的路没有线）不算接管：日志里那句乐句还得响")
	d.reveal_cue("gain", -2.0, 1.5)
	d.reveal_cue("pass")
	_ok(d.reveal_active(), "够线的高光响了才算接管")
	d.music._process(0.2)
	_ok(d.music.highlight_playing("pass") and not d.music.highlight_playing("rise"), "够线：pass 起，rise 淡掉")
	d.reveal_cue("seal", -1.0, 1.0)
	d.music._process(0.05)
	_ok(not d.music.highlight_playing("top"), "普通的章（音高 1.0）不起 top")
	d.reveal_cue("seal", -1.0, Director.TOP_PITCH)
	d.music._process(0.2)
	_ok(d.music.highlight_playing("top"), "名次章（音高 1.12）起 top")
	d.reveal_cue("bead")
	rises = 0
	for h in d.music._hl:
		rises += 1 if h.kind == "rise" and h.p.playing else 0
	_ok(rises == 0, "同一回揭晓里再来算盘珠不再起 rise")
	d._reveal_at -= Director.REVEAL_GAP + 1.0  # 过了好一会儿：下一回揭晓
	d.reveal_cue("bead")
	_ok(d.music.highlight_playing("rise"), "下一回揭晓重新起 rise")
	d.reveal_cue("miss", -1.0)
	d.music._process(0.2)
	_ok(d.music.highlight_playing("miss") and not d.music.highlight_playing("rise"), "差一点：miss 起，rise 淡掉")
	d.grow("old")  # LifeTime 的名字也认
	_ok(d._stage == "old" and d.music._hold > 1.0, "grow(\"old\")：导演换到 old，配乐等长大那段放完")
	d.queue_free()


## 观察者：揭晓的尺子接管了，「关口」那句不再叠；阶段往后走才算长大
func _check_observer() -> void:
	var stub := GDScript.new()
	stub.source_code = "extends Node\nvar stings := []\nvar grows := []\nvar active := false\n" \
		+ "func sting(k, _db := 0.0):\n\tstings.append(k)\n" \
		+ "func reveal_active(_within := 4.0) -> bool:\n\treturn active\n" \
		+ "func grow(s):\n\tgrows.append(s)\n"
	stub.reload()
	var audio: Node = stub.new()
	var ob := Observer.new()
	ob.main = Node.new()
	ob.audio = audio
	var entry := {"entries": [{"kind": "milestone", "resonance": true}]}
	ob._on_log_entries(entry)
	ob._watch_milestone(1.0)
	ob._watch_milestone(1.0)
	_ok(audio.stings.is_empty(), "关口揭晓：先等尺子数完（2 秒内不定）")
	ob._watch_milestone(0.7)
	_ok(audio.stings == ["resonance"], "没有尺子接管：照旧响合上的那一句：%s" % [audio.stings])
	audio.stings.clear()
	audio.active = true
	ob._on_log_entries(entry)
	ob._watch_milestone(2.7)
	_ok(audio.stings.is_empty(), "揭晓的高光接管了：不再叠「关口」乐句")
	ob._watch_grow("childhood")
	_ok(audio.grows.is_empty(), "刚进河畔里不算长大")
	ob._watch_grow("childhood")
	ob._watch_grow("teen")
	_ok(audio.grows == ["teen"], "童年 → 少年：长大一回：%s" % [audio.grows])
	ob._watch_grow("childhood")
	_ok(audio.grows.size() == 1, "阶段往回拨（离线逛逛、重新投胎）不算长大")
	ob.main.free()
	ob.free()
	audio.free()


func _check_cfg(cfg: Dictionary, zone_ids: Array) -> void:
	_ok((cfg.get("stages", []) as Array).size() == 5, "stages 要填五个阶段：" + str(cfg))
	for zid in cfg.get("zones", {}):
		_ok(zid in zone_ids or str(zid).begins_with("shop_") and SHOPS.has(str(zid).trim_prefix("shop_")), "声景表里的地点不存在：" + str(zid))
	for win in cfg.get("hours", []):
		_ok(float(win[0]) < float(win[1]), "时段写反了：" + str(win))


## 源码里有没有在行首声明 var / signal <name>
func _declares(src: String, keyword: String, ident: String) -> bool:
	var re := RegEx.create_from_string("(?m)^%s\\s+%s\\b" % [keyword, ident])
	return re.search(src) != null


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("[audio] ✗ " + msg)


## 声景表里说地方的那几样：点位、屋子、脚底下，和每种地面的脚步素材
func _check_places(table: Dictionary, manifest: Dictionary, map: Dictionary) -> void:
	var spots := {}
	for sp in map.spots:
		spots[str(sp.id)] = true
	var zones := {}
	for z in map.zones:
		zones[str(z.id)] = true
	for cfg in table.beds + table.shots:
		for id in cfg.get("from", []):
			_ok(spots.has(id), "声景表的 from 指到了不存在的点位：%s" % id)
	var seen := {}
	for k in table.spaces:
		var sp: Dictionary = table.spaces[k]
		for f in ["size", "damp", "wet"]:
			_ok(sp.has(f) and float(sp[f]) >= 0.0 and float(sp[f]) <= 1.0, "屋子 %s 的 %s 要在 0~1" % [k, f])
		for z in sp.zones:
			_ok(zones.has(z), "屋子 %s 里的地点不存在：%s" % [k, z])
			_ok(not seen.has(z), "地点 %s 写进了两种屋子" % z)
			seen[z] = true
	for z in table.indoor:
		_ok(seen.has(z), "屋里的地点 %s 没写进 spaces（哪种屋子、多少回声）" % z)
	var kinds := {"concrete": true, "asphalt": true, "wet": true, "snow": true}
	for k in table.floors:
		kinds[k] = true
		for z in table.floors[k]:
			_ok(zones.has(z), "地面 %s 里的地点不存在：%s" % [k, z])
	for k in kinds:
		for i in Director.STEP_TAKES:
			_ok(manifest.files.has("sfx/step_%s_%d.ogg" % [k, i]), "地面 %s 缺第 %d 步的脚步声" % [k, i])


## 有位置的声音：左边的在左、右边的在右，越远越闷，隔着墙更闷；雨天踩水、雪天踩雪
func _check_lanes(scape: Soundscape) -> void:
	var l: Soundscape.Lane = scape._lanes[0]
	l.wall = false
	l.at = Vector2(1000, 0)
	l.aim(Vector2(400, 0))
	_ok(l.pan.pan > 0.3, "声音在右边：声像该偏右（%.2f）" % l.pan.pan)
	var near_hz := l.cut.cutoff_hz
	l.aim(Vector2(2400, 0))
	_ok(l.pan.pan < -0.7 and l.pan.pan >= -Soundscape.PAN_MAX - 0.001, "声音在左边远处：偏左但不推到底（%.2f）" % l.pan.pan)
	_ok(l.cut.cutoff_hz < near_hz, "远了要闷一些")
	var open_hz := l.cut.cutoff_hz
	l.wall = true
	l.aim(Vector2(2400, 0))
	_ok(l.cut.cutoff_hz < open_hz, "隔着墙要更闷")
	_ok(Soundscape._falloff({"ref": 500}, 500.0) < 0.51 and Soundscape._falloff({"ref": 500}, 0.0) > 0.99, "走开 ref 像素小一半")
	_ok(not scape.space_at(Vector2(740, 470)).is_empty(), "楼道里该有回声")
	var street := Vector2.ZERO
	for z in scape._zones:
		if z.id == "river":
			street = z.rect.get_center()
	_ok(scape.space_at(street).is_empty(), "河边不该有屋里的回声")
	_ok(scape.floor_at(street, "rain") == "wet" and scape.floor_at(street, "snow") == "snow", "室外雨天踩水、雪天踩雪")
	_ok(scape.floor_at(Vector2(740, 470), "rain") != "wet", "楼道里下雨也不踩水")


## 脚步跟着 3D 小人的脚：一整步两声；起步相位跳一下不算；站住后并一脚，轻的
func _check_feet() -> void:
	var stub := GDScript.new()
	stub.source_code = "extends Node\nvar steps := []\nfunc footfall(_r, _p, _m, _g, run := false, soft := false):\n\tsteps.append([run, soft])\n"
	stub.reload()
	var fig_src := GDScript.new()
	fig_src.source_code = "extends RefCounted\nvar phase := 0.1\nvar walking := false\nvar _runs := false\n"
	fig_src.reload()
	var audio: Node = stub.new()
	var fig: RefCounted = fig_src.new()
	var ob := Observer.new()
	ob.audio = audio
	ob._watch_feet("qing", fig, Vector2.ZERO, true, 1.0, 0.016)
	fig.walking = true
	fig.phase = 0.80
	ob._watch_feet("qing", fig, Vector2.ZERO, true, 1.0, 0.016)
	_ok(audio.steps.is_empty(), "起步那一下脚还在半空，不响")
	for i in 100:  # 走两整步
		fig.phase = fmod(fig.phase + 0.02, 1.0)
		ob._watch_feet("qing", fig, Vector2.ZERO, true, 1.0, 0.016)
	_ok(audio.steps.size() == 4, "两整步该响四下：%d" % audio.steps.size())
	fig.walking = false
	for i in 30:
		ob._watch_feet("qing", fig, Vector2.ZERO, true, 1.0, 0.016)
	_ok(audio.steps.size() == 5 and audio.steps[4][1], "站住以后并一脚，轻轻一声：%s" % [audio.steps])
	ob.free()
	audio.free()


## 现场的音乐近了，配乐退下去、这一段收掉；走开了过一会儿才再起
func _check_give_way(manifest: Dictionary) -> void:
	var m := MusicPlayer.new()
	m.manifest = manifest
	root.add_child(m)
	m.set_mode("life")
	m.set_stage("young")
	for i in 40:
		m._process(0.1)
	_ok(m.is_playing_piece(), "让开之前先放着一段")
	m.give_way(0.8)
	for i in 10:
		m._process(0.1)
	_ok(m._yield_db < -10.0, "走到戏台跟前，一秒里配乐退下去：%.1f" % m._yield_db)
	for i in 100:
		m._process(0.1)
	_ok(not m.is_playing_piece(), "一直在跟前：这一段收掉，不起新的")
	m.give_way(0.0)
	m._process(0.1)
	_ok(not m.is_playing_piece(), "刚走开不马上起")
	for i in 400:
		m._process(0.1)
	_ok(m._yield_db > -0.5, "走远了，配乐的音量回来：%.1f" % m._yield_db)
	m.queue_free()
