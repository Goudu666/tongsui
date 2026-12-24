extends SceneTree
## 站得住站不住：按真人各节身体的重量算出全身重心，看它落不落在两只脚围成的那块地上；
## 一条腿承重时重心该偏向那条腿。单位毫米，--say 把数打出来。
##   godot --headless --path client -s res://tests/unit_balance.gd -- --say
## 各节的重量和重心位置：de Leva 1996（Zatsiorsky 的数据），[女的占几成, 女的重心在哪, 男的占几成, 男的重心在哪]

const Figure := preload("res://scripts/world3d/figure3d.gd")
const LIMBS := {
	"upper": [0.0255, 0.5754, 0.0271, 0.5772, "sh_", "el_"], "fore": [0.0138, 0.4559, 0.0162, 0.4574, "el_", "hand_"], "hand": [0.0056, 0.7474, 0.0061, 0.79, "hand_", ""],
	"thigh": [0.1478, 0.3612, 0.1416, 0.4095, "th_", "kn_"], "shank": [0.0481, 0.4352, 0.0433, 0.4395, "kn_", "an_"], "foot": [0.0129, 0.4014, 0.0137, 0.4415, "an_", "ft_"],
}
const HEAD := [0.0668, 0.0694]
const TRUNK := [0.4257, 0.4346]
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


## 全身重心（root 坐标，米）
static func centre(f: Node3D, girl: bool) -> Vector3:
	var g := 0 if girl else 2
	var sum := Vector3.ZERO
	var mass := 0.0
	for k: String in LIMBS:
		var q: Array = LIMBS[k]
		for n: String in ["l", "r"]:
			var a: Transform3D = f._rel(f.j[str(q[4]) + n])
			var b := a.origin
			if str(q[5]) != "":
				b = f._rel(f.j[str(q[5]) + n]).origin
			elif k == "hand":
				b = a * Vector3(0, -float(f._spec.hand) * 1.7, 0)
			else:
				b = a * Vector3(0, -float(f._spec.ankle) * 0.6, float(f._spec.foot) * 0.6)
			sum += a.origin.lerp(b, float(q[g + 1])) * float(q[g])
			mass += float(q[g])
	var hc: Array = f._spec.head_c
	var gi := 0 if girl else 1
	sum += (f._rel(f.j.head) * Vector3(hc[0], hc[1], hc[2])) * float(HEAD[gi])
	mass += float(HEAD[gi])
	# 躯干：髋关节中点到颈根，四成多一点的地方
	var neck: Vector3 = f._rel(f.j.neck).origin
	var hips: Vector3 = f._rel(f.j.hips).origin
	var mid: Vector3 = f._rel(f.j.chest).origin.lerp(f._rel(f.j.spine).origin, 0.35)
	sum += (neck * 0.28 + hips * 0.30 + mid * 0.42) * float(TRUNK[gi])
	mass += float(TRUNK[gi])
	return sum / mass


func _initialize() -> void:
	var say := "--say" in OS.get_cmdline_user_args()
	for role in ["qing", "mei"]:
		for st in ["childhood", "teen", "young", "middle", "old"]:
			var f := Figure.new()
			root.add_child(f)
			f.build(role, st)
			f._seed = 2.0  # 呼吸、晃动的起点平时取自实例号：别处多建一个对象就换一个，阿蘅青年在 63.5 到 65.7 毫米之间跟着变（十个起点平均 64.4），量之前先钉住
			var worst_x := -INF
			var worst_z := -INF
			var share := 0.0
			var ahead := 0.0
			var n := 0
			f.animate(0.01)
			f._actor().deck.only("")          # 量的是站姿；小动作有自己的 unit_moves
			for i in 240:
				f.animate(0.05)
				if i < 40:
					continue
				var c := centre(f, role == "mei")
				var l: Vector3 = f._rel(f.j.an_l).origin
				var r: Vector3 = f._rel(f.j.an_r).origin
				var half: float = float(f._spec.foot) * 0.20
				worst_x = maxf(worst_x, maxf(c.x - (maxf(l.x, r.x) + half), (minf(l.x, r.x) - half) - c.x))      # 青年小满别着脚站，左脚在右脚外头
				worst_z = maxf(worst_z, maxf(c.z - (maxf(l.z, r.z) + float(f._spec.foot) * 0.72), (minf(l.z, r.z) - float(f._spec.foot) * 0.24) - c.z))
				# 站惯了的那只脚（dir = 1 时是右脚）分到几成
				var on_r := clampf((l.x - c.x) / (l.x - r.x if absf(l.x - r.x) > 0.001 else 0.001), 0.0, 1.0)
				share += on_r
				ahead += c.z - lerpf(l.z, r.z, on_r)
				n += 1
			if say:
				print("%s_%s 出边 左右 %4.0f 前后 %4.0f 毫米；右脚承重 %3.0f%%；重心在承重那只脚踝前 %3.0f 毫米" % [role, st, worst_x * 1000.0, worst_z * 1000.0, share / n * 100.0, ahead / n * 1000.0])
			check(worst_x < 0.0, "%s_%s 重心跑到脚外头去了：左右差 %.0f 毫米" % [role, st, worst_x * 1000.0])
			check(worst_z < 0.0, "%s_%s 重心跑到脚外头去了：前后差 %.0f 毫米" % [role, st, worst_z * 1000.0])
			check(ahead / n > 0.008 and ahead / n < 0.065, "%s_%s 重心该在脚踝前头一点，现在 %.0f 毫米" % [role, st, ahead / n * 1000.0])
			f.free()
	print("unit_balance ", "全过" if failed == 0 else "%d 处不对" % failed)
	quit(1 if failed > 0 else 0)
