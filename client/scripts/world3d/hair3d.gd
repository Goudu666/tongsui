extends RefCounted
## 发片头发怎么动：头一低，头发顺着重力垂下去；头一甩、人一停，发梢晚半拍跟上再荡两下（跟随、重叠动作）。
## 不一根根算，只算「头发往哪个方向垂」这一个方向，近根和发梢各一根阻尼弹簧；剩下的在着色器里按离根多远去弯。
## 着色器：shaders/3d/hair_card.gdshaderinc 的 hang_near、hang_far。

const NEAR := Vector2(95.0, 11.0)     ## 近根：刚度、阻尼。约一秒半个来回，很快停
const FAR := Vector2(38.0, 4.6)       ## 发梢：软一些，荡两三下
const DOWN := Vector3(0.0, -1.0, 0.0)
const REACH := 0.75                   ## 头歪了多少，头发最多垂过去几成（发根有劲，不会全垂直）

var mats: Array = []
var mesh: MeshInstance3D = null
var reach := REACH
var far := DOWN                       ## 发梢（或者下摆）现在往哪垂，骨头自己的坐标
var _near := DOWN
var _vn := Vector3.ZERO
var _vf := Vector3.ZERO
var _was := Vector3.INF               ## 上一帧头在哪、多快
var _vel := Vector3.ZERO


## px：头在屏幕上多高。头发是新人物身上最费的一块，看不出来的先省：
## 不到一百像素，一根根的影子不投；不到四十五像素，发梢半透明的那一遍也不画（再早就看得见锯齿）
func detail(px: float) -> void:
	if mesh == null:
		return
	var shade := mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if px > (90.0 if shade else 110.0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var solid: ShaderMaterial = mats[0]
	solid.next_pass = mats[1] if px > (40.0 if solid.next_pass != null else 50.0) else null


## head：头在世界里的位置和朝向（掰直的坐标，y 朝上）；wind：风往哪吹、多大（世界坐标）
func step(delta: float, head: Transform3D, wind: Vector3) -> void:
	var dt := clampf(delta, 0.0001, 0.05)
	var pull := Vector3.ZERO
	if delta > 0.12:
		_vel = Vector3.ZERO      # 卡了一大下：这一帧头挪了多远说明不了多快，不甩。不然前头的头发全飞到脑后，露出光头
	elif _was.is_finite() and _was.distance_to(head.origin) < 0.6:
		var v := (head.origin - _was) / dt
		pull = -((v - _vel) / dt).limit_length(14.0) / 9.8      # 头往前冲，头发往后甩
		_vel = _vel.lerp(v, 1.0 - exp(-dt * 25.0))
		pull -= _vel * 0.10                                      # 走着的时候迎面有风
	_was = head.origin
	var world := (DOWN + pull * 0.55 + wind).normalized()
	var want := head.basis.orthonormalized().inverse() * world
	want = DOWN.lerp(want, reach).normalized()
	var n := 2 if dt > 0.02 else 1
	var h := dt / n
	for i in n:
		_vn += ((want - _near) * NEAR.x - _vn * NEAR.y) * h
		_near = (_near + _vn * h).normalized()
		_vf += ((_near.lerp(want, 0.4) - far) * FAR.x - _vf * FAR.y) * h
		far = (far + _vf * h).normalized()
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("hang_near", _near)
		m.set_shader_parameter("hang_far", far)
