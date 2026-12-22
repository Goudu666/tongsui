extends StyleBox
## 所有按钮、卡片、弹窗、提示条共用的框：一片剪出来的纸（ui/cut.gd → sheet），
## 上沿往右斜，黑边宽窄不匀，底下压一片错开的专色。
## （名字还是孔版那时候的，改了外形没改用法。）

const P := preload("res://scripts/ui/palette.gd")
const Cut := preload("res://scripts/ui/cut.gd")

# 都要 @export：Resource.duplicate() 只拷导出的属性，不然复制出来的框会丢掉填色和按下的位移
@export var fill := P.PAPER
@export var ink := P.INK                 ## 边的颜色
@export var line := 4.0                  ## 边最窄处多宽
@export var block := P.QING              ## 错位的色块；透明 = 不印
@export var block_offset := Vector2(8, 8)
@export var hatch := false               ## 色块印淡一档（锁着的、次要的）
@export var overshoot := 7.0             ## （孔版的线头，不用了，留着给老代码赋值）
@export var shift := Vector2.ZERO        ## 整体挪动（按下时压到色块上）
@export var invert := false              ## 选中：纸面换成 block 那个颜色，底下压墨
@export var lean := -1.0                 ## 斜切几个像素；负的 = 按高度自己算


static func make(p_block: Color, p_offset := 8.0, margin := 40.0) -> StyleBox:
	var b := new()
	b.block = p_block
	b.block_offset = Vector2(p_offset, p_offset)
	b.set_content_margin_all(margin)
	return b


func _draw(ci: RID, rect: Rect2) -> void:
	var l := Cut.lean_of(rect.size.y) if lean < 0.0 else lean
	# 斜出去的那一截从自己的地方里让出来：并排的按钮不会咬到一块儿
	var r := Rect2(rect.position + Vector2(l * 0.5, 0), rect.size - Vector2(l, 0))
	var under := Color(P.INK, block.a) if invert else block
	if under.a > 0.0 and block_offset != Vector2.ZERO:
		Cut.sheet(ci, Rect2(r.position + block_offset, r.size), Color(0, 0, 0, 0), Color(under, under.a * (0.45 if hatch else 1.0)), Color(0, 0, 0, 0), Vector2.ZERO, line, l, 3.0)
	Cut.sheet(ci, Rect2(r.position + shift, r.size), block if invert else fill, ink if line > 0.0 else Color(0, 0, 0, 0), Color(0, 0, 0, 0), Vector2.ZERO, line, l)
