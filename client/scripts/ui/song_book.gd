extends RefCounted
## 歌单：新写的歌（res://audio/songs/）有哪几首、怎么分段。清单 songs.json 由 tools/audio/pack_songs.py 生成。
##
## 游戏里有两套配乐：新歌，和早先那套（res://audio/music/）。菜单里能换，记在 user://audio.cfg 的 audio/songs。
## 按首算：新歌里没有的那几个年纪、场合，先放老的；两套都在 D 上，混着放不跑调。
## 新歌 12-24 写齐了，安装包就不带老的那套（export_presets.cfg，省 14 MB）：包里没有老歌，不摆换歌的按钮，以前选了老歌的也放新歌。
## 仓库里两套都在，编辑器里照样能换着听。
## 配乐播放器（music_player.gd）和一生回放的时间表（ui/life_replay_timeline.gd）都从这里问，所以两边认的是同一首。
## 纯数据，不出声。放在 ui/ 下是因为目录之间只许 audio 引用 ui，不许反过来（server/test/boundary.test.mjs）。
##
## 一首歌：{seconds, bpm, beats, bars, stems: [...] 或 [], sections: [{name, bar}], hits: [秒]}
## 五个年纪各有两三首：第二首、第三首（teen2、young3……）多一个 age，写它是哪个年纪的，轮着放（turn）。没有 night 分轨的只在白天放。
## 夜里的歌多一个 night：[哪几个年纪]，入夜以后和那个年纪的头一首轮着放，白天不放。没有 drums、night 分轨，轻的鼓就在 base 里。
## 地方的歌多一个 place：{scenes: [图], zones: [地点], instead_of: [顶掉哪几个现场的音乐，soundscape.json 里的名字]}。
##   人到了那儿放它，不放本年纪的。只有 drums、base 两条分轨。写 blocks 的是四面走的那几块，由 audio/town.json 点名放，这儿不管。
## 短的（揭晓、长大、乐句、抽到好人家的 rich）在 shorts 里：名字和老的那套一样，有新的就放新的。

const DIR := "res://audio/songs/"
const LIST := "res://audio/songs/songs.json"
const SETTINGS := "user://audio.cfg"
const OLD := "res://audio/music/title.ogg"

static var list: Dictionary = {}   ## id → 一首歌
static var shorts: Dictionary = {} ## 短的：名字 → {seconds}
static var on := true              ## 放新歌；false 就全放老的
static var _loaded := false


static func load_list() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST)) if FileAccess.file_exists(LIST) else null
	if parsed is Dictionary and parsed.get("songs") is Dictionary:
		list = parsed.songs
		shorts = parsed.get("shorts", {})
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		on = bool(cfg.get_value("audio", "songs", true)) or not has_old()


## 这个年纪 / 场合现在该放的新歌；没有（或者选了老的）是空的
static func song(id: String) -> Dictionary:
	load_list()
	return list.get(id, {}) if on else {}


## 这个年纪的第 n 段（从 0 数）放哪首、第几回放：[歌的 id, 这一首的第几回]。有几首就轮几首。
## dark：入夜了，没有 night 分轨的不放，换成写给夜里的那几首
static func turn(age: String, n: int, dark := false) -> Array:
	var ids := [age]
	if not song(age).is_empty():
		for id in list:
			if age in list[id].get("night", []) if dark else str(list[id].get("age", "")) == age:
				ids.append(id)
	return [ids[n % ids.size()], n / ids.size()]


## 站在这个地点（zone，它在 scene 这张图上）该放哪首地方的歌；没有是 ""。写明了地点的比写整张图的优先
static func place_song(zone: String, scene: String) -> String:
	load_list()
	var by_scene := ""
	if on:
		for id in list:
			var place: Dictionary = list[id].get("place", {})
			if zone in place.get("zones", []):
				return id
			if scene in place.get("scenes", []):
				by_scene = id
	return by_scene


## 这一段短的该读哪个文件（给 music_player.gd 的 _load）：有新的读新的，没有读老的那套里同名的
static func short_file(name: String) -> String:
	load_list()
	return "songs/" + name if on and shorts.has(name) else name


## 有没有得换：新歌、老歌都在才有（没有的话菜单里不摆那颗按钮）
static func any() -> bool:
	load_list()
	return not list.is_empty() and has_old()


## 老的那套在不在（安装包里不带）
static func has_old() -> bool:
	return ResourceLoader.exists(OLD)


static func choose(new_songs: bool) -> void:
	load_list()
	on = new_songs
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("audio", "songs", on)
	cfg.save(SETTINGS)


## 一小节几秒
static func bar_len(s: Dictionary) -> float:
	return 60.0 / float(s.get("bpm", 100.0)) * float(s.get("beats", 4))


## 放到第 t 秒，副歌涨到几成（0 平时，1 副歌里）：踩着副歌头一拍起，半小节涨满；出了副歌一小节落回去。
## 画面照它亮一点（world3d/stage3d.gd 的 swell）。按写好的段落算，不看音量，不然画面会抖
static func swell(s: Dictionary, t: float) -> float:
	var bar := bar_len(s)
	var out := 0.0
	var parts: Array = s.get("sections", [])
	for i in parts.size():
		var name := str(parts[i].get("name", ""))
		if not (name.begins_with("chorus") or name == "drop"):
			continue
		var from := float(parts[i].get("bar", 0)) * bar
		var to := float(parts[i + 1].get("bar", 0)) * bar if i + 1 < parts.size() else float(s.get("seconds", from + 8.0 * bar))
		out = maxf(out, smoothstep(from, from + bar * 0.5, t) * (1.0 - smoothstep(to, to + bar, t)))
	return out


## 某一段从第几秒起；没有这一段是 -1
static func section_at(s: Dictionary, section: String) -> float:
	for sec in s.get("sections", []):
		if str(sec.get("name", "")) == section:
			return float(sec.get("bar", 0)) * bar_len(s)
	return -1.0
