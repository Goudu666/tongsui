extends RefCounted
## 搭完一张图以后，把零散的小件（一根根绳、一头头蒜、一个个花盆）就地并成一件：同一个爹底下、同一套料的焊在一起，颜色写进顶点。
## 手机上费的是「画几回」，不是画几个三角：早市的一串串蒜和辣椒只有五千多个三角，却要画一百来回。
## 只焊没人惦记的：场景脚本的变量里拿着的、自己起了名字的、挂着脚本或孩子的，都原样留着（它们要晃、要藏、要换料）。

const SPAN := 12.0      ## 铺得太开的分段焊，镜头外的那几段引擎才扔得掉（米）
const LEAST := 2        ## 少于这么多件不值得


static func weld(root: Node3D, hard: Dictionary) -> int:
	var held := {}
	for p in root.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_hold(root.get(p.name), held, 0)
	var ours := {}           # harden 做的那套料：只有底色和描不描边不一样，才能焊到一起
	for m: Material in hard.values():
		ours[m] = true
	return _walk(root, held, ours, {})


## 变量里拿着的节点，数组、字典里头的也算
static func _hold(v: Variant, held: Dictionary, deep: int) -> void:
	if deep > 5:
		return
	if v is Array:
		for x in v:
			_hold(x, held, deep + 1)
	elif v is Dictionary:
		for k in v:
			_hold(k, held, deep + 1)
			_hold(v[k], held, deep + 1)
	elif typeof(v) == TYPE_OBJECT and is_instance_valid(v) and v is Node:
		held[v] = true


static func _walk(at: Node3D, held: Dictionary, ours: Dictionary, base: Dictionary) -> int:
	var piles := {}
	var saved := _gather(at, Transform3D.IDENTITY, held, ours, piles, base)
	for key: Array in piles:
		var pile: Array = piles[key]
		if pile.size() < LEAST:
			continue
		at.add_child(_melt(key, pile, base))
		for one: Array in pile:
			var mi: MeshInstance3D = one[0]
			mi.get_parent().remove_child(mi)
			mi.free()
		saved += pile.size() - 1
	return saved


## 把 n 底下能焊的捡进 piles。没人惦记的空节点往上并，别的各焊各的
static func _gather(n: Node3D, xf: Transform3D, held: Dictionary, ours: Dictionary, piles: Dictionary, base: Dictionary) -> int:
	var saved := 0
	for c in n.get_children():
		var nd := c as Node3D
		if nd == null:
			continue
		if _plain(nd, held) and nd.get_class() == "Node3D" and nd.visible:
			saved += _gather(nd, xf * nd.transform, held, ours, piles, base)
			continue
		var mi := nd as MeshInstance3D
		if mi != null and mi.visible and mi.get_child_count() == 0 and _plain(mi, held) and ours.has(mi.material_override) \
				and mi.mesh != null and mi.mesh.get_surface_count() == 1 and mi.skin == null:
			var to := xf * mi.transform
			var mat: ShaderMaterial = mi.material_override
			var even := to.basis.get_scale().distance_to(Vector3.ONE) < 0.2
			if to.basis.determinant() > 0.0 and (mat.next_pass == null or even):      # 描边按米胀，缩放过的焊进去线就粗细不一
				var key := [mat.next_pass != null, mi.cast_shadow, mi.layers, floori(to.origin.x / SPAN)]
				if not piles.has(key):
					piles[key] = []
				piles[key].append([mi, to])
				continue
		saved += _walk(nd, held, ours, base)
	return saved


static func _plain(n: Node3D, held: Dictionary) -> bool:
	return not held.has(n) and n.get_script() == null and str(n.name).begins_with("@") and n.get_groups().is_empty() and n.get_meta_list().is_empty()


static func _melt(key: Array, pile: Array, base: Dictionary) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for one: Array in pile:
		var mi: MeshInstance3D = one[0]
		var to: Transform3D = one[1]
		var a := mi.mesh.surface_get_arrays(0)
		var from := v.size()
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var turn := to.basis.inverse().transposed()
		var tint: Color = (mi.material_override as ShaderMaterial).get_shader_parameter("col_a")      # 兼容渲染器不把底色转线性，原样写进顶点（同 set3d._merge_batches）
		var own: Variant = a[Mesh.ARRAY_COLOR]
		v.append_array(to * pts)
		for i in pts.size():
			n.append((turn * nrm[i]).normalized())
			col.append(tint * (own as PackedColorArray)[i] if own != null else tint)
		var tri: Variant = a[Mesh.ARRAY_INDEX]
		if tri == null:
			for i in pts.size():
				idx.append(from + i)
		else:
			for i: int in tri:
				idx.append(from + i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var first: MeshInstance3D = pile[0][0]
	if not base.has(key[0]):      # 白底的料一张图两份：描边的、不描边的
		var white: ShaderMaterial = first.material_override.duplicate()
		white.next_pass = (first.material_override as ShaderMaterial).next_pass
		white.set_shader_parameter("col_a", Color.WHITE)
		base[key[0]] = white
	var out := MeshInstance3D.new()
	out.name = "welded"
	out.mesh = mesh
	out.material_override = base[key[0]]
	out.cast_shadow = key[1]
	out.layers = key[2]
	return out
