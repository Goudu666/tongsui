extends RefCounted
## 还没穿上衣服的底模，拍图时换成一个简单的人台：只留头、脖子、小臂、手、小腿、脚，躯干、上臂和大腿换成几节圆柱。
## 看动作够用了；没穿衣服的身子不出图。穿上衣服（有 cloth 网格）的人原样不动。

const HIDE := ["hips", "spine", "chest", "th_l", "th_r", "hb_l", "hb_r", "cl_l", "cl_r"]


static func dress(f: Node3D) -> void:
	var skel: Skeleton3D = f.get("_skel")
	if skel == null:
		return
	var bare: MeshInstance3D = skel.get_node_or_null("skin")
	if bare == null or skel.get_node_or_null("cloth") != null:
		return
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("#8b8f98")
	var arr := (bare.mesh as ArrayMesh).surface_get_arrays(0)
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / n
	var hide := PackedByteArray()
	hide.resize(n)
	for v in n:
		var sum := 0.0
		for k in per:
			var b := bones[v * per + k]
			var name := str(bare.skin.get_bind_name(b))
			if name == "":
				name = skel.get_bone_name(bare.skin.get_bind_bone(b))
			if name in HIDE:
				sum += wts[v * per + k]
		hide[v] = 1 if sum > 0.5 else 0
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if hide[idx[t]] + hide[idx[t + 1]] + hide[idx[t + 2]] == 0:
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	arr[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	bare.mesh = m
	bare.material_override = grey
	var s: Dictionary = f.get("_spec")
	var j: Dictionary = f.get("j")
	var put := func(joint: String, at: Vector3, r: float, h: float, flat := 1.0, wide := 1.0) -> void:
		var c := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = r
		cap.height = maxf(h, r * 2.0)
		c.mesh = cap
		c.material_override = grey
		c.position = at
		c.scale = Vector3(wide, 1.0, flat)
		(j[joint] as Node3D).add_child(c)
	var sh: float = s.sh_half
	put.call("chest", Vector3(0, float(s.torso) * 0.22, 0.0), sh * 0.62, float(s.torso) * 0.95, 0.72, 1.2)
	put.call("hips", Vector3(0, 0.05, 0.0), sh * 0.58, float(s.torso) * 0.72, 0.8, 1.1)
	for q in ["l", "r"]:
		put.call("th_" + q, Vector3(0, -float(s.thigh) * 0.48, 0), float(s.leg_r) * 1.15, float(s.thigh) * 1.12)
