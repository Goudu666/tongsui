extends RefCounted
## 顶上那排小签（主线、拉钩、习惯、心思、信、搭车）怎么排。只排一排，绝不另起一行：
## 12-24 以前各排各的，放不下就往下折，成年以后折成两三排，加上牌子把上头四成画面都盖住了。
## 放不下的时候一步一步让：主线先只留章名 → 后头的小签从末尾起只留印（字收掉，点开还是那张卡）。
## HUD 收着的时候（hud.slim）小签跟在关口那条的右边，同一行；零花钱、主线不摆，心思只留印。
##
## 谁要摆小签：有一个 tag（按钮）和一个 tag_w()（字写全了多宽）；画的时候宽度到不了字那儿就只画印（tiny）。

const Hud := preload("res://scripts/ui/hud.gd")
const GAP := 12.0
const TINY := Hud.TAG_H + 8.0


static func tiny(tag: Control) -> bool:
	return tag.size.x <= TINY + 0.5


static func lay(m: Node) -> void:
	var hud: Hud = m.hud
	if m.hobby.on():  # 停下来做爱好：那一排让给手上在做的东西
		for owner in [m.promises, m.habits, m.focus, m.sealed, m.lifts]:
			if owner != null:
				owner.tag.visible = false
		return
	var tags: Array = []
	var wide: Array = []
	for owner in [m.promises, m.habits, m.focus, m.sealed, m.lifts]:
		if owner != null and owner.tag.visible:
			tags.append(owner.tag)
			wide.append(TINY if hud.slim and owner == m.focus and not owner.due() else float(owner.tag_w()))
	var at := hud.tags_at()
	var plan := fit(hud.tags_room(), hud.lead_w(false), hud.lead_w(true), wide)
	hud.story_brief = plan.brief
	var x: float = at.x + hud.lead_w(plan.brief)
	for i in tags.size():
		tags[i].size = Vector2(plan.widths[i], Hud.TAG_H)
		tags[i].position = Vector2(x, at.y)
		x += plan.widths[i] + GAP


## 一排里谁让、让到多宽。lead 是零花钱加主线占的宽（带后头的空），lead_brief 是主线只留章名时的。纯函数，单测 unit_tag_row.gd
static func fit(room: float, lead: float, lead_brief: float, wide: Array) -> Dictionary:
	var widths: Array = wide.duplicate()
	var need := func(head: float) -> float:
		var sum := head
		for w in widths:
			sum += float(w) + GAP
		return sum - GAP
	if need.call(lead) <= room:
		return {"brief": false, "widths": widths}
	var i := widths.size() - 1
	while i >= 0 and need.call(lead_brief) > room:
		widths[i] = minf(widths[i], TINY)
		i -= 1
	return {"brief": true, "widths": widths}
