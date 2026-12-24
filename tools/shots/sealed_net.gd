extends "res://scripts/net/lifeline_client.gd"
## 截图用的假服务器，只管封着的那几张纸（真的那份在 server/src/sealed.ts）：写了就封上，拆了就把字给出来，隔一会儿 TA 也跟着拆。

var cards: Array = []
var words := {}               ## "box.qing" → 那行字
var pen: Array = []
var answer := true            ## TA 会不会跟着拆


func is_online() -> bool:
	return true


func go_offline() -> void:
	pass


func put(k: String, from: String, n: int, at: int, st: String, can := false, wrote := 0) -> void:
	var c := {"k": k, "from": from, "n": n, "at": at, "st": st, "past": false}
	if can:
		c["can"] = true
	if wrote > 0:
		c["wrote"] = wrote
	cards.append(c)


func push() -> void:
	sealed_state.emit({"list": cards.duplicate(true), "pen": pen})


func seal_line(kind: String, text: String) -> void:
	await get_tree().create_timer(0.1).timeout
	for c in cards:
		if c.k == kind and c.from == "qing":
			c.erase("can")
			c.st = "sealed"
			words[kind + ".qing"] = text
	push()


func read_line(kind: String, n: int) -> void:
	await get_tree().create_timer(0.1).timeout
	_open(kind, "mei", n)
	push()
	if answer:
		await get_tree().create_timer(6.0).timeout
		_open(kind, "qing", n)
		push()


func _open(kind: String, from: String, n: int) -> void:
	for c in cards:
		if c.k == kind and c.from == from and int(c.n) == n:
			c.st = "read"
			c["opened"] = 65
			c["text"] = str(words.get(kind + "." + from, ""))


func hold_line(_on: bool) -> void:
	pass
