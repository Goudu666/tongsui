extends RefCounted
## 新底模（半写实人体，json 里 human 为真）的骨架怎么接到动作上。
##
## 动作层（motion3d.gd）认的是一副「掰直了」的骨架：每根骨头顺着自己的 -Y 往下，不转的时候胳膊、腿都是直的。
## 真人模型绑定的姿势不是这样——上臂往外斜七度、小臂往前勾一点。硬套上去，两段 IK 算出来的手就差几厘米。
## 所以这里先把每根骨头掰直，记下掰了多少（twist）；写骨架的时候再折回去，蒙皮就和绑定时严丝合缝。
##   绑定姿势下，骨头 b 在直骨架里的朝向是 T(b)。直骨架这一帧转 R，骨头就转 T(父) · R · T(b)⁻¹，位置是 T(父) · p。

## 每根骨头照着哪个孩子掰直
const AIM := {"sh_": "el_", "sb_": "el_", "el_": "hand_", "eb_": "hand_", "tw_": "hand_", "hand_": "middle1_", "th_": "kn_", "hb_": "kn_", "kn_": "an_", "kb_": "an_"}
const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]


## bones：[[名字, 父亲序号]…]；at：名字 → 绑定姿势里相对父骨的偏移（各骨都不转）。
## 返回 {pos: 名字 → 直骨架里的偏移, twist: 名字 → T}
static func straighten(bones: Array, at: Dictionary) -> Dictionary:
	var twist := {}
	var pos := {}
	for b: Array in bones:
		var n: String = b[0]
		var v := _v(at[n])
		var up := Basis.IDENTITY if int(b[1]) < 0 else twist[bones[int(b[1])][0]] as Basis
		pos[n] = up.inverse() * v
		var t := Basis.IDENTITY
		var side := n.right(2)
		var stem := n.left(-1)
		if AIM.has(stem):
			t = Basis(Quaternion(Vector3.DOWN, _v(at[str(AIM[stem]) + n.right(1)]).normalized()))
		elif side in ["_l", "_r"]:
			for f: String in FINGERS:
				if n.begins_with(f):
					t = up
		twist[n] = t
	return {"pos": pos, "twist": twist}


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## 动作层里「身子多宽、手多长、胸口在哪、嘴在哪」是照旧模型的画法写的；换成真人的比例要折一下
static func fit(spec: Dictionary, at: Dictionary) -> Dictionary:
	var H := float(spec.height)
	var chest := _v(at.hips) + _v(at.spine) + _v(at.chest)
	var sh := _v(at.cl_l) + _v(at.sh_l)
	spec.hip_half = 0.095 * H             # 胯连肉半宽
	spec.hand = float(spec.hand) / 1.72   # 旧的一「手」是腕到指根再多一点，不是整只手
	# 绑定时耳朵比肩膀靠前多少；真人站直了耳朵大致在肩的正上方，多出来的靠收下巴（chin tuck）找回来
	var neck := _v(at.neck)
	var up := _v(at.head)
	var ahead := neck.z + up.z - _v(at.cl_l).z - _v(at.sh_l).z
	return {
		"tuck": clampf((ahead - 0.012) / maxf(up.length(), 0.05), 0.0, 0.34),
		# 胸前的点原来从旧胸骨关节算：旧的在肩下 0.1 个身高、身子正中
		"chest": Vector3(0.0, sh.y - 0.0995 * H, 0.026 - chest.z),
		"head": true,
	}


## 头上的点：旧的大头，眼睛在头心下面一点、嘴在 -0.66；真人五官占的地方长，嘴在 -1.15、下巴 -1.7（都以头半径为单位）。
## 日漫脸下半截短、脸面平：嘴在 -0.86，脸面往前只有真人的八成多
static func on_head(v: Vector3, flat := false) -> Vector3:
	var y := v.y + 0.2
	return Vector3(v.x, -0.33 + y * (1.8 if y < 0.0 and not flat else 1.15), v.z * (0.84 if flat and v.z > 0.0 else 1.0))
