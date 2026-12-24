extends RefCounted
## 一件事的结果算好算坏：配音和接话界面读同一句（audio/ 不许引用 duet/，所以搁在 ui/）。


## 选得一样，可是伤着了（吵翻了、都掉头走了）：不算想到一块儿去，不能乐
static func broke(e: Dictionary, ev: Dictionary) -> bool:
	if e.get("resonance") != true or not ev.get("resonance") is Dictionary or not e.get("choices") is Dictionary:
		return false
	var pick := str(e.choices.get("qing", ""))
	if pick != str(e.choices.get("mei", "")):
		return false
	var hit: Variant = ev.resonance.get(pick)
	return hit is Dictionary and hit.get("bond") is Dictionary and float(hit.bond.get("close", 0)) < 0.0
