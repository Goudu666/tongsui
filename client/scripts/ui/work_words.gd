extends RefCounted
## 事情里的 {work}：换成说的那件作品的名字（server/src/pursuit_work.ts，docs/PURSUITS.md 第 4 节）。
## 服务器在 EVENT 的 event.work、长卷那一条的 work[座位] 里带名字；正文和选项在内容里，这儿换。
## 换在 events_by_id 那一份上：卡、长卷、一生小结都从它那儿取字，换一处就都对了。

const HOLE := "{work}"
const FIELDS := ["text", "textTa", "hint"]


## 把 id 那件事换成写着 name 的一份。没有 {work} 的、内容里没有的不动
static func fill(events: Dictionary, id: String, name: Variant) -> void:
	if not name is String or name == "" or not events.has(id):
		return
	var raw: Dictionary = events[id].get("_work_raw", events[id])
	if not HOLE in JSON.stringify([raw.get("text"), raw.get("options")]):
		return
	var ev := raw.duplicate(true)
	for k in FIELDS:
		if ev.get(k) is String:
			ev[k] = (ev[k] as String).replace(HOLE, name)
	for o in ev.get("options", []):
		if o is Dictionary and o.get("text") is String:
			o.text = (o.text as String).replace(HOLE, name)
	ev["_work_raw"] = raw
	events[id] = ev


## 长卷里的几条：TA 的先换、我的后换，两个人都碰上过同一件事的，照我那首说
static func from_log(events: Dictionary, entries: Array, me: String) -> void:
	for mine in [false, true]:
		for e in entries:
			if not e is Dictionary or not e.get("work") is Dictionary or not e.get("events") is Dictionary:
				continue
			for r in e.work:
				if (str(r) == me) == mine and e.events.get(r) != null:
					fill(events, str(e.events[r]), e.work[r])
