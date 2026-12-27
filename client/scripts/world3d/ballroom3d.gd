extends RefCounted
## 两个人搂着跳（docs/MOTION.md「一直做一件事」）：慢三步踩方步、转圈；厨房里搂着慢慢晃；小孩手拉手颠着跳。
## 两个人照一个钟（vs_t）、一套脚印：一个进一个退，圆心是两人当中。脚怎么一步一步倒归 study3d.gd 的 _tread。
## TA 不在跟前、不在跳的时候，自己跳自己的（daily3d.gd 的 _dance）。stage3d 的 _face_off 把两个人凑到 NEAR 那么远。
const ALL := ["waltz", "sway"]
## 正中到正中多远（两人平均身高的几分之几）：小孩拉着手，隔一臂；十几岁的不好意思挨太近；大人搂着
const NEAR := {"childhood": 0.430, "teen": 0.235, "young": 0.205, "middle": 0.205, "old": 0.205}
const SIDE := 0.030          ## 各往自己右边错开半个身子，脸才不撞脸
const BARS := 8              ## 方步走几小节转满一圈
const REST := 8              ## 转满一圈以后来一出：八拍
const LEAD_IN := 0.8         ## 刚凑到一块儿，先把手搭上再起步

var f: Node3D
var pursuit: RefCounted
var since := -1.0            ## 两个人的钟走到几点开始跳的
var last := {}               ## 给测试看：手该在哪、脚印在哪


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


static func _chance(n: int, salt: float) -> float:
	return fposmod(sin(n * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	var mate: Node3D = f.vs if f.vs != null and is_instance_valid(f.vs) and f.vs.live == what else null
	if mate == null:
		since = -1.0
		f._everyday()._dance(p, t, dir)
		return
	if since < 0.0:
		var his: float = mate._everyday().pursuit.ballroom.since
		since = his if his >= 0.0 else f.vs_t
	_pair(p, what, f.vs_t - since, mate)


# ======================================================================
# 脚印：方步，进、横、并、退、横、并，一小节往左转四十五度；八小节转满一圈
# ======================================================================

## 走一圈的脚印，两个人的一块儿算好：{lead, follow}，每条 [第几秒起步, 哪只脚, x, z, 朝哪]，单位是两人平均身高
static func _prints(near: float, from: float, B: float, long: float, wide: float, slow: bool, show: String) -> Dictionary:
	var out := {"lead": [], "follow": []}
	var at := Vector3.ZERO
	var way := from
	var rows: Array = []       # [第几拍, 领的人哪只脚, 圆心, 朝向]
	var n := 0
	for bar in BARS:
		var ahead := 1.0 if bar % 2 == 0 else -1.0
		way += deg_to_rad(15.0)      # 一步转十五度，匀着转：转急了踩着的脚会跟着拧
		if slow:
			at += Basis(Vector3.UP, way) * Vector3(ahead * wide, 0, 0)       # 慢晃：往旁边一小步，另一只脚跟过来，停一拍
			rows.append([n, ahead, at, way])
			way += deg_to_rad(30.0)
			rows.append([n + 1, -ahead, at, way])
		else:
			at += Basis(Vector3.UP, way) * Vector3(0, 0, ahead * long)
			rows.append([n, ahead, at, way])
			way += deg_to_rad(15.0)
			at += Basis(Vector3.UP, way) * Vector3(-ahead * wide, 0, 0)
			rows.append([n + 1, -ahead, at, way])
			way += deg_to_rad(15.0)
			rows.append([n + 2, ahead, at, way])
		n += 3
	for r: Array in rows:      # 转着走，走完一圈差一点没回到原处：匀到每一步里头
		r[2] = (r[2] as Vector3) - at * (float(r[0]) + 1.0) / float(n)
	for r: Array in rows:
		for who: String in out:
			var mine := 1.0 if who == "lead" else -1.0
			var c := _stand(near, r[2], r[3], mine)
			out[who].append([LEAD_IN + float(r[0]) * B - 0.30, float(r[1]) * mine, c.x, c.z, float(r[3]) + (0.0 if mine > 0.0 else PI)])
	# 八拍：原地左右晃两下；转圈的那一出，跟的人从胳膊底下转一整圈
	var t0 := LEAD_IN + n * B - 0.30
	for who: String in out:
		var mine := 1.0 if who == "lead" else -1.0
		if show == "twirl" and mine < 0.0:
			var c := _stand(near, Vector3.ZERO, from, -1.35)
			for k in 6:
				out[who].append([t0 + (0.5 + k * 0.74) * B, 1.0 if k % 2 == 0 else -1.0, c.x, c.z, from + PI + (k + 1) * PI / 3.0])
			c = _stand(near, Vector3.ZERO, from, -1.0)
			out[who].append([t0 + 5.5 * B, 1.0, c.x, c.z, from + PI])
			out[who].append([t0 + 6.4 * B, -1.0, c.x, c.z, from + PI])
			continue
		for k in 4:
			var shift := Basis(Vector3.UP, from) * Vector3(0.030 * [1.0, 1.0, 0.0, 0.0][k], 0, 0)
			var c := _stand(near, shift, from, mine)
			out[who].append([t0 + (0.4 + k * 1.8) * B, mine * (1.0 if k % 2 == 0 else -1.0), c.x, c.z, from + (0.0 if mine > 0.0 else PI)])
	return out


## 这两位隔多远：照隔得远的那位来
static func near_of(a: Node3D, b: Node3D) -> float:
	return maxf(NEAR.get(a.stage, 0.205), NEAR.get(b.stage, 0.205))


## 两个人当中那点在 at、领的人朝 way，这个人（1 领，-1 跟）站在哪
static func _stand(near: float, at: Vector3, way: float, mine: float) -> Vector3:
	return at + Basis(Vector3.UP, way) * Vector3(SIDE * 0.5 * mine, 0.0, -near * 0.5 * mine)


# ======================================================================
# 搂着
# ======================================================================

func _pair(p: Dictionary, what: String, t: float, mate: Node3D) -> void:
	var lead: bool = f.role == "qing"
	var his: Node3D = f if lead else mate
	var hers: Node3D = mate if lead else f
	var kid: bool = f.stage == "childhood" and mate.stage == "childhood"
	var slow := what == "sway"
	var skill: float = (f.skill + mate.skill) * 0.5
	var U: float = (f.height * f.scale.x + mate.height * mate.scale.x) * 0.5
	var B := (0.98 if slow else 0.62 if kid else lerpf(0.84, 0.70, skill)) * (1.15 if his.stage == "old" else 1.0)
	var T := LEAD_IN + (BARS * 3 + REST) * B
	var n := int(floorf(t / T))
	var u := fmod(t, T)
	var roll := _chance(n, 3.1 + roundf(skill * 10.0))
	var show := "lean" if slow else "twirl" if roll < lerpf(0.45, 0.80, skill) or kid else "tread" if skill < 0.7 else "close"
	# 起头谁在左边，领的人就朝着谁
	var across: Vector3 = hers.global_position - his.global_position
	var from := PI * 0.5 if across.x >= 0.0 else -PI * 0.5
	var short := 0.55 if kid else lerpf(0.75, 1.0, skill)
	var book := _prints(near_of(his, hers), from, B, 0.085 * short, (0.040 if slow else 0.070) * short, slow, show)
	var mid: Vector3 = (his.global_position + hers.global_position) * 0.5
	var home: Vector3 = (mid - f.global_position) / U
	var falls: Array = book.lead if lead else book.follow
	var unit: float = U / (f.height * f.scale.x)
	falls = falls.map(func(q: Array) -> Array: return [q[0], q[1], (float(q[2]) + home.x) * unit, (float(q[3]) + home.z) * unit, q[4]])
	var step := B * 0.86      # 一拍里脚一直在慢慢挪，不是蹬一下停一下
	pursuit.study._tread(p, falls, u, T, step)
	last = {"falls": falls, "u": u, "T": T, "step": step}
	# ---- 起伏：第一拍落下去，第三拍起来；慢晃的跟着呼吸沉一沉
	var b := (u - LEAD_IN) / B
	var in_box := b >= 0.0 and b < BARS * 3.0
	var third := fposmod(b, 3.0)
	var fall := 0.5 + 0.5 * cos(third / 3.0 * TAU)
	f._dip(p, (0.022 if not kid else 0.030 * absf(sin(b * PI))) * f.height * (fall if in_box else 0.4) * (0.6 if slow else 1.0))
	var bank := sin(third / 3.0 * PI) * (1.0 if int(floorf(b / 3.0)) % 2 == 0 else -1.0) * float(in_box) * (1.0 if lead else -1.0)
	f._bend(p, -0.02 if not slow else 0.03, 0.0, (0.045 if not slow else 0.060) * bank, 0.2)
	# ---- 那一出演到哪
	var q := b - BARS * 3.0
	var twirl := _beat(q, -0.3, 0.5, 4.6, 5.6) if show == "twirl" else 0.0
	var ouch := _beat(q, 0.4, 0.8, 2.4, 3.2) if show == "tread" else 0.0
	var laugh := _beat(q, 2.4, 3.2, 6.6, 7.6) if show == "tread" else 0.0
	var close := _beat(q, 0.0, 1.2, 6.0, 7.6) if show == "close" else 0.0
	if slow:
		close = 1.0 if n % 2 == 1 else _beat(b, 6.0, 9.0, 40.0, 41.0)
	_hold(p, lead, kid, slow, his, hers, mid, U, twirl, u)
	_mood(p, lead, kid, slow, skill, t, b, bank, twirl, ouch, laugh, close, mate)


## 世界里的一点 → 我自己的坐标
func _own(v: Vector3) -> Vector3:
	return (f.j.root as Node3D).global_transform.affine_inverse() * v


func _dir(v: Vector3) -> Vector3:
	return ((f.j.root as Node3D).global_transform.basis.inverse() * v).normalized()


## 那个人身上一个关节在世界里的位置
static func _joint(who: Node3D, n: String) -> Vector3:
	return (who.j.root as Node3D).global_transform * (who._rel(who.j[n]) as Transform3D).origin


## 手搭在哪。慢三步：他左手牵她右手举到眼睛那么高，他右手托着她左边肩胛，她左手搭在他右肩上。
## 慢晃：她两只手勾着他脖子，他两只手搂着她后腰。小孩：两只手都拉着，左一荡右一荡
func _hold(p: Dictionary, lead: bool, kid: bool, slow: bool, his: Node3D, hers: Node3D, mid: Vector3, U: float, twirl: float, u: float) -> void:
	var H: float = f.height
	var a := _joint(his, "chest")
	var b := _joint(hers, "chest")
	var fwd := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()       # 他朝着她
	var left := Vector3.UP.cross(fwd)                                 # 他的左手边，也是她的右手边
	var centre := (a + b) * 0.5
	var low: float = minf(his.height * his.scale.x, hers.height * hers.scale.x)
	var mate: Node3D = hers if lead else his
	var to_me: Transform3D = (f.j.root as Node3D).global_transform.affine_inverse() * (mate.j.root as Node3D).global_transform
	var sg := 1.0 if lead else -1.0          # 牵着的是他的左手、她的右手
	if slow:
		var torso: float = mate._spec.torso
		for s: float in [1.0, -1.0]:
			if lead:
				var at: Vector3 = to_me * (mate._rel(mate.j.hips) as Transform3D * (Vector3(-s * 0.030, 0.075 + 0.018 * s, -float(mate._spec.hip_half) * 1.05 - 0.018) * Vector3(H, H, 1.0)))
				f._hand(p, s, at, Vector3(-s * 0.90, -0.10, 0.25), Vector3(0, 0, -1), Vector3(s, -0.35, -0.10), "palm", "drape")
			else:
				var at: Vector3 = to_me * (mate._on_chest(Vector3(-s * 0.050 * H, torso * 0.40, -0.050 * H)) as Vector3)
				f._hand(p, s, at, Vector3(-s * 0.55, 0.25, 0.75), Vector3(-s * 0.15, -0.75, -0.55), Vector3(s, -0.45, 0.05), "palm", "drape")
		return
	var y := low * (0.62 if kid else 0.775)
	var swing := sin((u - LEAD_IN) * PI / 1.04) if kid else 0.0
	var clasp := Vector3(centre.x, mid.y, centre.z) + left * U * (0.215 if not kid else 0.105) + Vector3(0, y + 0.03 * U * swing, 0)
	# 从胳膊底下转过去：牵着的手举过她头顶
	var top := _joint(hers, "head")
	var over := Vector3(top.x, 0.0, top.z).lerp(Vector3(a.x, 0.0, a.z), 0.34) + Vector3(0, minf(top.y + 0.150 * U, _joint(his, "sh_l").y + 0.215 * U), 0)
	clasp = clasp.lerp(over, twirl)
	last.clasp = clasp
	last.twirl = twirl
	var palm := left if lead else -left
	# 他的手在底下托着，她的手搭在上头
	var give := Vector3(0, -0.002 if lead else 0.002, 0) * U
	var fingers := (left * 0.55 + Vector3.UP * 0.80).lerp(Vector3.UP + (fwd if lead else -fwd) * 0.3, twirl)
	f._hand(p, sg, _own(clasp + give - (fwd if lead else -fwd) * 0.003 * U), _dir(fingers), _dir((fwd if lead else -fwd) * 0.9 + palm * 0.1), Vector3(sg, -0.9, -0.05), "palm", "hold")
	if kid:
		var other := Vector3(centre.x, mid.y, centre.z) - left * U * 0.105 + Vector3(0, y - 0.03 * U * swing, 0)
		f._hand(p, -sg, _own(other + give - (fwd if lead else -fwd) * 0.003 * U), _dir(-left * 0.55 + Vector3.UP * 0.80), _dir((fwd if lead else -fwd)), Vector3(-sg, -0.9, -0.05), "palm", "hold", 1.0 - twirl)
		return
	var torso2: float = mate._spec.torso
	if lead:
		f._hand(p, -1.0, to_me * (mate._on_chest(Vector3(0.048 * H, torso2 * 0.10, -0.066 * H - 0.012)) as Vector3), Vector3(0.92, 0.12, 0.10), Vector3(0, 0, -1), Vector3(-1.0, -0.15, 0.0), "palm", "flat", 1.0 - twirl)
	else:
		var at: Vector3 = to_me * ((mate._rel(mate.j.sh_r) as Transform3D).origin + Vector3(0.004, 0.030, 0.006) * H)
		f._hand(p, 1.0, at, Vector3(-0.15, 0.20, 0.95), Vector3(0.05, -0.95, -0.15), Vector3(1.0, -0.35, 0.0), "palm", "drape", 1.0 - twirl)
		if twirl > 0.02:      # 空着的手往外一甩
			f._hand(p, 1.0, f._on_hips(Vector3(0.170, 0.110, 0.020) * H).lerp(at, 1.0 - twirl), Vector3(0.75, -0.45, 0.35), Vector3(-0.2, -0.9, 0.1), Vector3(1.0, -0.2, -0.6), "palm", "soft", 1.0)


## 脸：生手低头看脚、嘴里数着；熟了看着对方。踩着了一个龇牙一个捂不住笑；慢晃的把头靠上去
func _mood(p: Dictionary, lead: bool, kid: bool, slow: bool, skill: float, t: float, b: float, bank: float, twirl: float, ouch: float, laugh: float, close: float, mate: Node3D) -> void:
	var up := clampf((mate.height * mate.scale.x - f.height * f.scale.x) * 2.2, -0.35, 0.35)
	var shy := 1.0 - smoothstep(0.30, 0.62, skill)
	var peek := shy * float(not kid and not slow) * (0.35 + 0.65 * float(_chance(int(floorf(b / 3.0)), 1.3) < 0.55))      # 低头看脚
	p.look = Vector2(-0.05, up).lerp(Vector2(0.0, -0.75), peek * (1.0 - twirl))
	_add(p, "neck", Vector3(-0.10 * up + 0.22 * peek * (1.0 - twirl), 0.10, 0.06 * bank))
	p.smile = 0.42 + 0.20 * float(kid) + 0.30 * twirl
	p.happy = 0.20 + 0.40 * twirl + 0.30 * float(kid)
	p.open = 0.14 * absf(sin(b * PI)) * peek                        # 嘴里数一二三
	p.brow_up = 0.20 + 0.30 * twirl
	p.flush = 0.35 * float(mate.stage in ["teen", "young"])
	if ouch > 0.0:
		var victim := not lead
		_add(p, "neck", Vector3(0.26, 0.0, 0.0) * ouch)
		p.look = (p.look as Vector2).lerp(Vector2(0.0, -0.85), ouch)
		p.smile = lerpf(float(p.smile), -0.35 if victim else -0.10, ouch)
		p.squint = 0.8 * ouch * float(victim)
		p.brow_knit = 0.7 * ouch * float(victim)
		p.wide = 0.8 * ouch * float(not victim)
		p.open = 0.30 * ouch
		p.brow_up = 0.7 * ouch * float(not victim)
		f._dip(p, 0.014 * f.height * absf(sin(b * PI * 2.0)) * ouch * float(victim))
	if laugh > 0.0:
		p.smile = lerpf(float(p.smile), 0.95, laugh)
		p.happy = lerpf(float(p.happy), 0.85, laugh)
		p.open = 0.35 * laugh * (0.5 + 0.5 * absf(sin(b * PI * 2.0)))
		f._bend(p, 0.05 * laugh * (0.5 + 0.5 * sin(b * PI * 4.0)), 0.0, 0.0, 0.5)
	if close > 0.0:
		_add(p, "neck", Vector3(0.10 if not lead else 0.05, -0.18, (-0.24 if not lead else -0.12)) * close)
		p.happy = lerpf(float(p.happy), 0.95, close * _beat(fposmod(t, 13.0), 1.0, 2.2, 9.0, 10.5))      # 眼睛闭一阵
		p.smile = lerpf(float(p.smile), 0.50, close)
