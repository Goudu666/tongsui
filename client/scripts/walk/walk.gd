extends Node3D
## 能自由走的灰盒子（docs/WALK.md）：城（city.gd）、我和 TA（walker.gd）、跟在身后的镜头（follow_cam.gd）、
## 两台手机直连（link.gd）、屏幕上的摇杆按钮（hud.gd）、这台手机跑得怎么样（meter.gd）。
## 和现在的横版各是各的：另一个入口（scenes/walk.tscn）、另一个安装包，不连服务器、不碰存档。

const Map := preload("res://scripts/walk/map.gd")
const City := preload("res://scripts/walk/city.gd")
const Walker := preload("res://scripts/walk/walker.gd")
const Cam := preload("res://scripts/walk/follow_cam.gd")
const Link := preload("res://scripts/walk/link.gd")
const Mate := preload("res://scripts/walk/mate.gd")
const Pilot := preload("res://scripts/walk/pilot.gd")
const Folk := preload("res://scripts/walk/folk.gd")
const Meter := preload("res://scripts/walk/meter.gd")
const Hud := preload("res://scripts/walk/hud.gd")
const Menu := preload("res://scripts/walk/menu.gd")
const Ink := preload("res://scripts/world3d/sky3d.gd")
const P := preload("res://scripts/ui/palette.gd")

const NAMES := {"qing": "小满", "mei": "阿蘅"}
const STAGES := ["childhood", "young", "old"]
const VOICE := {"childhood": "child", "young": "young", "old": "old"}
const LINES := 864.0              ## 3D 最多画多少行（再细手机发烫，字和按钮不受影响）
const LOD := 3.0                  ## 减面许挪几个像素
const HEAVY := {"hair": 0.45, "cloth": 0.8}
const FIG_LAYER := 2
const CLOSE := 2.6                ## 多近牵得着
## 三个时辰的光：从横版的调色（stage3d.palette_at、look3d）里抄出来的三份，夜里提亮了一档
const LIGHT := [
	{"key": "#ffecc4", "shade": "#8d86b0", "sky": ["#3f78bd", "#8fb2cf", "#eadcbb", "#fbf0d8", "#9a92bd"], "dir": Vector3(0.50, -0.70, -0.50), "rim": Color(1.0, 0.89, 0.68), "rim_e": 0.55, "night": 0.0, "low": 0.17, "skin": [Vector3(1.0, 0.493, 0.415), Vector3(0.572, 0.026, 0.0)]},
	{"key": "#f8b876", "shade": "#665892", "sky": ["#352957", "#a43c5b", "#eb9044", "#e69f62", "#502958"], "dir": Vector3(-0.89, -0.30, -0.36), "rim": Color(0.98, 0.75, 0.49), "rim_e": 1.05, "night": 0.35, "low": 1.0, "skin": [Vector3(0.757, 0.426, 0.0), Vector3(0.492, 0.329, 0.0)]},
	{"key": "#6d7cb8", "shade": "#3b3763", "sky": ["#14122a", "#1f1d42", "#37366e", "#2f2e60", "#1a1836"], "dir": Vector3(-0.62, -0.72, -0.36), "rim": Color(0.58, 0.66, 0.94), "rim_e": 0.75, "night": 1.0, "low": 1.0, "skin": [Vector3(0.92, 0.48, 0.6), Vector3(0.607, 0.331, 0.184)]},
]

var city: Node3D
var me: CharacterBody3D
var ta: CharacterBody3D
var cam: Camera3D
var link: RefCounted
var mate: RefCounted
var folk: Node3D
var meter: RefCounted
var hud: Control
var menu: Control
var opts := {"role": 0, "stage": 0, "light": 0, "pace": 0, "cam": 1, "away": 1, "fps": 0, "heavy": 0, "folk": 1, "mate": 0}
var quiet := false                ## 单测、拍图：不出声、不改窗口
var auto := Vector2.INF           ## 替人推摇杆（单测、拍图）

var _pilot: RefCounted
var _sun: DirectionalLight3D
var _rim: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial
var _kite: Node3D
var _ring: MeshInstance3D
var _ring_t := 0.0
var _applied := {"stage": 0, "light": -1}
var _seen := {"call_n": -1, "climb_n": -1}
var _call_n := 0
var _climb_n := 0
var _climb_at := 0
var _climb_fwd := true
var _side := 1.0                  ## 牵着的时候跟着走的那个在领路的哪一边
var _tie := Vector2.ZERO          ## 跟着走的那个相对领路的：（往左多少, 往后多少）
var _tie_face := 0.0
var _tied := false
var _led := false                 ## 上一帧是不是我领着
var _ease := Vector3.ZERO         ## TA 的位置换了个来处，差的那一截慢慢化掉
var _src := ""
var _said := {"qing": 0.0, "mei": 0.0}
var _reply := -1.0
var _pacing := false              ## 正在看栏杆那一处：自己在后头来回走
var _voice := {}
var _steps: Array[AudioStreamPlayer3D] = []
var _step_n := 0
var _fine := {}                   ## 每个人的网格放粗到几成
var _t := 0.0


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("g_wet", 0.0)
	RenderingServer.global_shader_parameter_set("g_snow", 0.0)
	Engine.physics_ticks_per_second = 30      # 墙和地都不动，走路在每一帧里自己算
	_flags()
	city = City.new()
	add_child(city)
	city.build()
	_lights()
	meter = Meter.new()
	link = Link.new()
	link.met.connect(_met)
	link.gone.connect(func() -> void: hud.toast("TA 那边断了，正接着找"))
	link.clash.connect(func() -> void: _be(1 - int(opts.role)))
	me = _walker(_role(0), Map.HOME[_role(0)])
	ta = _walker(_role(1), (Map.P["院门"] if _role(0) == "mei" else Map.P["小洋楼门"]) as Vector2)
	_partner()
	mate = Mate.new(city)
	_pilot = Pilot.new(city)
	folk = Folk.new()
	add_child(folk)
	folk.build(city)
	cam = Cam.new()
	add_child(cam)
	me.face = PI if _role(0) == "mei" else 0.0
	_marks()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	menu = Menu.new()
	layer.add_child(menu)
	hud.tapped.connect(_tap)
	hud.dragged.connect(func(by: Vector2) -> void:
		_pacing = false
		cam.drag(by))
	hud.pressed.connect(_press)
	menu.picked.connect(_pick)
	menu.shut.connect(func() -> void: hud.shut = false)
	cam.current = true
	if not quiet:
		var h := float(DisplayServer.window_get_size().y)
		get_viewport().scaling_3d_scale = clampf(LINES / maxf(h, 1.0), 0.4, 1.0)
	get_viewport().msaa_3d = Viewport.MSAA_2X
	get_viewport().use_occlusion_culling = true
	get_viewport().mesh_lod_threshold = LOD
	for k: String in opts:
		_apply(k)
	_dress(true)
	_join_flags()
	cam.snap(me)
	hud.toast("左手拖着走，右手转着看，点一下地就走过去", 6.0)


## 两份一起开在一台电脑上试联机：--walk-port= --walk-peer=地址:端口 --walk-role=mei --walk-net=晚,抖,丢
func _flags() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--walk-role=mei":
			opts.role = 1


func _join_flags() -> void:
	var port := Link.PORT
	var to := []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--walk-port="):
			port = int(a.get_slice("=", 1))
		elif a.begins_with("--walk-peer="):
			to = [a.get_slice("=", 1).get_slice(":", 0), int(a.get_slice(":", 1))]
		elif a.begins_with("--walk-net="):
			var n := a.get_slice("=", 1).split_floats(",")
			link.weather = {"lag": n[0], "jitter": n[1], "loss": n[2]}
	if not to.is_empty():
		link.open(port, to)


func _role(i: int) -> String:
	return ["qing", "mei"][(int(opts.role) + i) % 2]


func _walker(role: String, at: Vector2) -> CharacterBody3D:
	var w := Walker.new()
	add_child(w)
	w.setup(role, STAGES[opts.stage], Map.to3(at))
	w.step = _step
	return w


func _partner() -> void:
	me.fig.partner = ta.fig
	ta.fig.partner = me.fig


func _lights() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_sky = Ink.material()
	_env.sky = Sky.new()
	_env.sky.sky_material = _sky
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 42.0
	_sun.shadow_blur = 2.0
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 1.2
	add_child(_sun)
	_rim = DirectionalLight3D.new()
	_fill = DirectionalLight3D.new()
	for l: DirectionalLight3D in [_rim, _fill]:
		l.light_cull_mask = FIG_LAYER
		add_child(l)


## TA 头顶上空飘着的那只风筝（隔着墙、隔着楼也看得见）；点地走的那个圈
func _marks() -> void:
	_kite = Node3D.new()
	add_child(_kite)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(P.role_color(ta.role), 1.0)
	for q: Array in [[Vector3(0, 0.95, 0), Vector3(0.7, 0.2, 0), Vector3(-0.7, 0.2, 0), 1.0], [Vector3(-0.7, 0.2, 0), Vector3(0.7, 0.2, 0), Vector3(0, -1.0, 0), 0.82], [Vector3(-0.12, -1.0, 0), Vector3(0.12, -1.0, 0), Vector3(0.05, -2.4, 0), 0.7]]:
		st.set_color(Color(c * float(q[3]), 1.0))
		st.set_normal(Vector3.BACK)
		for i in 3:
			st.add_vertex(q[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.ignore_occlusion_culling = true
	mi.scale = Vector3.ONE * 1.3
	_kite.add_child(mi)
	_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.30
	t.outer_radius = 0.38
	t.rings = 24
	t.ring_segments = 4
	_ring.mesh = t
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = P.PAPER_HI
	_ring.material_override = rm
	_ring.scale.y = 0.15
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	if quiet:
		return
	for w: CharacterBody3D in [me, ta]:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 9.0
		v.max_distance = 140.0
		v.volume_db = 2.0
		w.add_child(v)
		_voice[w] = v
	for i in 4:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 2.4
		a.max_distance = 18.0
		a.volume_db = -10.0
		add_child(a)
		_steps.append(a)


# ---------- 选项 ----------

func _pick(key: String, i: int) -> void:
	match key:
		"role":
			_be(i)
		"link":
			if link.on:
				link.close()
				_src = ""
				hud.toast("不找了")
			else:
				menu.note("找着呢……" if link.open() else "这个口子被占了，把游戏关掉重开一下")
		"aim":
			if not link.on:
				link.open()
			menu.note("照这串数去找了" if link.aim(menu.typed()) else "这串数不对：填 TA 屏幕上那串的最后一截就行")
		"rail":
			_look_rail()
			menu.close()
		"home":
			_let_go()
			_pilot.stop()
			_pacing = false
			cam.fixed = {}
			me.jump(Map.to3(Map.HOME[me.role]))
			cam.snap(me)
			menu.close()
		"copy":
			var text: String = meter.report(_state_line())
			DisplayServer.clipboard_set(text)
			hud.toast("抄好了，贴到聊天里就行")
			menu.close()
		_:
			opts[key] = i
			if key in ["stage", "light"]:
				link.put(key, i)
			_apply(key)


func _apply(key: String) -> void:
	var i := int(opts[key])
	match key:
		"cam":
			cam.auto = [0.0, 0.75, 1.5][i]
		"away":
			cam.away = [0.8, 1.0, 1.3][i]
		"pace":
			Walker.slow = i == 1
		"fps":
			if not quiet:
				Engine.max_fps = [30, 60][i]
				meter.mark("换成 %d 帧" % [30, 60][i])
		"heavy":
			city.heavy(i == 1)
			meter.mark(["灰盒子", "像真街那么重"][i])
		"folk":
			folk.count([0, 4, 8][i])
			_dress(true)
		"mate":
			_show_ta()


func _state_line() -> String:
	return "%s，%s，%s，街坊 %d 个，%s" % [["灰盒子", "像真街那么重"][opts.heavy], ["30 帧", "60 帧"][opts.fps], ["六岁", "二十岁", "七十五岁"][opts.stage], [0, 4, 8][opts.folk],
		"两台连着，来回 %.0f 毫秒，丢 %.0f%%" % [link.rtt, link.lost_share * 100.0] if link.linked else "没连"]


## 换人：我是谁，TA 就是另一个
func _be(i: int) -> void:
	if int(opts.role) == i and me.role == _role(0):
		return
	opts.role = i
	menu.now.role = i
	for q: Array in [[me, _role(0)], [ta, _role(1)]]:
		q[0].role = q[1]
		q[0].grow(STAGES[opts.stage], LIGHT[opts.light].skin)
	_partner()
	_dress(true)
	_kite.queue_free()
	_ring.queue_free()
	var keep := quiet
	quiet = true
	_marks()
	quiet = keep


## 几岁、什么时辰：两台手机共用一份（link.shared），谁后改听谁的
func _sync_shared() -> void:
	opts.stage = clampi(int(link.shared.stage), 0, 2)
	opts.light = clampi(int(link.shared.light), 0, 2)
	if _applied.stage != opts.stage:
		_applied.stage = opts.stage
		for w: CharacterBody3D in [me, ta]:
			w.grow(STAGES[opts.stage], LIGHT[opts.light].skin)
		_partner()
		_dress(true)
		meter.mark(["六岁", "二十岁", "七十五岁"][opts.stage])
	if _applied.light != opts.light:
		_dress(false)


func _dress(all: bool) -> void:
	_applied.light = int(opts.light)
	var l: Dictionary = LIGHT[opts.light]
	var key := Color(l.key)
	var shade := Color(l.shade)
	_sun.light_color = Color(maxf(key.r - shade.r, 0.0), maxf(key.g - shade.g, 0.0), maxf(key.b - shade.b, 0.0))
	_sun.look_at_from_position(Vector3.ZERO, l.dir, Vector3.UP)
	_env.ambient_light_color = shade
	_rim.light_color = l.rim
	_rim.light_energy = l.rim_e
	_fill.visible = float(l.night) > 0.5
	_fill.light_color = Color(1.0, 0.86, 0.74)
	_fill.light_energy = 0.42
	for i in 5:
		_sky.set_shader_parameter(["zenith", "mid", "horizon", "cloud_col", "cloud_shadow"][i], Color(l.sky[i]))
	_sky.set_shader_parameter("sun_dir", -(l.dir as Vector3).normalized())
	_sky.set_shader_parameter("disc_r", lerpf(0.022, 0.05, float(l.low)))
	_sky.set_shader_parameter("disc_col", Color("#f6f1e6").lerp(Color("#ffdf8c"), 1.0 if opts.light == 1 else 0.0))
	_sky.set_shader_parameter("night_k", 1.0 if opts.light == 2 else 0.0)
	_sky.set_shader_parameter("cloud_amt", 0.32)
	_sky.set_shader_parameter("sky_height", 0.42)
	RenderingServer.global_shader_parameter_set("g_night", l.night)
	city.air(Color(l.sky[2]).lerp(Color(l.sky[1]), 0.35), l.night)
	if all:
		for n: Node in ([me.fig, ta.fig] + folk.figs()):
			n.sunlit(l.skin)
			for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).layers |= FIG_LAYER
				if not g.has_meta("lod"):        # 发片一档一档差三四万面，镜头挪半步就跳一档，提前放粗
					g.set_meta("lod", (g as GeometryInstance3D).lod_bias * float(HEAVY.get(str(g.name), 1.0)))
			_fine.erase(n)
	else:
		for n: Node in ([me.fig, ta.fig] + folk.figs()):
			n.sunlit(l.skin)


# ---------- 按钮 ----------

func _press(id: String) -> void:
	match id:
		"menu":
			opts.merge({}, true)
			menu.open(opts)
			hud.shut = true
		"call":
			shout()
		"hold":
			if int(link.shared.held) > 0:
				_let_go()
				hud.toast("松开了")
			elif _close():
				grab(true)
		"swap":
			grab(not _i_lead())
		"act":
			climb()


func shout() -> void:
	_call_n = (_call_n + 1) % 256
	_sound(me)
	if not link.linked and opts.mate == 0:
		_reply = 0.9


func _sound(w: CharacterBody3D) -> void:
	w.call_t = 0.0
	_said[w.role] = 2.6
	if _voice.has(w):
		_voice[w].stream = load("res://audio/songs/%s_call_%s.ogg" % [VOICE[w.stage], w.role])
		_voice[w].play()


func grab(i_lead: bool) -> void:
	link.put("held", (1 if me.role == "qing" else 2) if i_lead else (2 if me.role == "qing" else 1))


func _let_go() -> void:
	if int(link.shared.held) > 0:
		link.put("held", 0)


func _i_lead() -> bool:
	return int(link.shared.held) == (1 if me.role == "qing" else 2)


func _close() -> bool:
	return ta.visible and me.position.distance_to(ta.position) < CLOSE and me.climbing.is_empty() and ta.climbing.is_empty()


## 跟前有没有能翻的：{say, ok, c, fwd}
func _reach() -> Dictionary:
	if not me.climbing.is_empty():
		return {}
	var r: Array = Walker.reach(me.position)
	if r.is_empty():
		return {}
	var c: Dictionary = r[0]
	if not me.stage in c.ages:
		return {"say": c.cant, "ok": false, "c": c, "fwd": r[1], "why": "这个岁数过不去"}
	if int(c.need) > 1 and r[1] and not (ta.visible and ta.position.distance_to(me.position) < 5.5):
		return {"say": "太高了", "ok": false, "c": c, "fwd": r[1], "why": "一个人上不去，喊 TA 过来搭把手"}
	var down: bool = not r[1] and c.kind in ["high", "ladder"]
	return {"say": "下去" if down else ("上楼" if c.kind == "stairs" and not r[1] else ("下楼" if c.kind == "stairs" else c.say)), "ok": true, "c": c, "fwd": r[1]}


func climb() -> void:
	var r := _reach()
	if r.is_empty():
		return
	if not r.ok:
		hud.toast(r.why)
		return
	_let_go()
	_pilot.stop()
	me.start_climb(r.c, r.fwd)
	_climb_n = (_climb_n + 1) % 256
	_climb_at = Map.CLIMBS.find(r.c)
	_climb_fwd = r.fwd
	if not link.linked and opts.mate == 0:
		mate.after(r.c, r.fwd, ta)


## 点一下地：从镜头往那儿看过去，落在哪就走去哪
func _tap(at: Vector2) -> void:
	if int(link.shared.held) > 0 and not _i_lead():
		hud.toast("TA 领着呢，放手才能自己走")
		return
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 90.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not cam.fixed.is_empty():
		return
	walk_to(Map.flat(hit.position + hit.normal * 0.4))


func walk_to(p: Vector2) -> bool:
	if not _pilot.set_off(me.position, p):
		return false
	_ring.position = Map.to3(_pilot.way[-1], me.position.y + 0.04)
	_ring_t = 1.0
	return true


## 看栏杆：镜头停在街这边，我在竖条后头来回走。推一下摇杆就回去
func _look_rail() -> void:
	_let_go()
	cam.fixed = {"eye": Map.to3(Vector2(Map.FENCE.eye.x, Map.FENCE.eye.z), Map.FENCE.eye.y), "at": Map.to3(Vector2(Map.FENCE.eye.x, 9.3), 1.15)}
	me.jump(Map.to3(Vector2(Map.FENCE.eye.x - 2.5, Map.FENCE.walk_from.y)))
	_pacing = true
	hud.toast("看栏杆后头的人身上有没有掉格子、马赛克。推一下摇杆就回去", 7.0)


# ---------- 每一帧 ----------

func _met(_q: Dictionary) -> void:
	_seen = {"call_n": link.peer.call_n, "climb_n": link.peer.climb_n}
	hud.toast("连上了，对面是%s" % NAMES[_role(1)])
	menu.close()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_t += delta
	if _t < 0.1:
		return               # 头两帧墙还没进物理世界
	_sync_shared()
	_net(delta)
	_move(delta)
	_show_ta()
	cam.track(me, delta, hud.turning)
	me.fig.visible = not cam.close
	for n: Node3D in [me.fig, ta.fig] + folk.figs():
		_thin(n)
	# 别人贴到镜头跟前、落到镜头旁边和身后，先不画：不然一片衣服糊满屏，引擎还会给他换上最细的网格
	var look := Vector3(sin(cam.yaw), 0.0, cos(cam.yaw)) if cam.fixed.is_empty() else -cam.basis.z
	for n: Node3D in [ta.fig] + folk.figs():
		n.visible = n.get_parent().visible and (n.position - cam.position).dot(look) > 0.75
	# 勾边的光总从人身后往镜头这边来，补脸的光总从镜头这边去：镜头转，它们跟着转
	var turn := Basis(Vector3.UP, cam.yaw - PI)
	_rim.basis = turn * Basis.looking_at(Vector3(0.66 * signf((turn.inverse() * -_sun.basis.z).x + 0.001), -0.42, 0.62).normalized(), Vector3.UP)
	_fill.basis = turn * Basis.from_euler(Vector3(-0.35, 0.25, 0.0))
	cam.clear_poles(city.thin, me.head())
	folk.tick(me.position, ta.position, delta)
	_feel()
	_paint(delta)


## 谁离镜头近，谁的网格就放粗：人占满一屏时引擎会换上最细的那份，一下多出三四十万面
func _thin(fig: Node3D) -> void:
	var deep := (fig.position - cam.position).dot(-cam.basis.z) - 0.25        # 引擎按「镜头前头多深」算远近，不是直线距离
	var k := snappedf(clampf(deep / 3.1, 0.08, 1.0), 0.08)
	if _fine.get(fig, -1.0) == k:
		return
	_fine[fig] = k
	for g: Node in fig.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).lod_bias = float(g.get_meta("lod", 1.0)) * k


func _net(delta: float) -> void:
	link.me = {"role": me.role, "pos": me.position, "yaw": me.face, "moving": me.pace > 0.35, "call_n": _call_n, "climb_n": _climb_n, "climb": _climb_at, "fwd": _climb_fwd}
	link.tick(delta)
	if not link.linked:
		return
	var q: Dictionary = link.peer
	if int(q.call_n) != int(_seen.call_n):
		_seen.call_n = q.call_n
		_sound(ta)
	if int(q.climb_n) != int(_seen.climb_n):
		_seen.climb_n = q.climb_n
		if int(q.climb) < Map.CLIMBS.size():
			ta.start_climb(Map.CLIMBS[q.climb], q.fwd)


func _stick() -> Vector2:
	var v: Vector2 = hud.stick
	if auto.is_finite():
		v = auto
	if v == Vector2.ZERO and not hud.shut:
		v = Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if v == Vector2.ZERO:
		return v
	# 屏幕上的方向换成城里的方向：往上推是镜头朝着的那边
	var f := Vector2(sin(cam.yaw), cos(cam.yaw))
	return f * -v.y + Vector2(-f.y, f.x) * v.x


func _move(delta: float) -> void:
	var held := int(link.shared.held)
	var want := _stick()
	if want.length() > 0.15:
		_pilot.stop()
		_pacing = false
		if not cam.fixed.is_empty():
			cam.fixed = {}
			cam.snap(me)
	if _pacing:
		if not _pilot.busy():
			var a: Vector2 = Map.FENCE.eye_a
			var b: Vector2 = Map.FENCE.eye_b
			_pilot.way = PackedVector2Array([a if Map.flat(me.position).distance_to(a) > Map.flat(me.position).distance_to(b) else b])
		want = _pilot.steer(me, delta, false)
	elif _pilot.busy():
		want = _pilot.steer(me, delta)
	if held > 0 and not (ta.visible and me.position.distance_to(ta.position) < 7.0 and ta.climbing.is_empty()):
		if not link.linked or _i_lead():
			_let_go()
		held = 0
	var i_lead := _i_lead()
	if held == 0:
		if _tied:
			_tied = false
			for w: CharacterBody3D in [me, ta]:
				w.fig.hand = ""
		me.go(want, delta)
		_ta_free(delta)
		return
	if not _tied or _led != i_lead:       # 刚牵上，或者换了人领
		_led = i_lead
		_start_tie(me if i_lead else ta, ta if i_lead else me)
	if i_lead:
		me.go(want, delta)
		_follow(me, ta, delta)
		_src = "tie"
	else:
		_ta_free(delta)
		_follow(ta, me, delta)


## TA 自己走：连着就照对方那边说的，没连就是陪着走的那个
func _ta_free(delta: float) -> void:
	if link.linked:
		var q: Dictionary = link.where()
		if q.is_empty():
			return
		if _src != "net":
			_ease = ta.position - q.pos if _src != "" and ta.position.distance_to(q.pos) < 4.0 else Vector3.ZERO
			_src = "net"
		_ease *= exp(-5.0 * delta)
		ta.put(q.pos + _ease, q.yaw, q.moving, delta)
		return
	_src = "mate"
	if opts.mate == 1 or not ta.visible:
		return
	if int(link.shared.held) > 0 and mate.mode != "lead":
		mate.lead(true)
	elif int(link.shared.held) == 0 and mate.mode == "lead":
		mate.lead(false)
	ta.go(mate.tick(me, ta, delta), delta)


func _start_tie(a: CharacterBody3D, b: CharacterBody3D) -> void:
	_tied = true
	_tie_face = a.face
	var d := b.position - a.position
	var left := Vector3(cos(a.face), 0, -sin(a.face))
	_tie = Vector2(d.dot(left), -d.dot(Vector3(sin(a.face), 0, cos(a.face))))
	_side = 1.0 if _tie.x >= 0.0 else -1.0
	_pilot.stop()
	mate.lead(not _i_lead())


## 牵着：领路的自己走，跟着的那个贴在旁边；两边都是墙就退到身后。两台手机各自照自己看见的那个领路人贴，不用等网
func _follow(a: CharacterBody3D, b: CharacterBody3D, delta: float) -> void:
	if a.pace > 0.3:
		_tie_face = rotate_toward(_tie_face, a.face, delta * 5.5)
	var left := Vector3(cos(_tie_face), 0, -sin(_tie_face))
	var back := -Vector3(sin(_tie_face), 0, cos(_tie_face))
	var wide: float = Walker.AGES[a.stage].wide
	var want := Vector2(wide * _side, 0.06)
	if _wall(a.position, left * _side, wide + 0.34):
		if not _wall(a.position, -left * _side, wide + 0.34):
			_side = -_side
			want.x = wide * _side
		else:
			want = Vector2(0.18 * _side, wide + 0.25)
	_tie = _tie.lerp(want, 1.0 - exp(-delta * 6.0))
	var at := a.position + left * _tie.x + back * _tie.y
	b.put(at, _tie_face, a.pace > 0.35, delta)
	var on := absf(_tie.x) > wide * 0.6 and _tie.length() < wide * 1.5
	a.fig.side = signf(_tie.x)
	b.fig.side = -signf(_tie.x)
	for w: CharacterBody3D in [a, b]:
		w.fig.hand = Walker.AGES[a.stage].hand if on else ""


func _wall(from: Vector3, dir: Vector3, far: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, from + Vector3.UP * 0.8 + dir * far, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _show_ta() -> void:
	if ta == null:
		return
	var on: bool = link.linked or (int(opts.mate) == 0 and not link.on) or (int(opts.mate) == 0 and _src == "mate")
	ta.visible = on
	ta.fig.visible = on


## 两个人离得近：眼睛看对方一眼
func _feel() -> void:
	for q: Array in [[me, ta], [ta, me]]:
		var a: CharacterBody3D = q[0]
		var b: CharacterBody3D = q[1]
		a.fig.mate = b.fig.position if ta.visible else Vector3.INF
		var to: Vector3 = b.position - a.position
		var near: float = 1.0 - smoothstep(2.0, 4.0, to.length())
		var gap := angle_difference(a.face, atan2(to.x, to.z))
		a.fig.look_partner = lerpf(a.fig.look_partner, clampf(gap / 1.2, -1.0, 1.0) * near if ta.visible and absf(gap) < 1.7 else 0.0, 0.08)


func _step(at: Vector3, run: bool) -> void:
	if _steps.is_empty() or at.distance_to(me.position) > 16.0:
		return
	var a := _steps[_step_n % _steps.size()]
	_step_n += 1
	a.stream = load("res://audio/sfx/step_%s_%d.ogg" % ["concrete" if at.y > 1.0 or absf(at.z - 4.0) < 13.0 else "brick", randi() % 5])
	a.position = at
	a.volume_db = -7.0 if run else -12.0
	a.pitch_scale = randf_range(0.94, 1.08) * (1.12 if me.stage == "childhood" else 1.0)
	a.play()


# ---------- 画 ----------

func _spot(p: Vector3) -> Dictionary:
	var sz: Vector2 = hud.size
	var behind := cam.is_position_behind(p)
	var at := cam.unproject_position(p)
	var pad := Rect2(Vector2.ZERO, sz).grow(-40.0)
	if not behind and pad.has_point(at):
		return {"at": at, "off": false}
	# 画面外头：照「从我这儿看过去在哪边」贴到屏幕边上
	var to := p - me.position
	var rel := angle_difference(cam.yaw, atan2(to.x, to.z))
	var dir := Vector2(-sin(rel), -cos(rel))
	var half := sz * 0.5 - Vector2(190, 150)
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	return {"at": sz * 0.5 + dir * k, "off": true}


func _paint(delta: float) -> void:
	if _reply > 0.0:
		_reply -= delta
		if _reply <= 0.0:
			_sound(ta)
			mate.called()
	hud.ta_name = NAMES[ta.role]
	hud.ta_col = P.role_color(ta.role)
	hud.near_ta = _close()
	var held := int(link.shared.held)
	hud.held = 0 if held == 0 else (1 if _i_lead() else 2)
	hud.act = _reach() if held == 0 or _i_lead() else {}
	hud.said = {}
	hud.arrow = {}
	for w: CharacterBody3D in [me, ta]:
		var left := maxf(float(_said[w.role]) - delta, 0.0)
		_said[w.role] = left
		if left <= 0.0 or not w.visible:
			continue
		var k := minf(left * 3.0, 1.0)
		var s := _spot(w.head() + Vector3.UP * 0.75)
		if not s.off:
			hud.said[w.role] = {"at": s.at, "text": NAMES["mei" if w.role == "qing" else "qing"] + "！" + ("  %d 米" % int(me.position.distance_to(ta.position)) if w == ta and me.position.distance_to(ta.position) > 12.0 else ""), "w": k}
		if w == ta:
			hud.arrow = {"at": s.at, "off": s.off, "far": me.position.distance_to(ta.position), "w": k}
	hud.black = 0.0
	if not me.climbing.is_empty() and me.climbing.c.kind == "stairs":
		hud.black = sin(PI * clampf(float(me.climbing.t) / 1.6, 0.0, 1.0)) * 1.4
	_kite.visible = ta.visible and me.position.distance_to(ta.position) > 7.0
	_kite.position = ta.position + Vector3(sin(_t * 0.7) * 0.8, 13.0 + sin(_t * 1.1) * 0.5, cos(_t * 0.5) * 0.6)
	_ring_t = maxf(_ring_t - delta * 0.4, 0.0) if _pilot.busy() else 0.0
	_ring.visible = _ring_t > 0.0 and not _pacing
	_ring.scale = Vector3(1, 0.15, 1) * (1.0 + 0.15 * sin(_t * 9.0))
	if meter.tick(delta):
		hud.top_line = meter.line()
		var net := ""
		if link.linked:
			net = "连着%s，来回 %.0f 毫秒" % [NAMES[ta.role], maxf(link.rtt, 0.0)]
		elif link.on:
			net = "正在同一个 Wi-Fi 里找 TA"
		hud.second_line = net
	if menu.visible:
		menu.note(_menu_note(), link.on and not link.linked)


func _menu_note() -> String:
	var out: String = meter.more() + "。"
	if link.linked:
		return out + "两台连着，来回 %.0f 毫秒，丢 %.0f%%。" % [link.rtt, link.lost_share * 100.0]
	if link.on:
		var a := Link.addresses()
		return out + ("这台手机没连 Wi-Fi，也没开热点。" if a.is_empty() else "正在找 TA：TA 那台也要连同一个 Wi-Fi（或者连这台开的热点），打开试走，按「两个人一起」。半分钟还没找着，就把这串数告诉 TA，填最后一截：%s" % "、".join(a))
	return out + "两台手机连同一个 Wi-Fi，或者一台开热点另一台连上，都按「两个人一起」就能碰面，不经过服务器。"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and menu != null:
		if menu.visible:
			menu.close()
		else:
			_press("menu")
