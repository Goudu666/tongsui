extends RefCounted
## 走着玩的城和规则之间的一座桥：城里的东西（walk.gd、deeds/）只认它，不管规则跑在服务器上、这台手机里，还是对面那台手机里。
## main.gd 那边喂（walk/city_view.gd），城里这边用：send 发一条，life / world 是最新的两份，三个信号说变了。
## 只试走、没有规则的时候 walk.rules 是 null。

signal snapshot(d: Dictionary)           ## 进房、换岁数：整份快照
signal world_changed(d: Dictionary)      ## 一秒五回：整份 WORLD（已经补全，不是增量）
signal log_added(entries: Array)         ## 长卷多了几条

var net: Node = null                     ## net/lifeline_client.gd
var role := "qing"
var names := {}
var content := {}
var life := {}
var world := {}


func send(op: int, body: Dictionary) -> void:
	if net != null:
		net._send(op, body)


func person(who := "") -> Dictionary:
	var all: Variant = life.get("persons")
	var p: Variant = all.get(who if who != "" else role) if all is Dictionary else null
	return p if p is Dictionary else {}


## WORLD 里这个人那一行
func actor(who := "") -> Dictionary:
	var all: Variant = world.get("actors")
	var a: Variant = all.get(who if who != "" else role) if all is Dictionary else null
	return a if a is Dictionary else {}


func take_snapshot(d: Dictionary) -> void:
	if d.get("life") is Dictionary:
		life = d.life
	snapshot.emit(d)


func take_world(d: Dictionary) -> void:
	world = d
	world_changed.emit(d)


func take_logs(entries: Array) -> void:
	log_added.emit(entries)
