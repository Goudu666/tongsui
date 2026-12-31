extends RefCounted
## 这台手机跑得怎么样：每秒几帧、最慢的那些帧、热不热、掉多少电。画在左上角，也能一把抄下来贴给我们。

const Heat := preload("res://scripts/world3d/heat3d.gd")

var fps := 0.0
var low := 0.0                ## 最慢的百分之一那些帧，合每秒几帧
var worst := 0.0              ## 最近十秒里最慢的一帧（毫秒）
var minutes := 0.0
var temp0 := -1.0
var room := -1.0              ## 系统给的热余量，1 是「严重」
var busy := 0.0               ## 一帧里我们自己忙了多久（毫秒，不算等显卡）
var tri := 0
var draws := 0
var marks: PackedStringArray = []      ## 换过什么档、几分几秒换的
var _ms := PackedFloat32Array()
var _last := 0
var _sec := 0.0
var _n := 0
var _heat := 1.0


func tick(delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _last > 0 and now - _last < 1000000:       # 切到后台再回来那一帧不算
		var ms := (now - _last) / 1000.0
		_ms.append(ms)
		_sec += ms
		_n += 1
	_last = now
	minutes += delta / 60.0
	_heat -= delta
	if _heat < 0.0:
		_heat = Heat.EVERY
		var h := Heat.read()
		room = h.room
		if temp0 < 0.0 and h.temp > 0.0:
			temp0 = h.temp
	if _sec < 1000.0:
		return false
	fps = _n * 1000.0 / _sec
	_sec = 0.0
	_n = 0
	if _ms.size() > 3600:
		_ms = _ms.slice(_ms.size() - 3600)
	var s := _ms.duplicate()
	s.sort()
	low = 1000.0 / maxf(s[int(s.size() * 0.99)], 0.1)
	var tail := _ms.slice(maxi(0, _ms.size() - 300))
	tail.sort()
	worst = tail[tail.size() - 1]
	busy = lerpf(busy, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.3)
	tri = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	return true


func forget() -> void:
	_ms.clear()


func mark(what: String) -> void:
	marks.append("%d分%02d秒 %s（之前 %.0f 帧，慢 %.0f）" % [int(minutes), int(minutes * 60.0) % 60, what, fps, low])
	forget()


func line() -> String:
	var h := Heat.words()
	return "%.0f 帧，慢的时候 %.0f%s" % [fps, low, "" if h == "" else "  " + h]


func more() -> String:
	return "一屏 %.1f 万面，画 %d 次，脚本 %.1f 毫秒，最慢一帧 %.0f 毫秒" % [tri / 10000.0, draws, busy, worst]


func report(extra: String) -> String:
	var gpu := RenderingServer.get_video_adapter_name()
	var out := PackedStringArray(["同岁试走 %s" % ProjectSettings.get_setting("application/config/version", ""), "%s，%s，%s" % [OS.get_model_name(), gpu, DisplayServer.window_get_size()],
		"玩了 %.1f 分钟" % minutes, line(), more(), extra])
	if temp0 > 0.0:
		out.append("开头 %.0f 度，这会儿 %.0f 度，热余量 %.2f" % [temp0, Heat.now.temp, room])
	out.append_array(marks)
	return "\n".join(out)
