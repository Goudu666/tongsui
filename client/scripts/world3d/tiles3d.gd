## 高通的显卡（Adreno）先拿一张 8 × 8 一格的粗深度图筛一遍，整格整格地丢掉「反正被挡住」的画面（LRZ）。
## 12-31 在三星 S25 Ultra 上它丢错了：衣服、脸、头发成格地没了，露出后头描边那层黑壳，人成了马赛克，背景没事。
## 认出是这家的显卡，就把人身上的着色器换成不走那道筛子的写法：
##   一、每个面自己报深度（shaders/3d/own_depth.gdshaderinc），显卡对这一笔就不敢再整格丢；
##   二、描边退回 12-24 以前那份实的（figure_line_solid），不再「半透明又写深度」。
## 别家的显卡一个字不改。电脑上想看打开以后的样子：启动时带 -- --tile-gpu。细说见 docs/STAGE3D.md「手机上」。
extends RefCounted

const DIR := "res://shaders/3d/%s.gdshader"
## 人身上、手里会用到的。新写人的着色器：fragment 第一行放 OWN_DEPTH，名字加在这儿（unit_tiles 看着）
const WORN := ["anime_skin", "anime_mouth", "anime_eye", "anime_eye_over", "anime_ink", "anime_ink_over", "anime_white", "anime_white_over",
	"cloth", "hair_card", "hair_card_soft", "figure", "figure_face", "figure_hair", "figure_line", "figure_line_solid",
	"human_skin", "human_eye", "human_lash", "human_mouth", "crowd", "sketch", "slate"]
const HEAD := "shader_type spatial;"

static var _kept: Array[Shader] = []   ## 攥着不放：放了再读，读回来的是没改过的
static var _done := false


static func fussy(gpu: String) -> bool:
	return "adreno" in gpu.to_lower()


static func rewrite(code: String) -> String:
	return code.replace(HEAD, HEAD + "\n#define TILE_GPU")


## 头一个人、头一张图搭起来以前叫一声；叫几遍都行
static func guard(force := false) -> void:
	if _done and not force:
		return
	_done = true
	if not (force or "--tile-gpu" in OS.get_cmdline_user_args() or fussy(RenderingServer.get_video_adapter_name())):
		return
	if not _kept.is_empty():
		return
	var solid: String = (load(DIR % "figure_line_solid") as Shader).code
	for file: String in WORN:
		var s: Shader = load(DIR % file)
		s.code = rewrite(solid if file == "figure_line" else s.code)
		_kept.append(s)
