extends RefCounted
## 写出来的字，真是写出来的：内容里 ink 是纸上那几个字，作品的 tag 是写在什么上头。这儿摆纸、摆字，shaders/ink_finish.gdshader 落墨。
##   trace 田字格   tie 一页帖   couplet 门上一副春联   fu 斗方   fan 扇面   scroll 条幅   board 金字的匾   water 拿水写在石头地上
## 写得好不好看作品的分数：头一回字有大有小、歪、洇；手熟了站得住、有飞白。一人半副的，两边是两个人两种字。
## 三种字在 art/ink/（裁到只剩内容里写过的，tools/art/ink_fonts.py）。存哪儿、什么时候画归 paint_art.gd。

const FACES := "res://art/ink/%s.ttf"      ## 用到才读：kai 楷 xing 行 cao 草
const FINISH := preload("res://shaders/ink_finish.gdshader")

const SIZE := {"trace": Vector2i(720, 600), "tie": Vector2i(600, 760), "couplet": Vector2i(640, 800), "fu": Vector2i(680, 680),
	"fan": Vector2i(960, 560), "scroll": Vector2i(520, 860), "board": Vector2i(960, 440), "water": Vector2i(960, 600)}
const SEAL := "res://fonts/SerifSC-Black.ttf"
const RED := Color("#b3261e")
const CREAM := Color("#f3ead6")


## 这张写的是哪几个字：内容里那一样的 ink 轮着来。看作品自己记的 m（换了版本、找不着的就写个「好」）
static func text_of(content: Dictionary, work: Dictionary) -> String:
	for d: Dictionary in content.get("pursuits", {}).get("list", []):
		if str(d.id) != str(work.get("p", "")):
			continue
		for w: Dictionary in d.ways:
			for m: Dictionary in w.makes:
				if str(m.id) == str(work.get("m", "")) and m.get("ink") is Array and not m.ink.is_empty():
					return str(m.ink[int(work.get("id", 0)) % m.ink.size()])
	return "好"


## 落款用的名字：两个人各叫什么
static func names(main: Node) -> Dictionary:
	var out: Dictionary = (main.names as Dictionary).duplicate() if main.get("names") is Dictionary else {}
	var persons: Variant = main.life.get("persons") if main.get("life") is Dictionary else null
	for r in ["qing", "mei"]:
		if persons is Dictionary and persons.get(r) is Dictionary and str(persons[r].get("name", "")) != "":
			out[r] = str(persons[r].name)
	return out


## 一人半副的那几样：两边是两个人写的
static func is_pair(work: Dictionary) -> bool:
	return str(work.get("m", "")) in ["half", "again2"]


## 头一回自己贴的，上联下联贴反了
static func is_swapped(work: Dictionary) -> bool:
	return str(work.get("m", "")) == "door"


## 贴在自己家门上的：头一副、一年一副的、一人半副的。送街坊的不算
static func on_door(work: Dictionary) -> bool:
	return str(work.get("p", "")) == "ink" and (is_pair(work) or str(work.get("m", "")) in ["door", "year"])


static func tag_of(work: Dictionary) -> String:
	var tag := str(work.get("tag", "scroll"))
	return tag if SIZE.has(tag) else "scroll"


static func size_of(work: Dictionary) -> Vector2i:
	return SIZE[tag_of(work)]


## 画一张。host 是挂临时画布的地方；没有显卡给 null
static func make(host: Node, content: Dictionary, work: Dictionary, skill: float, called := {}) -> Image:
	if host == null or DisplayServer.get_name() == "headless":
		return null
	var size := size_of(work)
	var page := Page.new(work, tag_of(work), Vector2(size), text_of(content, work), skill, called, is_pair(work), is_swapped(work))
	var back := _canvas(host, size, Page.Back.new(page))
	var ink := _canvas(host, size, Page.Ink.new(page))
	await _drawn(host)
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture = ink.get_texture()
	r.material = ShaderMaterial.new()
	r.material.shader = FINISH
	var tag := tag_of(work)
	for k: Array in [["src_tex", ink.get_texture()], ["back_tex", back.get_texture()], ["medium", 1 if tag == "board" else 2 if tag == "water" else 0],
			["skill", skill], ["big", page.big()], ["seed", float(int(work.get("id", 1)) % 97)], ["aspect", float(size.x) / size.y], ["px", Vector2.ONE / Vector2(size)]]:
		r.material.set_shader_parameter(k[0], k[1])
	var done := _canvas(host, size, r)
	await _drawn(host)
	var img: Image = done.get_texture().get_image()
	for vp: SubViewport in [back, ink, done]:
		vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGB8)
	return img


static func _canvas(host: Node, size: Vector2i, what: Control) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	what.size = size
	vp.add_child(what)
	host.add_child(vp)
	return vp


static func _drawn(host: Node) -> void:
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw


## 一张纸怎么摆：底下那层（Back）和字（Ink）照同一套数来
class Page:
	var work: Dictionary
	var tag: String
	var text: String
	var skill: float
	var size: Vector2
	var names: Dictionary
	var pair := false
	var swapped := false
	var rng := RandomNumberGenerator.new()
	var kai: Font = load(FACES % "kai")
	var xing: Font = load(FACES % "xing")
	var cao: Font = load(FACES % "cao")
	var strips: Array = []       ## 春联三张红纸：[中心, 大小, 字, 哪种字, 歪多少]

	func _init(p_work: Dictionary, p_tag: String, p_size: Vector2, p_text: String, p_skill: float, p_names: Dictionary, p_pair: bool, p_swapped: bool) -> void:
		work = p_work
		pair = p_pair
		swapped = p_swapped
		tag = p_tag
		size = p_size
		text = p_text
		skill = p_skill
		names = p_names
		rng.seed = hash("%s%d" % [work.get("m", ""), int(work.get("id", 0))])
		if tag == "couplet":
			_door()

	## 门上怎么贴。一人半副的，两边两种字；头一回自己贴的，上联下联贴反了
	func _door() -> void:
		var bits := text.split("|")
		var two := pair
		var up: Array = [bits[0], kai]
		var down: Array = [bits[1], xing if two else kai]
		if swapped:
			var t := up
			up = down
			down = t
		var c := 1.0 - skill
		var long := 560.0
		strips = [
			[Vector2(92, 470) + Vector2(0, rng.randf_range(-26, 26) * c), Vector2(112, long), up[0], up[1], deg_to_rad(rng.randf_range(-3.2, 3.2) * c)],
			[Vector2(548, 470) + Vector2(0, rng.randf_range(-26, 26) * c), Vector2(112, long), down[0], down[1], deg_to_rad(rng.randf_range(-3.2, 3.2) * c)],
			[Vector2(320, 92), Vector2(400, 104), bits[2], kai, deg_to_rad(rng.randf_range(-2.4, 2.4) * c)],
		]

	## 一个字大概占整张多高
	func big() -> float:
		var n := text.length()
		match tag:
			"trace": return 0.42 if n <= 6 else 0.28
			"tie": return 0.18
			"couplet": return 0.12
			"fu": return 0.52
			"fan": return minf(0.38, 1.0 / n)
			"board": return minf(0.5, 1.6 / n)
			"scroll": return 0.36 if n <= 2 else 0.17 if n <= 8 else 0.11
		return 0.3


	## 扇面：圆心在底下，两条弧当中是纸
	func fan() -> Dictionary:
		return {"o": Vector2(size.x / 2.0, size.y + 210.0), "r0": 330.0, "r1": 720.0, "a": deg_to_rad(39.0)}


	# ------------------------------------------------ 底下那层
	class Back extends Control:
		var p: Page

		func _init(page: Page) -> void:
			p = page

		func _draw() -> void:
			var full := Rect2(Vector2.ZERO, size)
			match p.tag:
				"trace":
					_paper(full, Color("#f6efdc"))
					_grid()
				"tie":
					_paper(full, CREAM)
					var x := size.x - 70.0
					while x > 50.0:
						draw_line(Vector2(x, 46), Vector2(x, size.y - 46), Color(RED, 0.42), 1.6, true)
						x -= 116.0
					draw_rect(Rect2(38, 40, size.x - 76, size.y - 80), Color(RED, 0.55), false, 3.0)
				"couplet":
					_door()
				"fu":
					_wall(full)
					var r := size.x * 0.455
					var tilt := deg_to_rad(p.rng.randf_range(-4.0, 4.0) * (1.0 - p.skill))
					draw_set_transform(size / 2.0 + Vector2(5, 9), tilt)
					draw_colored_polygon(_diamond(r), Color(0.05, 0.03, 0.03, 0.30))
					draw_set_transform(size / 2.0, tilt)
					draw_colored_polygon(_diamond(r), RED)
					_flakes(r * 0.9, true)
					var rim := _diamond(r * 0.93)
					rim.append(rim[0])
					draw_polyline(rim, Color("#d9a441", 0.75), 3.0, true)
					draw_set_transform(Vector2.ZERO)
				"fan":
					_fan()
				"scroll":
					_scroll()
				"board":
					_board()
				"water":
					_ground()

		func _paper(r: Rect2, c: Color) -> void:
			draw_rect(r, c)
			for i in 260:   # 纸里的草筋
				var a := Vector2(p.rng.randf() * r.size.x, p.rng.randf() * r.size.y) + r.position
				draw_line(a, a + Vector2.from_angle(p.rng.randf() * TAU) * p.rng.randf_range(4, 16), Color(0.45, 0.33, 0.18, p.rng.randf_range(0.04, 0.13)), 1.0, true)

		func _wall(r: Rect2) -> void:
			draw_rect(r, Color("#6d4a33"))
			var x := 0.0
			while x < r.size.x:   # 门板一条一条的
				var w := p.rng.randf_range(92, 128)
				draw_rect(Rect2(x, 0, w, r.size.y), Color("#7a5439").darkened(p.rng.randf_range(0.0, 0.16)))
				for i in 9:
					var gx := x + p.rng.randf() * w
					draw_line(Vector2(gx, 0), Vector2(gx + p.rng.randf_range(-5, 5), r.size.y), Color(0.2, 0.11, 0.06, p.rng.randf_range(0.05, 0.16)), p.rng.randf_range(0.8, 2.2), true)
				draw_line(Vector2(x, 0), Vector2(x, r.size.y), Color(0.12, 0.06, 0.03, 0.55), 3.0)
				x += w

		func _diamond(r: float) -> PackedVector2Array:
			return PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])

		## 洒金：红纸上一点一点的金箔
		func _flakes(r: float, round_in := false, wide := Vector2.ZERO) -> void:
			for i in 90:
				var a := Vector2(p.rng.randf_range(-1, 1), p.rng.randf_range(-1, 1))
				if round_in and absf(a.x) + absf(a.y) > 1.0:
					continue
				a *= wide / 2.0 if wide != Vector2.ZERO else Vector2(r, r)
				var s := p.rng.randf_range(1.2, 4.2)
				draw_colored_polygon(PackedVector2Array([a, a + Vector2(s, s * 0.3), a + Vector2(s * 0.6, s)]), Color("#e6bd62", p.rng.randf_range(0.35, 0.85)))

		## 田字格，底下是描红的红字
		func _grid() -> void:
			for c: Dictionary in Ink.cells(p):
				var r := Rect2(c.at - Vector2(c.s, c.s) / 2.0, Vector2(c.s, c.s))
				draw_rect(r, Color(RED, 0.62), false, 2.2)
				for i in 13:
					var k := (i + 0.25) / 13.0
					var l: float = 0.5 / 13.0 * c.s
					draw_line(r.position + Vector2(k * c.s, c.s / 2.0), r.position + Vector2(k * c.s + l, c.s / 2.0), Color(RED, 0.35), 1.2)
					draw_line(r.position + Vector2(c.s / 2.0, k * c.s), r.position + Vector2(c.s / 2.0, k * c.s + l), Color(RED, 0.35), 1.2)
				if str(p.work.get("m", "")) in ["first", "sheet"] and p.skill < 0.8:
					Ink.glyph(self, p.kai, c.t, c.at, c.s * 0.86, Color(0.88, 0.30, 0.24, 0.62))

		func _door() -> void:
			var green := Color("#3e6b57") if str(p.work.get("by", "qing")) == "qing" else Color("#7d3b34")
			draw_rect(Rect2(Vector2.ZERO, size), Color("#cfc4ad"))            # 白灰墙，底下一截墙裙
			draw_rect(Rect2(0, 560, size.x, 240), Color("#8fa796"))
			for i in 200:
				draw_circle(Vector2(p.rng.randf() * size.x, p.rng.randf() * size.y), p.rng.randf_range(0.8, 3.4), Color(0.3, 0.25, 0.18, 0.07))
			draw_rect(Rect2(154, 150, 332, 660), Color("#4a3a2c"))
			draw_rect(Rect2(170, 166, 300, 640), green)
			for y: float in [196.0, 420.0, 640.0]:
				var h := 194.0 if y < 600.0 else 200.0
				draw_rect(Rect2(198, y, 244, h), green.darkened(0.22))
				draw_rect(Rect2(206, y + 8, 228, h - 8), green.lightened(0.07))
			draw_circle(Vector2(448, 512), 11, Color("#c9a24a"))
			draw_circle(Vector2(445, 509), 4, Color("#f4dc9a"))
			for s: Array in p.strips:
				draw_set_transform(s[0] + Vector2(4, 6), s[4])
				draw_rect(Rect2(-s[1] / 2.0, s[1]), Color(0, 0, 0, 0.24))
				draw_set_transform(s[0], s[4])
				draw_rect(Rect2(-s[1] / 2.0, s[1]), RED.lerp(Color("#c2321f"), p.rng.randf()))
				_flakes(0.0, false, s[1])
				draw_rect(Rect2(-s[1] / 2.0 + Vector2(6, 6), s[1] - Vector2(12, 12)), Color("#d9a441", 0.45), false, 1.8)
			draw_set_transform(Vector2.ZERO)

		func _fan() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#5b4433"))
			for i in 60:
				var y := p.rng.randf() * size.y
				draw_line(Vector2(0, y), Vector2(size.x, y + p.rng.randf_range(-9, 9)), Color(0.18, 0.11, 0.07, p.rng.randf_range(0.05, 0.2)), p.rng.randf_range(1, 3), true)
			var f := p.fan()
			var n := 26
			for shadow in [true, false]:
				var o: Vector2 = f.o + (Vector2(8, 14) if shadow else Vector2.ZERO)
				for i in n:   # 一折一折，一明一暗
					var a0: float = -PI / 2.0 - f.a + 2.0 * f.a * i / n
					var a1: float = -PI / 2.0 - f.a + 2.0 * f.a * (i + 1) / n
					var u := Vector2.from_angle(a0)
					var v := Vector2.from_angle(a1)
					draw_colored_polygon(PackedVector2Array([o + u * f.r0, o + u * f.r1, o + v * f.r1, o + v * f.r0]),
						Color(0, 0, 0, 0.30) if shadow else Color("#f4ecd8").darkened(0.075 if i % 2 == 0 else 0.0))
					if not shadow:
						draw_line(o + u * (f.r0 - 200.0), o + u * f.r0, Color("#8a5a35"), 9.0, true)
						draw_line(o + u * f.r0, o + u * f.r1, Color(0.42, 0.32, 0.2, 0.28), 1.4, true)
			for a: float in [-PI / 2.0 - f.a, -PI / 2.0 + f.a]:
				var u := Vector2.from_angle(a)
				draw_line(f.o + u * (f.r0 - 200.0), f.o + u * f.r1, Color("#6b3f22"), 15.0, true)

		func _scroll() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#d8cfbb"))
			for i in 220:
				draw_circle(Vector2(p.rng.randf() * size.x, p.rng.randf() * size.y), p.rng.randf_range(0.8, 3.0), Color(0.35, 0.3, 0.2, 0.06))
			var r := Rect2(54, 40, size.x - 108, size.y - 92)
			draw_rect(Rect2(r.position + Vector2(9, 12), r.size), Color(0, 0, 0, 0.20))
			draw_rect(r, Color("#8d9a86"))                       # 绫子的裱边，压着暗花
			var y := r.position.y + 14.0
			while y < r.end.y - 6.0:
				var x := r.position.x + (14.0 if int(y / 22.0) % 2 == 0 else 25.0)
				while x < r.end.x - 6.0:
					draw_circle(Vector2(x, y), 3.6, Color("#a5b09c", 0.75))
					x += 22.0
				y += 22.0
			_paper(Rect2(r.position + Vector2(30, 92), r.size - Vector2(60, 168)), CREAM)
			for e: float in [r.position.y - 5.0, r.end.y - 5.0]:   # 天杆地轴
				draw_rect(Rect2(r.position.x - 6, e, r.size.x + 12, 15), Color("#5a3622"))
				if e > 300.0:
					for x: float in [r.position.x - 26, r.end.x + 6]:
						draw_rect(Rect2(x, e - 3, 20, 21), Color("#2e2320"))
			draw_line(Vector2(size.x / 2.0, 0), Vector2(r.position.x + 90, r.position.y), Color("#7a6a52"), 2.0, true)
			draw_line(Vector2(size.x / 2.0, 0), Vector2(r.end.x - 90, r.position.y), Color("#7a6a52"), 2.0, true)

		func _board() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#a4553f"))       # 砖墙
			for row in 14:
				var x := -40.0 if row % 2 else -4.0
				while x < size.x:
					draw_rect(Rect2(x, row * 33.0, 72, 29), Color("#9c4f3a").lerp(Color("#b86a50"), p.rng.randf()))
					x += 76.0
			var r := Rect2(58, 62, size.x - 116, size.y - 132)
			draw_rect(Rect2(r.position + Vector2(10, 16), r.size), Color(0, 0, 0, 0.36))
			draw_rect(r, Color("#8a5a2b"))
			draw_rect(r.grow(-9), Color("#c08a3e"))
			draw_rect(r.grow(-15), Color("#1d1512"))
			for i in 46:
				var y := r.position.y + 18 + p.rng.randf() * (r.size.y - 36)
				draw_line(Vector2(r.position.x + 18, y), Vector2(r.end.x - 18, y + p.rng.randf_range(-5, 5)), Color(0.42, 0.27, 0.16, p.rng.randf_range(0.05, 0.22)), p.rng.randf_range(0.8, 2.4), true)

		func _ground() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#8d887c"))
			var s := 160.0
			for i in 4:
				for j in 6:
					var r := Rect2(j * s + 2, i * s - 20 + 2, s - 4, s - 4)
					draw_rect(r, Color("#aaa496").lerp(Color("#bdb6a5"), p.rng.randf()).darkened(p.rng.randf() * 0.06))
					for k in 34:
						draw_circle(r.position + Vector2(p.rng.randf(), p.rng.randf()) * r.size, p.rng.randf_range(0.7, 2.6), Color(0.28, 0.26, 0.22, p.rng.randf_range(0.05, 0.22)))


	# ------------------------------------------------ 字
	class Ink extends Control:
		var p: Page

		func _init(page: Page) -> void:
			p = page

		## 一个字，中心摆在 at
		static func glyph(on: CanvasItem, font: Font, t: String, at: Vector2, s: float, c: Color, fat := 0.0) -> void:
			var px := int(s)
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var o := at + Vector2(-w / 2.0, (font.get_ascent(px) - font.get_descent(px)) / 2.0)
			if fat > 0.0:   # 行书、草书的底子细，笔按下去一点
				on.draw_string_outline(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(1, roundi(s * fat)), c)
			on.draw_string(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

		## 田字格一格一格在哪儿
		static func cells(page: Page) -> Array:
			var n := page.text.length()
			var cols := 4 if n > 6 else 3
			var rows := ceili(float(n) / cols)
			var s := minf((page.size.x - 60.0) / cols, (page.size.y - 60.0) / rows)
			var o := (page.size - Vector2(cols, rows) * s) / 2.0
			var out := []
			for i in cols * rows:
				out.append({"at": o + (Vector2(i % cols, i / cols) + Vector2(0.5, 0.5)) * s, "s": s, "t": page.text[i] if i < n else ""})
			return out

		## 写一个字：手生的有大有小、东倒西歪。i、n 是第几个：越往后墨越少，手生的越写越挤
		func put(font: Font, t: String, at: Vector2, s: float, i: int, n: int, base := Transform2D.IDENTITY, lay := 0.0) -> void:
			if t == "":
				return
			var c := 1.0 - p.skill
			var g := p.rng
			var turn := lay + deg_to_rad(g.randf_range(-13.0, 13.0) * c * c + g.randf_range(-1.6, 1.6))
			var big := s * (1.0 + g.randf_range(-0.17, 0.15) * c + (0.10 - 0.24 * float(i) / maxf(1.0, n - 1.0)) * c * c)
			var off := Vector2(g.randf_range(-1, 1), g.randf_range(-1, 1)) * s * 0.085 * c
			draw_set_transform_matrix(base * Transform2D(turn, at + off))
			# 一笔墨写三四个字，写到末了见飞白；写行草的更干
			var spent := fmod(float(i) + g.randf() * 0.6, 4.0) / 4.0
			var dry := spent * (0.62 if font == p.cao else 0.5)
			glyph(self, font, t, Vector2.ZERO, big, Color(1.0, clampf(dry * smoothstep(0.1, 0.7, p.skill), 0.0, 1.0), 0.0), 0.030 if font == p.cao else 0.018 if font == p.xing else 0.0)
			draw_set_transform_matrix(Transform2D.IDENTITY)

		## 落款的印：自己名字里的两个字，白文
		func seal(at: Vector2, s: float) -> void:
			var who := str(p.names.get(str(p.work.get("by", "qing")), ""))
			who = who.right(2) if who != "" else "同岁"
			draw_set_transform(at, deg_to_rad(p.rng.randf_range(-4, 4)))
			draw_rect(Rect2(-s / 2.0, -s / 2.0, s, s), Color(0, 0, 1))
			draw_rect(Rect2(-s / 2.0 + 4, -s / 2.0 + 4, s - 8, s - 8), Color.BLACK, false, 1.6)
			var font: Font = ThemeDB.fallback_font if not ResourceLoader.exists(SEAL) else load(SEAL)
			for i in who.length():
				glyph(self, font, who[i], Vector2(0, (i - (who.length() - 1) / 2.0) * s * 0.42), s * (0.42 if who.length() > 1 else 0.7), Color.BLACK)
			draw_set_transform(Vector2.ZERO)

		func _draw() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
			var t := p.text
			var n := t.length()
			match p.tag:
				"trace":
					var all := cells(p)
					for i in n:
						put(p.kai, t[i], all[i].at, all[i].s * 0.86, i, n)
				"tie":
					var font := p.xing if p.skill > 0.72 else p.kai
					var rows := ceili(n / 2.0) if n <= 8 else 6
					var s := minf(150.0, (size.y - 130.0) / rows)
					for i in n:
						put(font, t[i], Vector2(size.x - 128.0 - 232.0 * (i / rows), 66.0 + s * (i % rows + 0.5)), s * 0.98, i, n)
					seal(Vector2(98, size.y - 98), 62)
				"couplet":
					for s: Array in p.strips:
						var word: String = s[2]
						var flat: bool = s[1].x > s[1].y
						var k: float = (s[1].x if flat else s[1].y) - 26.0
						for i in word.length():
							var d: float = ((i + 0.5) / word.length() - 0.5) * k
							put(s[3], word[i], Vector2(d, 0) if flat else Vector2(0, d), minf(minf(s[1].x, s[1].y) * 0.98, k / word.length() * 1.10), i, word.length(), Transform2D(s[4], s[0]))
				"fu":
					put(p.kai, t, size / 2.0, size.x * 0.52, 0, 1)
					if p.skill > 0.45:
						seal(size / 2.0 + Vector2(size.x * 0.17, size.x * 0.225), 46)
				"fan":
					var f := p.fan()
					var span: float = f.a * (1.62 if n > 3 else 1.0)
					for i in n:
						var a: float = -PI / 2.0 + span * ((i + 0.5) / n - 0.5)
						put(p.xing if p.skill > 0.4 else p.kai, t[i], f.o + Vector2.from_angle(a) * lerpf(f.r0, f.r1, 0.56), minf(215.0, 610.0 * span / n), i, n, Transform2D.IDENTITY, a + PI / 2.0)
					var e: float = -PI / 2.0 + f.a * 0.86
					seal(f.o + Vector2.from_angle(e) * lerpf(f.r0, f.r1, 0.24), 50)
				"scroll":
					var r := Rect2(84, 132, size.x - 168, size.y - 260)
					var cols := 1 if n <= 4 else 2 if n <= 10 else 3
					var rows := ceili(float(n) / cols)
					var s := minf(r.size.y / rows, r.size.x / cols * (0.98 if cols > 1 else 0.92))
					var font := p.cao if p.skill > 0.62 and n > 1 else p.xing if p.skill > 0.42 and n > 1 else p.kai
					for i in n:
						var x := r.get_center().x if cols == 1 else r.end.x - r.size.x / cols * (i / rows + 0.5)
						put(font, t[i], Vector2(x, r.get_center().y + (i % rows - (rows - 1) / 2.0) * (r.size.y / rows if n > 2 else s)), s * (1.0 if font == p.kai else 1.12), i, n)
					seal(Vector2(r.position.x + 34, r.end.y - 6), 52)
				"board":
					var k := (size.x - 220.0) / n
					for i in n:
						put(p.kai, t[i], Vector2(110.0 + k * (i + 0.5), size.y / 2.0 - 5.0), minf(k * 1.02, 236.0), i, n)
				"water":
					for i in n:   # 头一个字已经快干了
						var s := minf(size.x / n * 0.98, 330.0)
						var x := size.x / 2.0 + (i - (n - 1) / 2.0) * s
						draw_set_transform(Vector2(x, size.y / 2.0 + p.rng.randf_range(-14, 14)), deg_to_rad(p.rng.randf_range(-6, 6)))
						glyph(self, p.kai, t[i], Vector2.ZERO, s, Color(1.0, clampf(0.92 - 1.25 * float(i) / maxf(1.0, n - 1.0), 0.0, 1.0), 0.0))
					draw_set_transform(Vector2.ZERO)

