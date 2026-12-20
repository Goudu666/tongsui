extends Node
## 「显影」的管线：一张现实里的照片（或者相机取景）→ 青梅双色的线稿卡片。全在这台手机的显卡上算，照片不出手机。
##
## 三个 SubViewport 串着，每个里面一张铺满的图：
##   第 0 遍 xdog_src    摆正、裁成卡片的比例、只留亮度
##   第 1 遍 xdog_blur   横着模糊（两个尺度）
##   第 2 遍 xdog        竖着模糊完，出墨线，一版一版套色
## 旁边一张 40×30 的小图（_meter）量画面的明暗，定色阶：暗的照片、逆光的照片印出来才不会一片黑。
##
## 用法：
##   var dev := Develop.new(); add_child(dev)
##   dev.set_photo(img)  或者  dev.set_camera(feed)
##   某个 TextureRect.texture = dev.texture()
##   var card: Image = await dev.bake()
## 没有显卡的环境（--headless 的单测）里 bake() 给 null。

const P := preload("res://scripts/ui/palette.gd")
const SRC := preload("res://shaders/xdog_src.gdshader")
const BLUR := preload("res://shaders/xdog_blur.gdshader")
const XDOG := preload("res://shaders/xdog.gdshader")

const LONG := 800   ## 卡片的长边（像素）
const SHORT := 600
const SOURCE_MAX := 1600  ## 照片进来先缩到长边这么多：再大也只是白占显存
const METER := Vector2i(40, 30)
const METER_EVERY := 0.5

var portrait := false     ## 竖着的卡（来源是竖着的照片）
var quarter := 0          ## 顺时针转了几个 90 度
var mirror := false
var pan := Vector2.ZERO
var split := 0.5
var swap := false
var live := false         ## 来源是相机：色阶隔一会儿量一回

var _vps: Array[SubViewport] = []
var _rects: Array[TextureRect] = []
var _mats: Array[ShaderMaterial] = []
var _meter: SubViewport
var _meter_left := 0.0
var _levels := Vector3(0.0, 1.0, 1.0)  ## lo, hi, gamma
var _src_size := Vector2(4, 3)
var _y_plane := false
var _source: Texture2D
var _wide: bool


func _init(wide := false) -> void:
	_wide = wide
	for sh in [SRC, BLUR, XDOG]:
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.transparent_bg = true  # 第 1 遍把数存进 alpha
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var r := TextureRect.new()
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if sh != SRC else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var m := ShaderMaterial.new()
		m.shader = sh
		r.material = m
		vp.add_child(r)
		_vps.append(vp)
		_rects.append(r)
		_mats.append(m)
	_rects[1].texture = _vps[0].get_texture()
	_rects[2].texture = _vps[1].get_texture()
	_mats[2].set_shader_parameter("tone_tex", _vps[0].get_texture())
	for key in ["ink", "qing", "mei", "overlap", "paper"]:
		_mats[2].set_shader_parameter(key, {"ink": P.INK, "qing": P.QING, "mei": P.MEI, "overlap": P.OVERLAP, "paper": P.PAPER}[key])
	_meter = SubViewport.new()
	_meter.disable_3d = true
	_meter.size = METER
	_meter.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_meter)
	var mr := TextureRect.new()
	mr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mr.stretch_mode = TextureRect.STRETCH_SCALE
	mr.size = Vector2(METER)
	mr.texture = _vps[0].get_texture()
	_meter.add_child(mr)
	_apply()


## 卡片有多大
func card_size() -> Vector2i:
	if _wide:
		return Vector2i(1360, 765)  # 游戏内留影和明信片的照片窗同尺寸
	return Vector2i(SHORT, LONG) if portrait else Vector2i(LONG, SHORT)


## 显影出来的卡片（一直跟着来源和参数变）
func texture() -> Texture2D:
	return _vps[2].get_texture()


## 相册里的一张照片。竖着的照片出竖着的卡；orientation 是照片里记的 EXIF 方向（1 ~ 8，见 PhotoAlbum.exif_orientation）
func set_photo(img: Image, orientation := 1) -> void:
	var k := float(SOURCE_MAX) / float(maxi(img.get_width(), img.get_height()))
	if k < 1.0:
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	live = false
	_y_plane = false
	_src_size = Vector2(img.get_size())
	_source = ImageTexture.create_from_image(img)
	var o := orientation_turn(orientation)
	quarter = int(o.quarter)
	mirror = bool(o.mirror)
	pan = Vector2.ZERO
	portrait = _turned_aspect() < 1.0
	_levels = Vector3(0.0, 1.0, 1.0)
	_meter_left = 0.0
	_rects[0].texture = _source
	_apply()


## 相机取景：tex 是相机的画面（RGB，或者 Y 平面），size 是它的像素大小。卡片永远横着（游戏锁横屏）
func set_camera(tex: Texture2D, size: Vector2, y_plane: bool, p_quarter := 0, p_mirror := false) -> void:
	live = true
	_y_plane = y_plane
	_src_size = size if size.x > 0.0 and size.y > 0.0 else Vector2(4, 3)
	_source = tex
	quarter = posmod(p_quarter, 4)
	mirror = p_mirror
	pan = Vector2.ZERO
	portrait = false
	_rects[0].texture = _source
	_apply()


## 取景时按下快门：把这一帧留住（转正、裁好以后的亮度），之后就当一张照片处理
func freeze() -> bool:
	var img := _grab(_vps[0])
	if img == null:
		return false
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	live = false
	_y_plane = false
	_src_size = Vector2(img.get_size())
	_source = ImageTexture.create_from_image(img)
	quarter = 0
	mirror = false
	pan = Vector2.ZERO
	_rects[0].texture = _source
	_apply()
	return true


## 再转 90 度（照片方向不对的时候手动摆）
func turn() -> void:
	quarter = (quarter + 1) % 4
	if not live:
		portrait = _turned_aspect() < 1.0
	pan = Vector2.ZERO
	_apply()


## 三块版各印到哪儿了（0 ~ 1）
func set_plates(q: float, m: float, k: float) -> void:
	_mats[2].set_shader_parameter("plate_qing", q)
	_mats[2].set_shader_parameter("plate_mei", m)
	_mats[2].set_shader_parameter("plate_ink", k)


func set_split(v: float, p_swap: bool) -> void:
	split = clampf(v, 0.1, 0.9)
	swap = p_swap
	_apply()


func set_pan(v: Vector2) -> void:
	pan = v.clamp(-Vector2.ONE, Vector2.ONE)
	_apply()


## 把卡片烤成一张图。要在场景树里调用；等几帧让三遍都画完
func bake(roll := false) -> Image:
	if not is_inside_tree():
		return null
	_measure()
	if roll and DisplayServer.get_name() != "headless":
		# 照相馆：在相纸上先走两道专色，后面紧跟着压墨线。
		var press := create_tween()
		press.tween_method(func(t: float):
			set_plates(smoothstep(0, 0.60, t), smoothstep(0.12, 0.74, t), smoothstep(0.35, 1, t)),
			0.0, 1.0, P.T_SLOW + P.T_FAST)
		await press.finished
		await RenderingServer.frame_post_draw
	else:
		for i in 5:
			await get_tree().process_frame
	if not is_inside_tree():
		return null
	var img := _grab(_vps[2])
	if img != null:
		img.convert(Image.FORMAT_RGB8)
	return img


func _turned_aspect() -> float:
	var s := _src_size
	return (s.y / s.x) if quarter % 2 == 1 else (s.x / s.y)


func _apply() -> void:
	var size := card_size()
	for i in 3:
		_vps[i].size = size
		_rects[i].size = Vector2(size)
	var m0 := _mats[0]
	m0.set_shader_parameter("y_plane", _y_plane)
	m0.set_shader_parameter("quarter", quarter)
	m0.set_shader_parameter("mirror", mirror)
	m0.set_shader_parameter("src_aspect", _turned_aspect())
	m0.set_shader_parameter("card_aspect", float(size.x) / float(size.y))
	m0.set_shader_parameter("pan", pan)
	_mats[2].set_shader_parameter("split", split)
	_mats[2].set_shader_parameter("swap", swap)
	_set_levels(_levels)


func _set_levels(v: Vector3) -> void:
	_levels = v
	for m in [_mats[1], _mats[2]]:
		m.set_shader_parameter("lo", v.x)
		m.set_shader_parameter("hi", v.y)
		m.set_shader_parameter("gamma", v.z)


func _process(delta: float) -> void:
	_meter_left -= delta
	if _meter_left <= 0.0:
		# 照片：头几帧量准了就不再量；取景：一直量，慢慢跟过去
		_meter_left = METER_EVERY
		_measure()


func _measure() -> void:
	var img := _grab(_meter)
	if img == null:
		return
	var lum := PackedFloat32Array()
	for y in img.get_height():
		for x in img.get_width():
			lum.append(img.get_pixel(x, y).r)
	var want := levels_of(lum)
	_set_levels(_levels.lerp(want, 0.5) if live else want)


static func _grab(vp: SubViewport) -> Image:
	if DisplayServer.get_name() == "headless":
		return null  # 没有显卡：问了也是空的，还报一行错
	var tex := vp.get_texture() if vp != null else null
	var img: Image = tex.get_image() if tex != null else null
	return null if img == null or img.is_empty() else img


## 从一把亮度里定色阶（纯计算，单测用）：最暗的 2% 当黑、最亮的 2% 当白，中间值摆到 0.52 上下。
## 返回 Vector3(lo, hi, gamma)
static func levels_of(lum: PackedFloat32Array) -> Vector3:
	if lum.size() < 8:
		return Vector3(0.0, 1.0, 1.0)
	var s := lum.duplicate()
	s.sort()
	var n := s.size()
	var lo := float(s[int(n * 0.02)])
	var hi := float(s[int(n * 0.98)])
	if hi - lo < 0.08:
		# 一片灰（雾天、白墙）：别硬拉，拉开了全是噪点
		var mid := (lo + hi) * 0.5
		lo = maxf(0.0, mid - 0.04)
		hi = minf(1.0, lo + 0.08)
	var med := clampf((float(s[n / 2]) - lo) / (hi - lo), 0.05, 0.95)
	var gamma := clampf(log(0.52) / log(med), 0.55, 1.8)
	return Vector3(lo, hi, gamma)


## EXIF 方向（1 ~ 8）→ 显示时要顺时针转几个 90 度、要不要镜像
static func orientation_turn(orientation: int) -> Dictionary:
	match orientation:
		2: return {"quarter": 0, "mirror": true}
		3: return {"quarter": 2, "mirror": false}
		4: return {"quarter": 2, "mirror": true}
		5: return {"quarter": 1, "mirror": true}
		6: return {"quarter": 1, "mirror": false}
		7: return {"quarter": 3, "mirror": true}
		8: return {"quarter": 3, "mirror": false}
	return {"quarter": 0, "mirror": false}
