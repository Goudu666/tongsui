extends SceneTree
## godot --headless --path client -s res://tests/unit_puppet_show.gd

const Show := preload("res://scripts/world/puppet_show.gd")
var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	var flat := Show.new()
	var full := Show.new()
	var sheet := flat.flat()
	var stage := full.spatial()
	check(sheet.mesh.get_surface_count() == 1 and stage.mesh.get_surface_count() == 1, "一张幕一个批次")
	var a := sheet.mesh.surface_get_arrays(0)
	var b := stage.mesh.surface_get_arrays(0)
	for key in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		check(a[key] == b[key], "2D 和 3D 的纸样、关节、颜色一致")
	var marks := {}
	for uv in a[Mesh.ARRAY_TEX_UV]:
		marks[int(uv.x / 4.0)] = true
	check(marks.size() == Show.STRIP + 1, "人和驴的每处关节都有纸样")
	var actor := {"visible": true, "position": Show.AT + Vector2(0, 460), "doing": ""}
	var cast := {"qing": actor}
	for show in [flat, full]:
		show.tick(0.5, cast)
		check(show._phase == 0.0, "楼下路过不会把驴叫起来")
		actor.position = Show.AT
		actor.visible = false
		show.tick(0.5, cast)
		check(show._phase == 0.0, "没在这张图上的人不算")
		actor.visible = true
		show.tick(0.5, cast)
		check(is_equal_approx(show._phase, 0.5), "走近，驴子就开始走")
		actor.doing = "puppet_show"
		show.tick(0.5, cast)
		check(show._phase > 1.0, "上台，步子更快")
		actor.position = Show.AT + Vector2(0, 460)
		actor.doing = ""
		var stop: float = show._phase
		show.tick(0.5, cast)
		check(show._phase == stop, "走远了停在原处")
	check(sheet.material.get_shader_parameter("phase") == stage.material_override.get_shader_parameter("phase"), "两种画面的鼓点一致")
	sheet.free()
	stage.free()
	if fails == 0:
		print("✓ 楼顶影戏班：2D、3D 同一套纸样，人物走近开演、动手加快、离开停下")
	quit(1 if fails else 0)
