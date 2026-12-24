extends RefCounted
## 体型：两位主角五个岁数，身架子各往一头推（形状语言）。孩子圆墩墩，少年抽条、胳膊腿细长，青年肩宽腿长，
## 中年厚实、腿显短，老了肩往下塌、人矮下去。
##
## 不重捏模型，也不重做衣服：改的是蒙皮的绑定，每根骨头管的那一截肉连着外头的布一起粗一点、厚一点、长一点，
## 四季、家境几十身衣服都跟着走。绑定里的缩放不往下传，肩膀宽了，胳膊不会跟着变粗。

## 骨头（不带左右）→ 是原来的几倍。躯干写（左右, 上下, 前后）；
## 脖子、胳膊、腿写粗细，long 腿长，reach 胳膊长（腿长了胳膊得跟着，不然牵手、铲土都够不着），shoulder 肩宽
const OF := {
	"qing_childhood": {"spine": Vector3(1.05, 1, 1.09), "arm": 1.07, "leg": 1.08, "long": 0.95},
	"mei_childhood": {"spine": Vector3(1.04, 1, 1.07), "arm": 1.07, "leg": 1.09, "long": 0.95},
	"qing_teen": {"chest": Vector3(0.95, 1, 0.94), "spine": Vector3(0.94, 1, 0.93), "hips": Vector3(0.95, 1, 0.95), "neck": 0.95, "arm": 0.90, "leg": 0.90, "long": 1.07, "reach": 1.05, "shoulder": 0.96},
	"mei_teen": {"chest": Vector3(0.97, 1, 0.97), "spine": Vector3(0.94, 1, 0.96), "neck": 0.94, "arm": 0.92, "leg": 0.92, "long": 1.06, "reach": 1.04, "shoulder": 0.96},
	"qing_young": {"chest": Vector3(1.06, 1, 1.03), "spine": Vector3(0.96, 1, 0.96), "hips": Vector3(0.95, 1, 0.96), "long": 1.05, "reach": 1.05, "shoulder": 1.08},
	"mei_young": {"spine": Vector3(0.95, 1, 0.96), "neck": 0.94, "arm": 0.94, "leg": 0.97, "long": 1.06, "reach": 1.045},
	"qing_middle": {"chest": Vector3(1.10, 1, 1.14), "spine": Vector3(1.13, 1, 1.23), "hips": Vector3(1.08, 1, 1.13), "neck": 1.12, "arm": 1.12, "leg": 1.08, "long": 0.94, "shoulder": 1.09},
	"mei_middle": {"chest": Vector3(1.05, 1, 1.07), "spine": Vector3(1.06, 1, 1.10), "hips": Vector3(1.09, 1, 1.10), "arm": 1.07, "leg": 1.06, "long": 0.95, "shoulder": 1.02},
	"qing_old": {"chest": Vector3(0.96, 1, 1.05), "spine": Vector3(1.02, 1, 1.14), "neck": 0.92, "arm": 0.93, "leg": 0.92, "long": 0.89, "shoulder": 0.91},
	"mei_old": {"chest": Vector3(1.03, 1, 1.07), "spine": Vector3(1.12, 1, 1.15), "hips": Vector3(1.10, 1, 1.10), "neck": 0.95, "long": 0.87, "shoulder": 0.94},
}

static var plain := false    ## 量衣服、量带子（tools/art/bags.gd）的时候关掉：带子是照原来的身子量的，挂上去再跟着布一起变

const ARM := {"sh_": "el_", "sb_": "el_", "el_": "hand_", "eb_": "hand_", "tw_": "hand_"}
const LEG := {"th_": "kn_", "hb_": "kn_", "kn_": "an_", "kb_": "an_"}


## 改骨架：腿长短、肩宽窄。返回新的 [spec, joints]，原来的不动
static func rig(who: String, spec: Dictionary, joints: Dictionary) -> Array:
	var b: Dictionary = {} if plain else OF.get(who, {})
	if b.is_empty():
		return [spec.duplicate(), joints]
	var s := spec.duplicate()
	var at := joints.duplicate(true)
	var long: float = b.get("long", 1.0)
	var wide: float = b.get("shoulder", 1.0)
	var reach: float = b.get("reach", 1.0)
	var drop := (absf(at.kn_l[1]) + absf(at.an_l[1])) * (long - 1.0)
	for side: String in ["l", "r"]:
		for n: String in ["kn_", "kb_", "an_"]:
			at[n + side] = (at[n + side] as Array).map(func(x: float) -> float: return x * long)
		for n: String in ["sh_", "sb_"]:
			at[n + side][0] = float(at[n + side][0]) * wide
		for n: String in ["el_", "eb_", "tw_", "hand_"]:
			at[n + side] = (at[n + side] as Array).map(func(x: float) -> float: return x * reach)
	at.hips[1] = float(at.hips[1]) + drop
	for key: String in ["thigh", "shin"]:
		s[key] = float(s[key]) * long
	for key: String in ["upper", "fore"]:
		s[key] = float(s[key]) * reach
	for key: String in ["hip_y", "shoulder_y", "height"]:
		s[key] = float(s[key]) + drop
	s.sh_half = float(s.sh_half) * wide
	s.grown = drop          # 比捏好的模型高了多少
	return [s, at]


## 改蒙皮：joints 是没改过的那份（绑定时的样子）
static func skin(who: String, sk: Skin, joints: Dictionary) -> Skin:
	var b: Dictionary = {} if plain else OF.get(who, {})
	if b.is_empty() or sk == null:
		return sk
	var out: Skin = sk.duplicate()
	for i in out.get_bind_count():
		var n := str(out.get_bind_name(i))
		var stem := n.left(-1)
		var side := n.right(1)
		var size := Basis.IDENTITY
		if ARM.has(stem):
			size = _limb(joints[str(ARM[stem]) + side], b.get("arm", 1.0), b.get("reach", 1.0))
		elif LEG.has(stem):
			size = _limb(joints[str(LEG[stem]) + side], b.get("leg", 1.0), b.get("long", 1.0))
		elif n == "neck":
			size = Basis.from_scale(Vector3(b.get("neck", 1.0), 1.0, b.get("neck", 1.0)))
		elif n in ["chest", "spine", "hips"]:
			size = Basis.from_scale(b.get(n, Vector3.ONE))
		elif stem == "cl_":
			size = Basis.from_scale(Vector3(b.get("shoulder", 1.0), 1.0, (b.get("chest", Vector3.ONE) as Vector3).z))
		else:
			continue
		out.set_bind_pose(i, Transform3D(size, Vector3.ZERO) * out.get_bind_pose(i))
	return out


## 顺着骨头长 long 倍，垂直的两向粗 thick 倍
static func _limb(to: Array, thick: float, long: float) -> Basis:
	var d := Vector3(to[0], to[1], to[2]).normalized()
	var k := long - thick
	return Basis(Vector3(thick + k * d.x * d.x, k * d.x * d.y, k * d.x * d.z), Vector3(k * d.x * d.y, thick + k * d.y * d.y, k * d.y * d.z), Vector3(k * d.x * d.z, k * d.y * d.z, thick + k * d.z * d.z))
