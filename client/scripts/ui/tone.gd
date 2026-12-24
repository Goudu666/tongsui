extends RefCounted
## 这一刻是喜是忧：剧情卡旁边那个人该演哪一出（world3d/drama3d.gd）。
## 事情刚来的时候，看这件事写了什么、几条路走下来心情是涨是落；选完以后，看身上真变了多少。都从内容里现成的东西算，不用一件一件标。
const HARD := ["病", "没了", "哭", "吵", "摔", "疼", "坏了", "丢", "欠", "裁员", "下岗", "停产", "黄了", "拆", "医院", "发烧", "骂", "罚", "塌", "淹", "住院", "手术", "花圈", "分手", "离婚", "落榜", "倒闭", "催", "债", "迷路", "伤", "咳", "挨", "赔", "走了，", "走了。"]
const GLADS := ["笑", "喜", "红包", "过年", "录取", "礼物", "生日", "中奖", "新房", "结婚", "烟花", "奖状", "满月", "团圆", "冰棍", "春游", "回来了"]


static func _count(text: String, words: Array) -> int:
	var n := 0
	for w: String in words:
		n += text.count(w)
	return n


## 事情来了：worry 揪着心 / glad 眼睛一亮 / hear 凑过去看
static func arrive(ev: Dictionary) -> String:
	if bool(ev.get("treat", false)):
		return "glad"   # 头等人家安排的：接过来就是高兴的
	var opts: Array = ev.get("options", []) if ev.get("options") is Array else []
	var sum := 0.0
	for o: Variant in opts:
		if o is Dictionary and o.get("effects") is Dictionary and o.effects.get("self") is Dictionary:
			sum += float(o.effects.self.get("mood", 0.0))
	var text := str(ev.get("title", "")) + str(ev.get("text", ""))
	var s := sum / maxf(1.0, opts.size()) * 0.35 - _count(text, HARD) + _count(text, GLADS) * 0.7
	return "worry" if s <= -0.9 else ("glad" if s >= 1.75 else "hear")


## 自己那件事选完了。got 是身上变了什么（日志条目的 got）
static func after(got: Variant, text := "") -> String:
	var mood := 0.0
	if got is Dictionary:
		mood = float(got.get("mood", 0.0)) + float(got.get("close", 0.0)) * 0.6
	mood += 0.8 * (_count(text, GLADS) - _count(text, HARD))
	if mood <= -8.0:
		return "fail"
	if mood <= -1.5:
		return "bad"
	if mood >= 7.0:
		return "yes"
	return "good" if mood >= 1.5 else "so"


## 关口上分数数完了。gap 是过线多少分（负的是差多少）；压着线过的先松一口气
static func gate(ok: bool, gap: int) -> String:
	if not ok:
		return "fail"
	return "relief" if gap <= 3 else "win"


## 两个人的事：对上了 / 搭上一半 / 错过了 / 选得一样可是吵翻了
static func pair(outcome: Variant) -> String:
	return str({"res": "warm", "miss": "miss", "broke": "bad"}.get(outcome, "good"))
