extends RefCounted
## 停下来的日子里，头一回只看见手上这一件事；别的一样一样露面（docs/PURSUITS.md 6）。
## 数的是这台手机上一共练过几轮，和小纸条记在一处（user://guide.cfg），换一世、换个人生都不重来。
## 露面不配说明：东西自己跳出来一下，点了就知道是什么。

const SafeFile := preload("res://scripts/net/safe_file.gd")
const SAVE := "user://guide.cfg"
## 练到第几轮露面（平常快慢一轮二十秒）
const AT := {
	"swap": 3,      ## 换一样：头一回升级前后
	"aims": 6,      ## 左边那三样盼头，和挑的那页上它的签
	"speed": 10,    ## 快慢
	"slips": 15,    ## 口子的小签：今天要交的、家里攒着的
	"pages": 15,    ## 挑的那页上「家」「和 TA」的签
}
const ALL := 99
const OLD_LV := 4       ## 有一样到过这一级的、不是头一世的，不是新手

static var seen_all := false    ## 单测、出图：别藏

var n := 0


func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		n = int(cfg.get_value("hobby", "rounds", 0))


func open(what: String) -> bool:
	return seen_all or n >= int(AT[what])


## 又练了一轮。回这一轮新露面的那几样
func count() -> Array:
	if n >= ALL:
		return []
	_mark(n + 1)
	return AT.keys().filter(func(k): return int(AT[k]) == n)


## 看得出是老手的，全露出来
func meet(mine: Dictionary, life: int) -> void:
	if n < ALL and (life > 1 or mine.values().any(func(r): return r is Array and not r.is_empty() and int(r[0]) >= OLD_LV)):
		_mark(ALL)


func _mark(to: int) -> void:
	n = to
	if n > int(AT.values().max()) and n < ALL:
		n = ALL
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	cfg.set_value("hobby", "rounds", n)
	SafeFile.save(cfg, SAVE)
