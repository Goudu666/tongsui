extends RefCounted
## 镜头表：一个镜头只写「脸多大、站在画面哪儿、从哪边看、用多长的焦段」，机位是算出来的。
## 这样三岁一米一、成年一米七，同一个「近景」脸都一样大；两个人站近站远，也都框得进来。
## 纯算术，不碰节点；谁什么时候用哪个镜头，在 director3d.gd。上行话和为什么这么拍，见 docs/CINEMA.md。
##
## 一个镜头算出来的是一份「取景」：{mark, yaw, pitch, dist, mm, eye, blur}，和拍照的镜头（photo_rig3d.gd）同一套写法，
## 所以两边能互相接管，插值也只插这几个数。

const SENSOR := 20.25            ## 画幅的高（毫米），和 photo_rig3d.gd 一样
const HEAD := 0.30               ## 一个脑袋多高（米，已经乘过 Stage3D.FIG_SCALE；五个岁数差不到两厘米）
const TALL := 1080.0             ## 「脸多大」按 1080 高的画面写
const FLOOR := 0.22              ## 镜头最低离地多高
const Z_NEAR := 0.95             ## 镜头最近到 z 多少：再往里就进了铺子

## head   脑袋多高（像素，1080 高的画面）。说话 ≥120，要紧的一眼 ≥220（study/character.md）
## mm     焦段。长的压背景、脸不变形；短的显得地方大
## yaw    镜头站在人的哪边（度，正的是右边）；face 的镜头改成从脸那边绕过去，见 turn_to_face
## pitch  正的是从高处往下看，负的是仰拍
## put    脑袋（两个人就是两个脑袋的正中）摆在画面哪儿：横着 -1 左 1 右，竖着 -1 下 1 上
## who    对着谁：pair 两个人的正中 / one 说到的那个人 / other 另一个人
## push   一秒推近几成（负的是拉远），封顶 PUSH_MAX；turn 一秒绕几度；rise 一秒升几米
## blur   背景虚几成（光圈）
const TABLE := {
	# 大全景：人小，地方大。头一回到、换了季、车开走了
	"wide": {"head": 40, "mm": 30.0, "yaw": -24.0, "pitch": 7.0, "put": [-0.16, -0.34], "who": "pair", "turn": 0.8, "push": 0.012, "blur": 0.0},
	# 平平常常的一个全景，架在那儿不动。最后一个傍晚用它：别让人看出来这是最后一回
	"plain": {"head": 58, "mm": 40.0, "yaw": 0.0, "pitch": 2.0, "put": [0.0, -0.08], "who": "pair", "blur": 0.0},
	# 低机位仰拍：人高，天大。约定、考上了、和好
	"low": {"head": 118, "mm": 32.0, "yaw": -20.0, "pitch": -13.0, "put": [-0.04, 0.30], "who": "pair", "push": 0.02, "blur": 0.12},
	"hero": {"head": 150, "mm": 32.0, "yaw": -22.0, "pitch": -13.0, "put": [-0.22, 0.30], "who": "one", "push": 0.03, "blur": 0.15},
	# 双人中近景：两个人说话
	"two": {"head": 138, "mm": 50.0, "yaw": -14.0, "pitch": 1.5, "put": [0.0, 0.26], "who": "pair", "push": 0.012, "blur": 0.35},
	"two_far": {"head": 122, "mm": 50.0, "yaw": 16.0, "pitch": 2.0, "put": [0.0, 0.22], "who": "pair", "push": 0.010, "blur": 0.30},
	"tight": {"head": 225, "mm": 85.0, "yaw": -8.0, "pitch": 1.0, "put": [0.0, 0.14], "who": "pair", "push": 0.010, "blur": 0.55},
	# 近景、特写：一张脸，看的那边多留一点空（视线空间）
	"close": {"head": 240, "mm": 75.0, "face": true, "pitch": 1.0, "put": [0.24, 0.16], "who": "one", "push": 0.014, "blur": 0.68},
	# 念信、摊开手绢：人往边上靠，空着的大半边摆纸。两个人都在的，写信的那个先让出画面（director3d.gd 的 _aside）
	"read": {"head": 230, "mm": 75.0, "face": true, "pitch": 1.0, "put": [0.46, 0.14], "who": "one", "push": 0.010, "blur": 0.68},
	"face": {"head": 340, "mm": 85.0, "face": true, "pitch": 0.5, "put": [0.20, 0.06], "who": "one", "push": 0.010, "blur": 0.75},
	# 过肩：从一个人的肩膀后头看另一个人
	"over": {"head": 225, "mm": 50.0, "over": true, "put": [0.30, 0.14], "who": "one", "push": 0.008, "blur": 0.60},
	# 手：小指头勾上、盒子递过去
	"hands": {"span": 0.62, "mm": 85.0, "yaw": -10.0, "pitch": 9.0, "put": [0.0, 0.0], "who": "hands", "push": 0.02, "blur": 0.55},
	# 空出来的那一半：人站在一边，另一边留给不在的那个
	"empty": {"head": 128, "mm": 50.0, "yaw": 0.0, "pitch": 2.0, "put": [-0.42, 0.20], "who": "one", "push": -0.012, "blur": 0.25},
	# 拉远升高：人越来越小。分开、落榜
	"leave": {"head": 130, "mm": 40.0, "yaw": -10.0, "pitch": 2.0, "put": [-0.10, 0.18], "who": "pair", "push": -0.16, "rise": 3.4, "blur": 0.10},
	"alone": {"head": 120, "mm": 40.0, "yaw": 12.0, "pitch": 2.0, "put": [0.12, 0.16], "who": "one", "push": -0.15, "rise": 3.0, "blur": 0.10},
	# 一个人两只手里的东西：手绢包、纸条
	"hold_it": {"span": 0.78, "mm": 75.0, "yaw": 12.0, "pitch": 12.0, "put": [0.0, 0.05], "who": "hands", "push": 0.015, "blur": 0.50},
	# 三岁：镜头放到孩子眼睛那么高，屋子大，人小。far 是慢慢往后退，屋子一下子变得很大
	"kid_room": {"head": 80, "mm": 28.0, "yaw": -12.0, "pitch": -1.0, "put": [-0.34, -0.11], "who": "one", "blur": 0.0},
	"kid_far": {"head": 80, "mm": 28.0, "yaw": -12.0, "pitch": -1.0, "put": [-0.34, -0.11], "who": "one", "push": -0.09, "blur": 0.0},
	# 第三棵柳树：对着一个钉死的点，和人多高、站哪儿都没关系，隔五十年再拍，一格不差
	"willow": {"head": 88, "mm": 40.0, "yaw": 9.0, "pitch": 1.0, "put": [0.0, -0.24], "who": "thing", "at": Vector3(15.75, 0.70, 0.0), "blur": 0.0},
	# 一样东西：床空着的那一半、桌上的筷子
	"thing": {"span": 1.5, "mm": 60.0, "yaw": -18.0, "pitch": 16.0, "put": [0.0, 0.0], "who": "thing", "push": 0.02, "blur": 0.40},
}
const OVER := 0.22               ## 从花池上头看过去，至少高出这么多
const PUSH_MAX := 0.16           ## 推，最多近这么多成
const PULL_MIN := 0.34           ## 拉，脸最多缩到原来的几成
const ROOM := 0.80               ## 两个人的脑袋都得在画面当中这么宽里头
const FACE_YAW := 34.0           ## 绕到脸跟前，最多绕这么多度（再多，布景的侧面就露出来了）


static func has(kind: String) -> bool:
	return TABLE.has(kind)


## 走了 t 秒，脸比刚切过来时大几倍。先快后慢，到头就停，不会一直推到脸上
static func zoom_at(push: float, t: float) -> float:
	if push >= 0.0:
		return 1.0 + PUSH_MAX * (1.0 - exp(-push * t / PUSH_MAX))
	var u := 1.0 - exp(push * smoothstep(0.0, 1.2, t) * t)
	return 1.0 - (1.0 - PULL_MIN) * u


## 算一个镜头。
## kind   TABLE 里的名字
## heads  在画面里的脑袋（世界坐标，米）；pair 用它们的正中，one 用 heads[0]，over 是 [被看的, 肩膀给镜头的]
## faces  和 heads 一一对应：脸朝哪（度，0 朝镜头，正的朝右）
## ground 脚底下的地有多高
## t      切过来几秒了
## fences 人前头的矮花池 [左, 右, z, 顶多高]：镜头压得太低就少仰一点，从上头看过去
## o      临时改几个数（yaw、head、put……），和 TABLE 一样写；at 是 hands / thing 对着的那一点；flip 左右翻过来拍
static func frame(kind: String, heads: Array, faces: Array, ground: float, t: float, o: Dictionary = {}, fences: Array = []) -> Dictionary:
	var s: Dictionary = (TABLE.get(kind, TABLE.two) as Dictionary).merged(o, true)
	var flip := -1.0 if s.get("flip", false) else 1.0
	var put := Vector2(float(s.put[0]) * flip, float(s.put[1]))
	var mm := float(s.mm)
	var tv := SENSOR * 0.5 / mm
	var th := tv * 16.0 / 9.0
	var at: Vector3 = heads[0] if not heads.is_empty() else Vector3(0, ground + 1.0, 0)
	var who := str(s.who)
	if who in ["hands", "thing"]:
		at = s.get("at", at)
	elif who == "pair" and heads.size() > 1:
		at = (heads[0] + heads[1]) * 0.5
	var zoom := zoom_at(float(s.get("push", 0.0)), t)
	if s.get("over", false) and heads.size() > 1:
		return _over(s, heads[0], heads[1], put, ground, zoom)
	var yaw := float(s.get("yaw", 0.0)) * flip
	if s.get("face", false) and not faces.is_empty():
		var f := float(faces[0])
		yaw = clampf(f * 0.55, -FACE_YAW, FACE_YAW)
		# 往哪边看，就把人往另一边摆，眼前留出空来
		put.x = absf(put.x) * (-1.0 if f > 0.0 else 1.0)
	yaw += float(s.get("turn", 0.0)) * flip * minf(t, 8.0)
	var pitch := float(s.get("pitch", 0.0))
	var dist := (float(s.span) / (2.0 * tv) if s.has("span") else HEAD * TALL / (2.0 * float(s.head) * tv)) / zoom
	var rise := float(s.get("rise", 0.0)) * (1.0 - zoom) if zoom < 1.0 else 0.0
	var eye := Vector3.ZERO
	var b := Basis.IDENTITY
	for i in 60:
		b = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(pitch))
		eye = at + b * Vector3(-put.x * th * dist, -put.y * tv * dist, dist)
		if rise > 0.0:
			# 升起来的同时低头看着人，不是平着往上抬
			var up := rad_to_deg(atan2(rise, dist))
			b = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(pitch + up))
			eye = at + b * Vector3(-put.x * th * dist, -put.y * tv * dist, dist)
		if eye.y < ground + FLOOR:
			pitch += 0.6          # 仰过头，镜头要钻地：少仰一点
			continue
		if _fenced(eye, at - Vector3(0, 0.45, 0), fences) and pitch < 20.0:
			pitch += 0.8
			continue
		if who == "pair" and not _inside(heads, eye, b, th):
			dist *= 1.05          # 框不下两个人：退一步
			continue
		if eye.z < Z_NEAR:
			dist *= 1.05
			continue
		break
	return {"mark": eye - b.z * dist, "yaw": rad_to_deg(atan2(b.z.x, b.z.z)), "pitch": rad_to_deg(asin(clampf(b.z.y, -1.0, 1.0))), "dist": dist, "mm": mm, "eye": eye,
		"blur": float(s.get("blur", 0.0)), "sharp": dist}


## 过肩：镜头贴着近处那个人的肩膀后头，往远处那张脸看。先定机位，再按脸要多大倒推焦段
static func _over(s: Dictionary, face: Vector3, shoulder: Vector3, put: Vector2, ground: float, zoom: float) -> Dictionary:
	var away := Vector3(shoulder.x - face.x, 0.0, shoulder.z - face.z)
	var gap := away.length()
	away = away.normalized() if gap > 0.05 else Vector3(1, 0, 0)
	var side := signf(away.x) if absf(away.x) > 0.01 else 1.0
	# 挨得近的，镜头少往外让一点，不然肩膀就压到脸上去了
	var eye := shoulder + away * lerpf(0.28, 0.78, smoothstep(0.4, 1.2, gap)) + Vector3(0.0, 0.10, 0.0)
	eye.z = maxf(shoulder.z + 0.95, Z_NEAR)
	eye.y = maxf(eye.y, ground + FLOOR)
	put.x = -absf(put.x) * side           # 肩膀在哪边，脸就放到另一边
	var mm := float(s.mm)
	var b := Basis.IDENTITY
	var depth := 1.0
	for i in 8:
		var tv := SENSOR * 0.5 / mm
		var th := tv * 16.0 / 9.0
		b = Basis.looking_at(face - eye, Vector3.UP)
		b = b * Basis(Vector3.UP, atan(put.x * th)) * Basis(Vector3.RIGHT, -atan(put.y * tv))
		# 只要偏航和俯仰，不要歪头
		var z := b.z
		b = Basis(Vector3.UP, atan2(z.x, z.z)) * Basis(Vector3.RIGHT, -asin(clampf(z.y, -1.0, 1.0)))
		depth = maxf(-(b.transposed() * (face - eye)).z, 0.4)
		mm = clampf(SENSOR * float(s.head) * zoom * depth / (HEAD * TALL), 24.0, 120.0)
	return {"mark": eye - b.z * depth, "yaw": rad_to_deg(atan2(b.z.x, b.z.z)), "pitch": rad_to_deg(asin(clampf(b.z.y, -1.0, 1.0))), "dist": depth, "mm": mm, "eye": eye,
		"blur": float(s.get("blur", 0.0)), "sharp": depth}


## 从镜头到人胸口，中间有没有花池挡着
static func _fenced(eye: Vector3, chest: Vector3, fences: Array) -> bool:
	for f: Array in fences:
		var z := float(f[2])
		if eye.z <= z or chest.z >= z:
			continue
		var p := eye.lerp(chest, (eye.z - z) / (eye.z - chest.z))
		if p.x > float(f[0]) and p.x < float(f[1]) and p.y < float(f[3]) + OVER:
			return true
	return false


static func _inside(heads: Array, eye: Vector3, b: Basis, th: float) -> bool:
	for h: Vector3 in heads:
		var v := b.transposed() * (h - eye)
		if v.z > -0.3 or absf(v.x / (-v.z * th)) > ROOM:
			return false
	return true


## 一个点落在画面哪儿（横 -1..1，竖 -1..1），和它的脑袋有多高（像素）。单测、布景巡查用
static func seen(f: Dictionary, p: Vector3) -> Vector3:
	var b := Basis(Vector3.UP, deg_to_rad(f.yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(f.pitch))
	var v := b.transposed() * (p - (f.eye as Vector3))
	var tv := SENSOR * 0.5 / float(f.mm)
	var z := maxf(-v.z, 0.001)
	return Vector3(v.x / (z * tv * 16.0 / 9.0), v.y / (z * tv), HEAD * TALL / (2.0 * z * tv))


## 从一份取景慢慢换到另一份（只在同一个镜头里推、拉，或者把镜头还给玩家时用；换镜头是硬切）
static func blend(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key: String in ["yaw", "pitch", "dist", "mm", "blur", "sharp"]:
		out[key] = lerpf(float(a[key]), float(b[key]), k)
	out.mark = (a.mark as Vector3).lerp(b.mark, k)
	out.eye = (a.eye as Vector3).lerp(b.eye, k)
	return out
