extends SceneTree
## 标题页整屏截图（静帧 → 化成 3D 的过程、纸、标志、按钮都在）：
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 2400x1080 -s ../tools/shots/title_screen.gd -- --out=/tmp/ts [--at=0.3,3,12] [--still]
## --still：画面设成 2D（看手机退回静帧时的样子）
const Stage3D := preload("res://scripts/world3d/stage3d.gd")

var out := "/tmp/ts"
var ats: Array = [0.3, 3.0, 12.0]
var still := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a == "--still": still = true
		elif a.begins_with("--at="):
			ats = []
			for s in a.trim_prefix("--at=").split(","):
				ats.append(float(s))
	DirAccess.make_dir_recursive_absolute(out)
	Stage3D.set_mode("off" if still else "on", false)
	_run()


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	for at in ats:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(at):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/title_%04.1f.png" % [out, float(at)])
		print("shot ", at)
	quit()
