extends SceneTree
## 真场景里一直做一件事（world3d/pursuit3d.gd）：站到那个点位上做起来，隔几秒拍一张，横着拼成一排。看跑出去多远、东西放哪、镜头拍不拍得到
##   xvfb-run -a godot --path client --rendering-driver opengl3 --fixed-fps 60 --resolution 960x540 -s res://../tools/shots/pursuit.gd -- --out=/tmp/pu --only=laps,draw --at=3,6,9 [--wide=960] [--skill=8 | --levels=2,5,8] [--floor=1] [--push=3.2] [--close=0.62][--who=mei] [--stage=old]（close 只裁做的那个人身边这一块：高是人的几倍；who 换成阿蘅做）
## 等的时候不画（render_loop_enabled），只走时间；所以要带 --fixed-fps，一帧才是六十分之一秒。场景里要是用了 GPU 粒子就得把这开关去掉
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
## [名字, 场景, 青的 x, 几点, 人生阶段, 季节, 梅离青多远, 青做的, 梅做的, （两个人都在做的爱好做法，行动里没有单独一件的才写）]
const SHOTS := [
	["laps", "middle", 2080, 960, "teen", "spring", 130, "laps", ""],
	["ball", "primary", 2260, 960, "childhood", "summer", 170, "ball", "ball"],
	["draw", "river", 1310, 1010, "young", "autumn", 180, "sketch", ""],
	["read", "library", 1960, 900, "teen", "autumn", 110, "lib_read", "lib_read"],
	["home", "building", 500, 1140, "teen", "winter", 180, "read", "learn_music"],
	["piano", "villa", 860, 900, "young", "spring", 160, "piano", ""],
	["four", "villa", 4240, 900, "young", "autumn", 60, "piano", "piano"],
	["song", "park", 2750, 1080, "young", "summer", 150, "side_music", "side_music"],
	["pong", "middle", 2080, 960, "teen", "autumn", 230, "pingpong", ""],
	["pongs", "compound", 1500, 1000, "young", "summer", 90, "pingpong", "pingpong"],
	["hoop", "middle", 2080, 960, "teen", "autumn", 230, "study", "", "sp_bk_shoot", "basketball"],
	["birdie", "middle", 2080, 960, "teen", "autumn", 230, "badminton", ""],
	["birdies", "compound", 1500, 1000, "young", "summer", 90, "badminton", "badminton"],
	["dance", "park", 2950, 1130, "young", "summer", 90, "square_dance", "square_dance"],
	["kids", "park", 2950, 960, "childhood", "spring", 90, "square_dance", "square_dance"],
	["write", "park", 2750, 1080, "young", "summer", 130, "letter", "letter", "mu_gt_write"],
	["writes", "compound", 1500, 1000, "teen", "autumn", 110, "letter", "letter", "mu_gt_write"],
	["choir", "park", 2750, 1080, "young", "autumn", 110, "choir", "choir"],
	["huqin", "park", 2750, 600, "old", "autumn", 110, "huqin", "choir"],
	["frog", "river", 560, 960, "young", "summer", 150, "learn_swim", "learn_swim", "sp_sw_frog"],
	["crawl", "seaside", 1150, 900, "young", "summer", 150, "learn_swim", "learn_swim", "sp_sw_free"],
	["paddle", "river", 560, 900, "childhood", "summer", 150, "learn_swim", "learn_swim"],
	["float", "seaside", 1150, 1040, "old", "summer", 150, "learn_swim", "learn_swim", "sp_sw_float"],
	["wade", "seaside", 1150, 900, "childhood", "summer", 150, "learn_swim", "learn_swim", "sp_sw_wade"],
	["dip", "river", 560, 960, "teen", "summer", 150, "learn_swim", "", "sp_sw_dip"],
	["ice", "river", 560, 960, "middle", "winter", 150, "learn_swim", "learn_swim", "sp_sw_winter"],
	["pool", "across", 1880, 900, "teen", "summer", 150, "learn_swim", "learn_swim", "sp_sw_free"],
	["recite", "park", 2750, 420, "teen", "spring", 170, "read", "read", "st_recite"],
	["teach", "middle", 2080, 960, "middle", "autumn", 170, "study", "", "st_mentor"],
	["solve", "compound", 1500, 1000, "young", "autumn", 200, "study", "", "st_field"],
	["lab", "library", 1500, 900, "young", "autumn", 200, "study", "", "st_project"],
	["mural", "compound", 1500, 1000, "young", "autumn", 200, "study", "", "pt_wall"],
	["cook", "building", 800, 1100, "middle", "winter", 60, "cook", "cook"],
	["stall", "street", 600, 420, "middle", "spring", 60, "cook", "cook"],
	["nook", "nook", 1540, 1100, "young", "autumn", 90, "cook", "cook"],
	["noodle", "newhome", 510, 1080, "young", "winter", 170, "learn_cook", "learn_cook", "ck_noodle"],
	["stew", "nook", 1540, 1140, "old", "winter", 150, "learn_cook", "", "ck_soup"],
	["bloom", "compound", 1500, 600, "young", "spring", 190, "flowers", "flowers", "gr_water"],
	["prune", "villa", 1500, 960, "teen", "summer", 190, "flowers", "", "gr_prune"],
	["old", "park", 2750, 480, "old", "spring", 170, "run_dawn", "sketch"],
	["wall", "away", 2990, 900, "young", "autumn", 200, "work", "work", "wk_bd_wall"],
	["bench", "street", 2710, 600, "middle", "winter", 200, "work", "side_fix", "wk_cr_order"],
	["shop", "street", 1080, 1080, "middle", "spring", 200, "stall_sell", "stall_sell", "wk_sh_pair"],
	["ward", "hospital", 2330, 1140, "young", "winter", 120, "accompany", "accompany", "wk_md_night"],
	["chess", "park", 1820, 960, "old", "autumn", 170, "chess", "chess", "ch_ta"],
	["crate", "compound", 1500, 1000, "teen", "summer", 170, "chess", "chess", "ch_ta"],
	["photo", "greatwall", 1200, 600, "young", "autumn", 200, "photo_window", "photo_window", "ph_ta"],
	["dark", "nook", 1540, 1200, "middle", "winter", 180, "photo_window", "photo_window", "ph_dark"],
	["brush", "nook", 1540, 1140, "old", "winter", 200, "study", "study", "ik_one"],
	["brushy", "compound", 1500, 1000, "teen", "autumn", 200, "study", "", "ik_one"],
	["water", "park", 1820, 480, "old", "spring", 200, "study", "", "ik_water"],
	["waters", "park", 2950, 480, "middle", "autumn", 200, "study", "study", "ik_water"],
	["waltz", "park", 2950, 1130, "middle", "summer", 90, "square_dance", "square_dance", "dn_hall"],
	["waltzy", "compound", 1500, 1000, "young", "autumn", 90, "square_dance", "square_dance", "dn_two"],
	["waltzk", "park", 2950, 960, "childhood", "spring", 90, "square_dance", "square_dance", "dn_two"],
	["sway", "nook", 1100, 1200, "old", "winter", 90, "square_dance", "square_dance", "dn_slow"],
	["bows", "park", 2950, 1130, "young", "summer", 90, "square_dance", "square_dance", "dn_stage"],
	["bow", "park", 2950, 1130, "middle", "summer", 200, "square_dance", "", "dn_stage"],
	["pad", "compound", 1500, 1000, "teen", "summer", 230, "study", "study", "dn_pad"],
	# 看得出手艺高低吗（T-VIS-48）：配 --levels=2,5,8，一样一排，一级一格
	["lv_strum", "building", 560, 1140, "young", "winter", 200, "side_music", "", "mu_gt_chord", "guitar"],
	["lv_read", "building", 560, 1140, "young", "winter", 200, "read", "", "rd_far", "read"],
	["lv_draw", "building", 560, 1140, "young", "winter", 200, "sketch", "", "pt_sketch", "paint"],
	["lv_pong", "compound", 1500, 1080, "young", "autumn", 230, "pingpong", "", "sp_pp", "pingpong"],
	["lv_stand", "nook", 1100, 1080, "young", "autumn", 200, "read", "", "rd_far", "read"],
	["lv_pen", "building", 560, 1140, "young", "winter", 200, "study", "", "st_home", "study"],
]
var opt := {"out": "/tmp/pu", "only": "", "at": "3,6,9", "wide": "960", "skill": "", "push": "0", "levels": "", "floor": "0", "close": "", "who": "qing", "stage": ""}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0:
			opt[a.substr(2, i - 2)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _pass(sec: float) -> void:
	RenderingServer.render_loop_enabled = false
	for i in int(sec * 60.0):
		await process_frame
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main: Node = current_scene
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	var w: Node = main.world
	w.actions["pingpong"] = (w.actions.club_sport as Dictionary).duplicate()      # 爱好里的做法，map.yaml 里没有
	w.actions.pingpong.label = "打乒乓球"
	w.actions["badminton"] = w.actions.pingpong.duplicate()
	w.actions.badminton.label = "打羽毛球"
	w.push_lock = float(opt.push)
	var only: PackedStringArray = str(opt.only).split(",", false)
	var box := Vector2i(int(opt.wide), int(opt.wide) * root.size.y / root.size.x)
	var jobs: Array = []
	for s: Array in SHOTS:
		if only.is_empty() or str(s[0]) in only:
			for lv: String in (str(opt.levels).split(",") if str(opt.levels) != "" else PackedStringArray([str(opt.skill)])):
				jobs.append([s, lv])
	for job: Array in jobs:
		var s: Array = job[0]
		opt.skill = job[1]
		var y := float(w.scenes[s[1]].floors[int(opt.floor) if (w.scenes[s[1]].floors as Array).size() > int(opt.floor) else 0])
		w.set_stage(str(s[4]) if str(opt.stage) == "" else str(opt.stage))
		w.set_season(str(s[5]), 0)
		w.free_now = {"who": {"qing": {"st": "do", "way": s[9]}, "mei": {"st": "do", "way": s[9]}}} if s.size() > 9 else {}
		if s.size() > 10:       # 做法没有自己的动作，照爱好的来
			for r: String in w.free_now.who:
				w.free_now.who[r].id = s[10]
		for i in 2:
			var a: Node2D = w.actors[["qing", "mei"][i]]
			a.visible = true
			a.position = Vector2(float(s[2]) + (float(s[6]) if i == 1 else 0.0), y)
			a.net_target = a.position
			a.walk_target = a.position
			a.doing = str(s[7 + (i if str(opt.who) == "qing" else 1 - i)])
			a.action_label = "" if a.doing == "" else str(w.actions.get(a.doing, {}).get("label", a.doing))
		if str(opt.skill) != "":        # 手上几级（0 到 10）
			for r in ["qing", "mei"]:
				var id := str(w.free_now.get("who", {}).get(r, {}).get("id", "swim"))
				if s.size() > 9:
					w.free_now.who[r].id = id
				w.pursuit[r] = {id: [int(opt.skill), 0]}
		main.hud.visible = false
		for n in ["toast", "action_btn", "slot_btn", "goal_panel", "fill_btn", "menu_box"]:
			var c: Variant = main.get(n)
			if c is CanvasItem:
				c.visible = false
		var times := str(opt.at).split(",")
		var sheet := Image.create(box.x * times.size(), box.y, false, Image.FORMAT_RGB8)
		var now := 0.0
		for k in times.size():
			main._preview_minute = float(s[3])
			await _pass(float(times[k]) - now)
			now = float(times[k])
			main._preview_minute = float(s[3])
			w.camera.reset_smoothing()
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if str(opt.close) != "":
				var f: Node3D = w.stage3d.figures[str(opt.who)]
				var eye: Camera3D = w.stage3d.cam
				var top := eye.unproject_position(f.to_global(Vector3(0, float(f.height) * 1.02, 0)))
				var foot := eye.unproject_position(f.to_global(Vector3.ZERO))
				var k2 := float(im.get_height()) / eye.get_viewport().get_visible_rect().size.y
				var high := (foot.y - top.y) * float(opt.close) * k2
				var mid := Vector2(top.x, top.y + float(foot.y - top.y) * 0.02) * k2
				im = im.get_region(Rect2i(int(mid.x - high * 0.667), int(mid.y - high * 0.06), int(high * 1.333), int(high)))
				box.y = box.x * 3 / 4
				if k == 0:
					sheet = Image.create(box.x * times.size(), box.y, false, Image.FORMAT_RGB8)
			im.resize(box.x, box.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, box), Vector2i(box.x * k, 0))
		sheet.save_png("%s/%s%s.png" % [opt.out, s[0], "" if str(opt.levels) == "" else "_" + str(opt.skill)])
		print("shot ", s[0])
	quit()
