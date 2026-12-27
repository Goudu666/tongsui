extends "res://scripts/pursuit/part.gd"
## 十级往上，一层功夫一样新的（服务器那头是 server/src/part_master.ts，docs/PURSUITS.md 3j）：
## 有人跟着学、有人点名来要、街上起的叫法。来问走服务器的 asks，出师、交出去走做成了那张卡，这儿只摆一张小签和顶上的叫法。

const T := preload("res://scripts/pursuit/free_text.gd")


func mine() -> Dictionary:
	return T.dict(now.get(str(ui.m.my_role)))


## 顶上那条里，几层功夫前头挂的叫法
func style() -> String:
	return str(mine().get("style", ""))


## 点名的那件快交了就摆它，别的时候摆跟着学的那位
func note() -> Dictionary:
	var kid := T.list(mine().get("kid"))
	var order := T.list(mine().get("order"))
	if order.size() == 2:
		return {"title": "点名 · " + str(order[0]), "short": "点名的", "pct": int(order[1])}
	if kid.size() == 2:
		return {"title": "跟着学 · " + str(kid[0]), "short": str(kid[0]), "pct": int(kid[1])}
	return {}
