extends RefCounted
## 冬天的细枝：叶子收起来以后，几根主枝上再分两级小枝、一级梢头，树才不是几根锯断的棍子。
## 粗细照「一处分出去的几根，皮的面积加起来和原来那根差不多」（docs/SCENE_CRAFT.md 第十四轮）：越长的越细，梢头收成尖。
## 只在冬天出来（set3d._by_season）。那时候树冠不画，一棵树反倒比夏天省。
## 用法：Twigs.grow(self, limbs, 大小, "willow"、"ginkgo" 或别的)；limbs = [PackedVector3Array, 起头多粗, 梢上多粗] 一根一条，几棵树的写在一张单子里就并成一个网格

const TWIG := preload("res://shaders/3d/twig.gdshader")


## 先记下来，真到冬天（set3d.set_season）才长：别的季节一点不花
static func grow(s: Node3D, limbs: Array, size: float, kind := "") -> void:
	if limbs.is_empty():
		return
	if not s.has_meta("twig_jobs"):
		s.set_meta("twig_jobs", [])
	(s.get_meta("twig_jobs") as Array).append([limbs, size, kind])


## 入冬：记下来的一次长出来
static func sprout(s: Node3D) -> void:
	if not s.has_meta("twig_jobs"):
		return
	var jobs: Array = s.get_meta("twig_jobs")
	s.remove_meta("twig_jobs")
	for j: Array in jobs:
		_grow(s, j[0], j[1], j[2])


static func _grow(s: Node3D, limbs: Array, size: float, kind: String) -> void:
	var rng := RandomNumberGenerator.new()      # 自己的随机数：加一棵不挪别处的东西
	var at: Vector3 = limbs[0][0][0]
	rng.seed = hash(at.snapped(Vector3.ONE * 0.01))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Array in limbs:
		var p: PackedVector3Array = l[0]
		var far := p[0].z < -10.0
		var many := 6 if p[0].z > -4.0 else 4       # 后排的树疏一点，大块的样子还在，不跟人抢
		if kind == "ginkgo":                        # 银杏枝子多，一根上短短两三枝就够
			many = 3 if p[0].z > -8.0 else 1
			far = true
		var r0: float = l[1]
		var r1: float = l[2]
		var ends := p.size() - 1
		if kind == "willow":
			_withes(st, rng, p, r1, size)
			continue
		# 主枝的头上接着长，不是到这儿就断
		var out := (p[ends] - p[ends - 1]).normalized()
		_branch(st, rng, p[ends] - out * 0.02, (out + Vector3(0, 0.25, 0)).normalized(), rng.randf_range(0.75, 1.0) * size, r1 * 1.15, far, 1)
		for i in many:
			var u := 0.28 + 0.78 / many * i + rng.randf_range(-0.04, 0.04)
			var k := mini(int(u * ends), ends - 1)
			var from := p[k].lerp(p[k + 1], u * ends - k)
			var along := (p[k + 1] - p[k]).normalized()
			var side := (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(0.55, 0.95)
			var dir := along.rotated(Vector3.BACK, side) + Vector3(0, 0.22, rng.randf_range(-0.35, 0.35))
			_branch(st, rng, from, dir.normalized(), rng.randf_range(0.62, 1.0) * size * (1.15 - 0.45 * u), lerpf(r0, r1, u) * 0.55, far, 1)
	var mat: ShaderMaterial = s.get_meta("twig_mat") if s.has_meta("twig_mat") else null
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = TWIG
		s.set_meta("twig_mat", mat)
	var mi := MeshInstance3D.new()
	mi.name = "twigs"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # 细条不落影，不然地上一片麻
	s.add_child(mi)
	(s.get("_by_season") as Array).append([mi, ["winter"]])


## 柳树：一根主枝上挂十几条光溜溜的柳条，先往外拱一下再直直垂下去。走道上头不扫脸
static func _withes(st: SurfaceTool, rng: RandomNumberGenerator, p: PackedVector3Array, r: float, size: float) -> void:
	var ends := p.size() - 1
	for i in 18:
		var u := 0.2 + 0.8 * i / 17.0
		var k := mini(int(u * ends), ends - 1)
		var from := p[k].lerp(p[k + 1], u * ends - k)
		var out := Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(0.05, 0.30), rng.randf_range(-0.3, 0.3)) * size
		var ln := minf(rng.randf_range(1.3, 2.9) * size, from.y - (2.5 if from.z > -1.9 else 0.7))
		var own := rng.randf()
		var a := from
		var w := r * 0.42
		for j in 7:
			var t := pow((j + 1) / 7.0, 1.6)
			var b := from + out * sin(minf(t * 2.2, 1.0) * PI * 0.5) + Vector3(out.x * 0.25 * t, -ln * t * t, 0)
			_ribbon(st, a, b, w * (1.0 - j / 7.0), w * (1.0 - (j + 1) / 7.0), 0.25 + 0.75 * t, own)
			a = b


## 一根小枝：三截，越走越往上弯；两边错开长下一级
static func _branch(st: SurfaceTool, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, ln: float, r: float, far: bool, level: int) -> void:
	var bend := Vector3(0, 0.20, 0)
	var parts := 3 if level < 3 else 1
	var p := from
	var d := dir
	var own := rng.randf()
	for i in parts:
		var q := p + d * ln / parts
		var a := r * (1.0 - float(i) / parts)
		var b := r * (1.0 - float(i + 1) / parts)
		_ribbon(st, p, q, maxf(a, 0.004), b, clampf((level - 1) * 0.42 + 0.14 * i, 0.0, 1.0), own)
		if level == 1 and absf(d.y) < 0.86 and not far:      # 雪压在平一点的枝子上
			_ribbon(st, p + Vector3(0, a * 0.8, 0.012), q + Vector3(0, b * 0.8, 0.012), a * 0.75, b * 0.5, 0.0, own, 1.0)
		if level < (2 if far else 3):
			for j in 2:
				var side := (1.0 if (i + j) % 2 == 0 else -1.0) * rng.randf_range(0.45, 0.85)
				var nd := (d.rotated(Vector3.BACK, side) + Vector3(0, 0.10, rng.randf_range(-0.3, 0.3))).normalized()
				_branch(st, rng, p.lerp(q, 0.45 + 0.5 * j), nd, ln * rng.randf_range(0.42, 0.62), maxf(b, r * 0.3) * 0.62, far, level + 1)
		p = q
		d = (d + bend + Vector3(rng.randf_range(-0.14, 0.14), 0, 0)).normalized()


## 一截朝着镜头的薄片，头上收成 b 那么宽（0 就是尖的）
static func _ribbon(st: SurfaceTool, p: Vector3, q: Vector3, a: float, b: float, thin: float, own: float, snow := 0.0) -> void:
	var side := Vector3(-(q.y - p.y), q.x - p.x, 0.0)
	side = side.normalized() if side.length_squared() > 1e-6 else Vector3.RIGHT
	if side.y < 0.0:
		side = -side
	var n := (Vector3(0, 0, 0.55) + side * 0.8).normalized()
	var m := (Vector3(0, 0, 0.55) - side * 0.8).normalized()
	st.set_color(Color(thin, own, snow))
	var tri := [[p - side * a, m], [p + side * a, n], [q + side * b, n]]
	if b > 0.0:
		tri += [[p - side * a, m], [q + side * b, n], [q - side * b, m]]
	for v: Array in tri:
		st.set_normal(v[1])
		st.add_vertex(v[0])
