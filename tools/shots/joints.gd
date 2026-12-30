extends SceneTree
## 把人物每一帧关节在哪写成文件，tools/art/life/measure.py 拿它和真人的动作捕捉用一把尺子量。
##   godot --headless --path client -s res://../tools/shots/joints.gd -- --out=/tmp/joints qing:young:idle:60 mei:young:keys:60:0.5
## 每一样：谁:岁数:动作:几秒[:手上几分功夫]。动作是 idle、walk、一样长活儿（daily3d.gd 的 ALL）或者一件平常的事（chess、cook……）
const Figure := preload("res://scripts/world3d/figure3d.gd")
const JOINTS := ["hips", "chest", "neck", "head", "sh_l", "el_l", "hand_l", "sh_r", "el_r", "hand_r", "th_l", "kn_l", "an_l", "ft_l", "th_r", "kn_r", "an_r", "ft_r"]
const LOOP := {"pore": "read", "strum": "sing", "keys": "piano", "draw": "brush", "laps": "exercise", "juggle": "kick", "dribble": "kick", "rally": "kick", "birdie": "kick", "sing": "sing", "lead": "sing", "score": "write", "huqin": "sing", "recite": "read", "chalk": "write", "tell": "sing", "lab": "write", "pen": "write", "mural": "brush", "wok": "cook", "dough": "cook", "soup": "cook", "garden": "gaze", "prune": "gaze", "repot": "gaze", "mason": "work", "filing": "work", "till": "work", "books": "work", "ward": "gaze", "board": "chess", "lens": "gaze", "tray": "gaze", "ink": "write", "water": "gaze", "waltz": "exercise", "sway": "exercise", "pad": "exercise", "show": "exercise", "dance": "exercise"}
const DT := 1.0 / 60.0
const PACE := 1.3


func _initialize() -> void:
	await process_frame
	Figure.humans = true
	var out := "/tmp/joints"
	for job in OS.get_cmdline_user_args():
		if job.begins_with("--out="):
			out = job.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	for job in OS.get_cmdline_user_args():
		if not job.begins_with("--"):
			_one(job.split(":"), out)
	quit()


func _one(q: PackedStringArray, out: String) -> void:
	seed(11)
	var f := Figure.new()
	root.add_child(f)
	f.build(q[0], q[1])
	f.set_process(false)
	f._seed = 1.0
	var act := q[2]
	if act == "walk":
		f.walking = true
	elif act != "idle":
		f.loop = LOOP.get(act, act)
		f.live = act if LOOP.has(act) else ""
	if q.size() > 4:
		f.skill = float(q[4])
	var rows := PackedFloat32Array()
	var lead := 0 if act == "dance" else 120        # 跳舞要从头一拍对起
	for i in lead + int(float(q[3]) / DT):
		if act == "walk":
			f.phase = fmod(f.phase + PACE * DT / f._stride_len(), 1.0)
		f.animate(DT)
		if i < lead:
			continue
		for n: String in JOINTS:
			var at: Vector3 = f._rel(f.j[n]).origin
			rows.append_array([at.x, at.y, at.z])
		var face: Vector3 = f._rel(f.j.head).basis.orthonormalized().z
		rows.append_array([face.x, face.y, face.z])
	var w := FileAccess.open("%s/%s_%s_%s.f32" % [out, q[0], q[1], act], FileAccess.WRITE)
	w.store_buffer(rows.to_byte_array())
	w.close()
	f.free()
