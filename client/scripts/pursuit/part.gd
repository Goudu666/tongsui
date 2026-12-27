extends RefCounted
## 自由日子的一个口子（docs/PURSUITS.md 第 7 节）：工作、家、街坊、两个人、盼头各有一个 parts/<名>.gd 继承它，
## 服务器那头是 server/src/part_<名>.ts。没改的函数当没有。要问人就走服务器的 asks，别自己摆按钮、弹卡。

var ui: Control                    ## free_ui.gd。ui.m 是 main.gd
var key := ""                      ## 「home」这样的名字
var now: Dictionary = {}           ## WORLD.part_<名>，服务器那头 view 给的


## 「想做点什么」那页顶上多一个签：{ mark 一个字, name 叫什么, sub 小字 }。{} 是不摆
func tab() -> Dictionary:
	return {}


## 点了那个签，底下摆什么。每回都是空的 box，改了东西叫 ui.refill()。
## 写了 page 的那条线点进去走 fill_line(box)，没写这个函数就照旧摆
func fill(_box: VBoxContainer) -> void:
	pass


## 造好以后叫一回：要自己常驻一块小东西的，在这儿 ui.add_child
func setup() -> void:
	pass


## WORLD 来了新的一份。was 是上一份
func on_state(_was: Dictionary) -> void:
	pass


## 快照（进门、过了一天）里只发给我的那一份，服务器那头 sight 给的
func on_sight(_mine: Dictionary) -> void:
	pass


## 发了 send 以后服务器那头 reply 回来的那一份
func on_reply(_got: Dictionary) -> void:
	pass


## 做着的时候，顶上那条底下多一张小签：{ title 写什么, pct 几成（不写就没有条）, step 后头再跟一句, short 地方窄的时候 title 换成它 }。{} 是不摆
func note() -> Dictionary:
	return {}


## 这种做法摆出来是灰的，返回写什么；"" 是不管。服务器那头写 cant，两边要一致
func lock(_hobby: Dictionary, _way: Dictionary) -> String:
	return ""


## 挑的那页，这种做法的票上写去哪儿做。"" 是不管，照旧写
func place(_hobby: Dictionary, _way: Dictionary) -> String:
	return ""


## 每一帧。停着没停着都来
func tick(_delta: float) -> void:
	pass


## 发给服务器那头的 hear
func send(body: Dictionary) -> void:
	var out := body.duplicate()
	out["part"] = key
	ui.send(out)
