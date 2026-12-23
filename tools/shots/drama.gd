extends SceneTree
## 人像的表演连续帧：剧情卡旁边那半身像（world3d/portrait_stage.gd），一出戏按时刻切成几格排一条，或者一帧帧存下来拼片子。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/drama.gd -- --out=/tmp/dr \
##     --jobs="win@mei:young;fail@qing:teen" [--at=0.1,0.6,1.2,3.4,5.2] [--film=24 --secs=8] [--side=1] [--season=winter] [--h=520]
const Portrait := preload("res://scripts/world3d/portrait_stage.gd")
const BOX := Vector2(760, 940)
var opt := {"out": "/tmp/dr", "jobs": "", "at": "0.0,0.35,1.1,2.0,3.4,5.0,7.0", "film": "0", "secs": "8", "side": "-1", "season": "", "h": "520"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0:
			opt[a.substr(2, i - 2)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _run() -> void:
	var h := int(opt.h)
	var box := Vector2(h * BOX.x / BOX.y, h)
	var vp := SubViewport.new()
	vp.size = Vector2i(box.round())
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var paper := ColorRect.new()
	paper.color = Color("#cfc6b4")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(paper)
	var st: Control = Portrait.new()
	vp.add_child(st)
	st.size = box
	await process_frame
	for job: String in str(opt.jobs).split(";", false):
		var side := float(opt.side)
		var part := job.split("@")
		var who := part[1].split(":")
		if who.size() > 2:
			side = float(who[2])
		if st.has_method("cue"):
			st.cue(int(side))
		st.show_model(who[0], who[1], part[0], true, str(opt.season))
		st.rotate_by(deg_to_rad(13.0 if FileAccess.file_exists("res://scripts/world3d/drama3d.gd") and load("res://scripts/world3d/drama3d.gd").has(part[0]) else 26.0) * -side - st._angle)
		st.set_process(false)
		var name := job.replace("@", "_").replace(":", "_")
		var t := 0.0
		var film := int(opt.film)
		if film > 0:
			DirAccess.make_dir_recursive_absolute("%s/%s" % [opt.out, name])
			for i in int(float(opt.secs) * film):
				st._process(1.0 / film)
				await process_frame
				await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_jpg("%s/%s/%04d.jpg" % [opt.out, name, i], 0.92)
			continue
		var row: Array = []
		for at: String in str(opt.at).split(","):
			while t < float(at) - 0.0001:
				var dt := minf(1.0 / 30.0, float(at) - t)
				st._process(dt)
				t += dt
			await process_frame
			await RenderingServer.frame_post_draw
			row.append(vp.get_texture().get_image())
		var w: int = row[0].get_width()
		var sheet := Image.create(w * row.size(), row[0].get_height(), false, row[0].get_format())
		for i in row.size():
			sheet.blit_rect(row[i], Rect2i(Vector2i.ZERO, row[i].get_size()), Vector2i(w * i, 0))
		sheet.save_jpg("%s/%s.jpg" % [opt.out, name], 0.92)
	quit()
