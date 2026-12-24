extends MeshInstance3D
## 贴在背上的那张纸（背后贴条，docs/PRANK.md）。只有使坏的那台手机上有：被贴的人那边收不到 ink，也就没有这块网格。
## 平常贴在后心，头发长的往下挪，让出发梢；背着画筒、吉他、书包的贴在那件东西上，跟着它荡。东西搁下了，纸就回到背上。
## 只粘着上沿：走起来下半截掀起来扇，侧着看也有一片白的。

const Ink := preload("res://scripts/ui/ink_line.gd")
const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/world3d/kit3d.gd")

const NAME := "back_note"
const W := 0.172                      ## 多宽，按身高算
const H := W * 640.0 / 1000.0
const PX := Vector2i(320, 206)
const UNDER_HAIR := 0.022             ## 离发梢多远，按身高算
const ARMS := ["sh_", "sb_", "el_", "eb_", "tw_", "hand_", "thumb", "index", "middle", "ring", "pinky"]
const PACK_TOP := 0.155               ## 双肩包上，纸的上沿离胸口多高，按身高算：正好在前兜上头
const ON_BAG := ["tube", "guitar", "stool"]  ## 背在背后的几样（bags3d.gd）：纸贴在它外头

var ink: Array = []
var _f: Node3D
var _bone := -1
var _back := Transform3D.IDENTITY     ## 贴在后心：骨头坐标
var _bag := Transform3D.IDENTITY      ## 贴在包上：包自己的坐标
var _on_bag := false
var _flap := 0.0
var _flap_v := 0.0
var _was := Vector3.INF
var _t := 0.0
var _slap := 1.0                      ## 刚贴上去：从大一圈落下来


## 照着 p_ink 贴上、换掉、揭掉。每帧都能叫，没变就什么也不做
static func sync(f: Node3D, p_ink: Array) -> void:
	var had: Node = f._skel.get_node_or_null(NAME) if f._skel != null else null
	if p_ink.is_empty() or f._skel == null:
		if had != null:
			had.name = "gone_note"
			had.queue_free()
		return
	if had == null:
		had = new()
		had.name = NAME
		f._skel.add_child(had)
		had._put(f)
	if had.ink != p_ink:
		had._paint(p_ink)


## 骨头坐标里的一点按身高算，网格先摊成竖着的一张：上沿在原点，正面朝后（-Z）
func _put(f: Node3D) -> void:
	_f = f
	mesh = _page(float(f.height) / float((f._skel as Node3D).scale.y))
	layers = 1 | 2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bone = f._skel.find_bone("chest")
	_back = _on_back()
	_process(0.0)


## 一张纸：往外鼓一点，不是一块板
static func _page(tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 6
	var ny := 5
	for iy in ny + 1:
		for ix in nx + 1:
			var u := float(ix) / nx
			var v := float(iy) / ny
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3((0.5 - u) * W, -v * H, -0.010 * (4.0 * u * (1.0 - u)) * 0.5 - 0.012 * v * v) * tall)
	for iy in ny:
		for ix in nx:
			var a := iy * (nx + 1) + ix
			for i: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()


## 从背后往前照，照到衣服最靠外的地方。top 是上沿的中点（绑定姿势、骨架坐标）
static func _lay(net: TriangleMesh, top: Vector2, tall: float, lift: float) -> Transform3D:
	var up := 0.0
	var low := 0.0
	var hits := []
	for iy in 5:
		var v := iy / 4.0
		var far := 0.0
		for ix in 5:
			var at := Vector3(top.x + (ix / 4.0 - 0.5) * W * tall * 0.8, top.y - v * H * tall, -1.5)
			var hit := net.intersect_ray(at, Vector3.BACK)
			if not hit.is_empty():
				far = minf(far, (hit.position as Vector3).z)
		if far < 0.0:
			hits.append([v, far])
	if hits.is_empty():
		return Transform3D(Basis.IDENTITY, Vector3(top.x, top.y, -0.1 * tall))
	up = hits[0][1]
	low = hits[-1][1]
	var out := 0.0
	for q: Array in hits:
		out = minf(out, float(q[1]) - lerpf(up, low, q[0]))
	var tilt := atan2(up - low, H * tall)
	return Transform3D(Basis(Vector3.RIGHT, clampf(tilt, -0.25, 0.45)), Vector3(top.x, top.y, up + out - lift * tall))


## 衣服躯干那几块面，绑定姿势
static func _torso(mi: MeshInstance3D) -> TriangleMesh:
	var a := mi.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var n := bones.size() / pts.size()
	var arm := PackedByteArray()
	for i in mi.skin.get_bind_count():
		var b := str(mi.skin.get_bind_name(i))
		arm.append(int(ARMS.any(func(s: String) -> bool: return b.begins_with(s))))
	var faces := PackedVector3Array()
	var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, tri.size(), 3):
		var p0 := pts[tri[t]]
		if p0.z > 0.05:
			continue
		var i := tri[t] * n
		var best := i
		for k in range(1, n):
			if ws[i + k] > ws[best]:
				best = i + k
		if arm[bones[best]] == 0:
			faces.append_array([p0, pts[tri[t + 1]], pts[tri[t + 2]]])
	var net := TriangleMesh.new()
	net.create_from_faces(faces)
	return net


## 后心。发梢盖着的就往下挪到发梢底下，最低到腰
func _on_back() -> Transform3D:
	var cloth: Array = _f._worn.get("cloth", _f._worn.get("skin", []))
	var mi: MeshInstance3D = cloth[0]
	var s: Dictionary = _f._spec
	var k: float = (_f._skel as Node3D).scale.y
	var tall := float(_f.height) / k
	var sh := float(s.shoulder_y) / k
	var top := sh - 0.052 * tall
	for part: String in ["locks", "hair"]:
		for h: MeshInstance3D in _f._worn.get(part, []):
			if h.skin == null:
				continue
			var low := INF
			for v: Vector3 in h.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if absf(v.x) < W * 0.5 * tall and v.z < -0.03 * tall:
					low = minf(low, v.y)
			top = minf(top, low - UNDER_HAIR * tall)
	top = maxf(top, float(s.hip_y) / k + H * tall * 0.62)
	var bind := Transform3D.IDENTITY
	for i in mi.skin.get_bind_count():
		if str(mi.skin.get_bind_name(i)) == "chest":
			bind = mi.skin.get_bind_pose(i)
	return bind * _lay(_torso(mi), Vector2(0.0, top), tall, 0.005)


## 这会儿背在背后的那件：[节点, 纸在它身上的位置]；没背着是空的
func _bag_now() -> Array:
	var c: RefCounted = _f.bag
	if c == null or not c.out() or c.node == null or not c.node.visible:
		return []
	if c.kind == "pack":
		if not _on_bag:
			# 双肩包（carry3d.gd）是好几块搭起来的，都算上，从背后照着它贴：包改了样子也不用动这儿
			var net := TriangleMesh.new()
			var faces := PackedVector3Array()
			for mi: MeshInstance3D in c.node.find_children("*", "MeshInstance3D", false, false):
				for v in mi.mesh.get_faces():
					faces.append(mi.transform * v)
			net.create_from_faces(faces)
			var tall := float(_f.height)
			var at := _lay(net, Vector2(0.0, PACK_TOP * tall), tall, 0.003)
			_bag = Transform3D(at.basis.scaled(Vector3.ONE * float((_f._skel as Node3D).scale.y)), at.origin)
		return [c.node]
	if c._worn == null or not c._worn.kind in ON_BAG or c._down > 0.5:
		return []
	if not _on_bag:
		# 包在绑定姿势里摆好，从背后照着它贴，再换成包自己的坐标
		var at: Transform3D = (_f._worn.cloth[0] as MeshInstance3D).skin.get_bind_pose(_chest_bind()).affine_inverse() * (c._worn._rest as Transform3D)
		var net := TriangleMesh.new()
		var faces := PackedVector3Array()
		for v in (c.node as MeshInstance3D).mesh.get_faces():
			faces.append(at * v)
		net.create_from_faces(faces)
		var tall := float(_f.height) / float((_f._skel as Node3D).scale.y)
		var mid := at.origin
		_bag = at.affine_inverse() * _lay(net, Vector2(mid.x, mid.y + H * tall * 0.5), tall, 0.004)
	return [c.node]


func _chest_bind() -> int:
	var sk: Skin = (_f._worn.cloth[0] as MeshInstance3D).skin
	for i in sk.get_bind_count():
		if str(sk.get_bind_name(i)) == "chest":
			return i
	return 0


func _paint(p_ink: Array) -> void:
	ink = p_ink.duplicate()
	var mat := Kit.mat(Color.WHITE, 0.95)
	mat.albedo_texture = ImageTexture.create_from_image(picture(ink))
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.backlight_enabled = true
	mat.backlight = Color(0.35, 0.33, 0.30)
	mat.emission_enabled = true  # 自己带一点亮：影子里白纸还是白纸，画的颜色不发黑
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 0.32
	material_override = mat


## 把一张画印成贴图：白纸、墨边、一条胶带，笔画照 ink_line 的格子
static func picture(p_ink: Array) -> Image:
	var img := Image.create(PX.x, PX.y, false, Image.FORMAT_RGBA8)
	img.fill(P.INK)
	img.fill_rect(Rect2i(5, 5, PX.x - 10, PX.y - 10), P.PAPER_HI)
	for i in range(1, 7):
		img.fill_rect(Rect2i(5, i * PX.y / 7, PX.x - 10, 1), P.PAPER_HI.lerp(P.QING, 0.25))
	var k := PX.x / Ink.PAGE.x
	for s in p_ink:
		var pts := Ink.decode(str(s).substr(1))
		var brush := _dab(P.role_color("qing" if str(s).begins_with("q") else "mei"))
		var half := brush.get_size() / 2
		var all := Rect2i(Vector2i.ZERO, brush.get_size())
		for i in pts.size():
			var a := pts[i] * k
			var b := pts[mini(i + 1, pts.size() - 1)] * k
			var n := maxi(1, int(a.distance_to(b) / 2.0))
			for q in n:
				img.blend_rect(brush, all, Vector2i(a.lerp(b, float(q) / n)) - half)
	img.fill_rect(Rect2i(PX.x / 2 - 42, 0, 84, 24), Color("#E9D9A6"))
	img.generate_mipmaps()
	return img


static func _dab(c: Color) -> Image:
	var r := 5.4
	var img := Image.create(13, 13, false, Image.FORMAT_RGBA8)
	for y in 13:
		for x in 13:
			img.set_pixel(x, y, Color(c, clampf(r + 0.5 - Vector2(x - 6, y - 6).length(), 0.0, 1.0)))
	return img


func _process(delta: float) -> void:
	if _f == null:
		return
	var on := _bag_now()
	var skel: Skeleton3D = _f._skel
	if on.is_empty():
		_on_bag = false
		transform = skel.get_bone_global_pose(_bone) * _back
	else:
		_on_bag = true
		var node: Node3D = on[0]
		transform = (node.transform if node.get_parent() == skel else (skel.global_transform.affine_inverse() * node.global_transform)) * _bag
	# 扇：走得快掀得高，站住了落回去，落下来还弹两下
	var dt := minf(delta, 0.034)
	_t += dt
	var speed := 0.0
	var here := global_position if is_inside_tree() else Vector3.ZERO
	if _was != Vector3.INF and dt > 0.0:
		speed = minf(here.distance_to(_was) / dt, 3.0)
	_was = here
	var want := 0.10 + speed * (0.24 + 0.10 * sin(_t * 17.0)) + 0.03 * sin(_t * 1.7)
	_flap_v += ((want - _flap) * 120.0 - _flap_v * 9.0) * dt
	_flap = clampf(_flap + _flap_v * dt, 0.0, 1.1)
	transform = transform * Transform3D(Basis(Vector3.RIGHT, _flap), Vector3.ZERO)
	if _slap < 1.0:
		_slap = minf(1.0, _slap + dt / 0.22)
		transform = transform.scaled_local(Vector3.ONE * lerpf(1.9, 1.0, 1.0 - pow(1.0 - _slap, 3.0)))


## 刚贴上去的那一下
func slap() -> void:
	_slap = 0.0
	_flap_v = 6.0
