extends Node2D
## 2D 楼顶。台前只画一次，幕上的纸人和 3D 版用同一套纸样、转轴和动作。

const Show := preload("res://scripts/world/puppet_show.gd")
const RED := Color("#af3435")
const JADE := Color("#255055")
const WOOD := Color("#653e35")
const GOLD := Color("#edaf55")
var _show := Show.new()
var _screen := _show.flat()


func _init() -> void:
	position = Show.AT
	_screen.position = Vector2(-150, -198)
	add_child(_screen)


func light(night: float) -> void:
	_screen.material.set_shader_parameter("night", night)


func tick(delta: float, actors: Dictionary) -> void:
	_show.tick(delta, actors)


func _diamond(x: float, y: float, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x, y-r), Vector2(x+r, y), Vector2(x, y+r), Vector2(x-r, y)]), color)


func _draw() -> void:
	# 台脚和凳脚落在楼板上的暗面。
	draw_set_transform(Vector2(0, -5), 0.0, Vector2(1, 0.09))
	draw_circle(Vector2.ZERO, 176, Color(0.14, 0.08, 0.12, 0.27))
	draw_set_transform(Vector2.ZERO)
	# 两根立柱、一根横梁，木夹子绷住床单。两头挂纸灯笼。
	draw_rect(Rect2(-190, -372, 380, 13), WOOD)
	draw_rect(Rect2(-190, -372, 380, 3), Color("#bb8057"))
	draw_rect(Rect2(-161, -366, 322, 11), RED)
	draw_rect(Rect2(-161, -200, 322, 13), WOOD)
	draw_rect(Rect2(-161, -199, 322, 6), RED)
	for k in 9:
		draw_rect(Rect2(-142 + 35 * k, -371, 5, 15), GOLD)
	for side in [-1, 1]:
		var x: int = 155 * side
		draw_rect(Rect2(x-6, -371, 12, 365), WOOD)
		draw_rect(Rect2(x-3, -371, 3, 362), Color("#a8643e"))
		draw_rect(Rect2(x-15, -12, 30, 8), WOOD)
		for y in [-365, -195]:
			draw_rect(Rect2(x-8, y-8, 16, 16), JADE)
			draw_circle(Vector2(x,y), 5, GOLD)
		x = 173 * side
		draw_line(Vector2(x, -365), Vector2(x, -294), WOOD, 3.0)
		draw_set_transform(Vector2(x, -327), 0, Vector2(1, 1.3))
		draw_circle(Vector2.ZERO, 16, RED)
		draw_circle(Vector2.ZERO, 13, Color("#ed6540"))
		draw_circle(Vector2.ZERO, 8, Color("#ffab52"))
		draw_set_transform(Vector2.ZERO)
		for y in [-349, -308]:
			draw_rect(Rect2(x-9, y, 18, 5), GOLD)
	# 朱红帷子。暗褶、三角花、流苏。
	for k in 21:
		var x := -140 + 14 * k
		var hem := -52 - 4 * sin(1.8 * k)
		draw_rect(Rect2(x-7, -188, 14, 188 + hem), RED.darkened(0.2 if k % 2 == 0 else 0.0))
		for y in [-178, hem-11]:
			draw_rect(Rect2(x-7, y-9, 14, 18), JADE)
			draw_rect(Rect2(x-7, y-1, 14, 2), GOLD)
		draw_line(Vector2(x, hem), Vector2(x, hem+11), GOLD, 3)
	for x in range(-126, 127, 42):
		_diamond(x, -123, 15, GOLD)
		_diamond(x, -123, 11, JADE)
		draw_circle(Vector2(x, -123), 5, GOLD)
	# 两条板凳和当戏票的汽水瓶盖。
	for x in [-109, 109]:
		for side in [-1, 1]:
			draw_line(Vector2(x + side*20, -35), Vector2(x + side*24, 0), WOOD, 5)
		draw_rect(Rect2(x-22, -19, 44, 4), WOOD)
		draw_rect(Rect2(x-31, -40, 62, 8), WOOD)
		draw_rect(Rect2(x-31, -41, 62, 4), Color("#bf8957"))
		for k in 3:
			draw_rect(Rect2(x + 8*k, -44, 6, 3), [RED, GOLD, JADE][k])
