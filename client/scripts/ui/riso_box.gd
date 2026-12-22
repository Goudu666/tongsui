extends StyleBox
## 所有按钮、卡片、弹窗、提示条共用的框：一张纸，一圈手画的墨线，底下错开一点（ui/paper.gd → sheet）。
## （名字还是孔版那时候的，改了外形没改用法。）

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")

# 都要 @export：Resource.duplicate() 只拷导出的属性，不然复制出来的框会丢掉填色和按下的位移
@export var fill := P.PAPER
@export var ink := P.INK                 ## 墨线的颜色
@export var line := 3.0                  ## 墨线多粗
@export var block := P.SHADE             ## 底下错开的那一层；透明 = 没有
@export var block_offset := Vector2(5, 6)
@export var hatch := false               ## 底下那一层淡一档（锁着的、次要的）
@export var shift := Vector2.ZERO        ## 整体挪动（按下时压到底下那层上）
@export var invert := false              ## 选中：纸面换成 block 那个颜色，底下是影子
@export var radius := Paper.ROUND


static func make(p_block: Color, p_offset := 6.0, margin := 40.0) -> StyleBox:
	var b := new()
	b.block = p_block
	b.block_offset = Vector2(p_offset, p_offset)
	b.set_content_margin_all(margin)
	return b


func _draw(ci: RID, rect: Rect2) -> void:
	var under := P.SHADE if invert else Color(block, block.a * (0.4 if hatch else 1.0))
	if block.a <= 0.0:
		under.a = 0.0
	if under.a > 0.0 and block_offset != Vector2.ZERO:
		Paper.fill(ci, Paper.outline(Rect2(rect.position + block_offset, rect.size), radius), under)
	Paper.sheet(ci, Rect2(rect.position + shift, rect.size), block if invert else fill, ink if line > 0.0 else Color(0, 0, 0, 0), Color(0, 0, 0, 0), Vector2.ZERO, line, radius)
