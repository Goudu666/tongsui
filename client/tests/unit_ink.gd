extends "res://tests/unit_pursuit.gd"
## 书法（ink3d.gd）：书案前写字、蘸水写在地上，每出小动作演一遍；笔尖真落在该写的地方、墨点子走到笔尖才露出来；字没出格
##   godot --headless --path client -s res://tests/unit_ink.gd -- --say
const Brushes := preload("res://scripts/world3d/brushes3d.gd")


func _which() -> Array:
	return Pursuit.Ink.ALL


func _rest() -> void:
	_words()
	_touch()


## 每个字都点得下、没写出格，写到头墨点子全露
func _words() -> void:
	for ch: String in Brushes.GLYPHS:
		var g := Brushes.glyph(ch)
		_need((g.dabs as Array).size() <= Brushes.MOST, "%s：墨点子 %d 个，摆不下" % [ch, g.dabs.size()])
		for d: Array in g.dabs:
			_need(minf(d[0], d[1]) - d[2] > -0.02 and maxf(d[0], d[1]) + d[2] < 1.04, "%s：写出格了 %s" % [ch, d])
		_need(Brushes.tip(ch, g.T + 0.1).n == g.dabs.size() and Brushes.tip(ch, 0.0).n <= 1, "%s：墨和笔不是一个钟" % ch)
		var off := 0.0
		for d: Array in g.dabs:
			off = maxf(off, (Brushes.tip(ch, d[3]).at as Vector2).distance_to(Vector2(d[0], d[1])))
		_need(off < 0.03, "%s：墨点子离笔尖 %.0f%% 个字框" % [ch, off * 100.0])
	for w: Array in Pursuit.Ink.WORDS + Pursuit.Ink.LINES:
		for ch: String in w:
			_need(Brushes.GLYPHS.has(ch), "「%s」没有笔画" % ch)


## 写着的时候笔尖离该写的地方多远（毫米），十帧里最差的那一帧不算
func _touch() -> void:
	for who: Array in [["qing", "young", 0.9], ["mei", "middle", 0.2], ["qing", "old", 0.6], ["mei", "childhood", 0.3]]:
		var f := _build(who[0], who[1])
		f.skill = who[2]
		for what: String in Pursuit.Ink.ALL:
			_start(f, what)
			var off := []
			for i in int(60.0 / DT):
				f.animate(DT)
				var now: Dictionary = f._everyday().pursuit.ink.last
				if i < 40 or not now.get("on", false) or now.free:
					continue
				var tool: Node3D = f.props.get("hair_pen" if what == "ink" else "mop_pen")
				var long: float = (Pursuit.Ink.NIB if what == "ink" else Brushes.POLE) * f.height
				off.append((tool.position + tool.basis.orthonormalized() * Vector3(0, -long, 0)).distance_to(now.spot) * 1000.0)
			off.sort()
			_need(off.size() > 200, "%s %s %s：一分钟只写了 %d 帧" % [who[0], who[1], what, off.size()])
			var v: float = off[int(off.size() * 0.9)] if not off.is_empty() else 999.0
			var most := 14.0 if what == "ink" else 40.0
			if say:
				print("%s %s %s：笔尖离该写的地方 %.1f 毫米（%d 帧）" % [who[0], who[1], what, v, off.size()])
			_need(v < most, "%s %s %s：笔尖离该写的地方 %.0f 毫米" % [who[0], who[1], what, v])
		f.free()
