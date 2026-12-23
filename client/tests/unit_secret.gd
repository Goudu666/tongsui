extends SceneTree
## 没告诉 TA 的事的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_secret.gd
## 查 ui/secret_card.gd：过日子时那一句、走完以后一件一行怎么写、我一直不知道的先折着、点开了才有字。
## 规则在服务器（server/src/secret.ts，server/test/wants.test.mjs 钉着）。docs/WANTS.md。

const Secret := preload("res://scripts/ui/secret_card.gd")
const NAMES := {"qing": "小满", "mei": "阿蘅"}

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func labels(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Label and c.text != "":
			out.append(c.text)
		out.append_array(labels(c))
	return out


func buttons(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(buttons(c))
	return out


func _initialize() -> void:
	check(Secret.hush_line("阿蘅") == "阿蘅有件事，没跟你说。", "当时那一句")
	var life := {"secrets": [
		{"role": "qing", "age": 24, "text": "小满交的钱。", "knew": true, "knewAge": 43.0},
		{"role": "mei", "age": 25, "text": "阿蘅接的电话。", "knew": false},
		{"role": "mei", "age": 36, "text": "阿蘅编的瞎话。", "knew": true, "knewAge": 45, "told": true},
		{"role": "qing", "age": 50, "text": "小满没说的。", "knew": false},
	]}
	var rows: Array = Secret.rows(life, NAMES, "qing")
	check(rows.size() == 4, "一件一行")
	check(rows[0].note == "阿蘅 43 岁知道的", "对方自己碰上的：" + str(rows[0].note))
	check(rows[1].note == "小满到最后也不知道" and rows[1].sealed, "我一直不知道的，先折着")
	check(rows[2].note == "阿蘅 45 岁自己说的" and not rows[2].sealed, "说了的：" + str(rows[2].note))
	check(rows[3].note == "阿蘅到最后也不知道" and not rows[3].sealed, "我自己瞒的不用折")
	check(Secret.rows({}, NAMES, "qing").is_empty() and Secret.rows({"secrets": null}, NAMES, "qing").is_empty(), "老服务器不给，就没有")

	var box := VBoxContainer.new()
	root.add_child(box)
	check(Secret.add(box, {}, NAMES, "qing") == null and box.get_child_count() == 0, "一件都没有就不摆")
	var card: Control = Secret.add(box, life, NAMES, "qing")
	var b := buttons(card)
	check(b.size() == 1, "只有一件折着")
	check(not "阿蘅接的电话。" in labels(card), "折着的不露字")
	b[0].pressed.emit()
	check("阿蘅接的电话。" in labels(card), "点开了才有字")
	if fails > 0:
		quit(1)
		return
	print("✓ 没告诉 TA 的事：当时一句、走完一件一行、不知道的自己点开")
	quit(0)
