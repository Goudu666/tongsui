extends SceneTree
## 场景跟着歌走（world3d/mood3d.gd）：画面和配乐认的是同一首歌；五个年纪、每首歌的颜色真的不一样；长大的时候慢慢换。

const Mood := preload("res://scripts/world3d/mood3d.gd")
const Look := preload("res://scripts/world3d/look3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const SongBook := preload("res://scripts/ui/song_book.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func _initialize() -> void:
	# 歌单里写了地方的歌，画面在那儿也用它的颜色
	SongBook.load_list()
	for id: String in SongBook.list:
		for scene: String in SongBook.list[id].get("place", {}).get("scenes", []):
			check(Mood.PLACES.get(scene, "") == id, "%s 放的是《%s》，画面却用「%s」" % [scene, SongBook.list[id].get("name", id), Mood.PLACES.get(scene, "这个年纪的")])
		for zone: String in SongBook.list[id].get("place", {}).get("zones", []):
			check(Mood.ZONES.get(zone, "") == id, "%s 放的是《%s》，画面没跟着换" % [zone, SongBook.list[id].get("name", id)])
	for id: String in Mood.PLACES.values() + Mood.ZONES.values() + Mood.AGES.values():
		check(Mood.TONES.has(id), id + " 没有配颜色")

	# 同一条河、同一个钟点，五个年纪两两看得出差别；亮度还归钟点管
	for at: Array in [[640.0, 0.0], [1090.0, 0.0], [1290.0, 1.0]]:
		var base: Array = Stage3D.palette_at(at[0], at[1], 0.0)
		var seen: Array = []
		for age: String in Mood.AGES:
			var pal: Array = Mood.tint(base, Mood.tone(Mood.pick("river", age)), Look.dusk(at[0]), at[1], 0.0)
			check(pal.size() == 7, "%s 颜色少了" % age)
			check(absf((pal[0] as Color).get_luminance() - (base[0] as Color).get_luminance()) < 0.06, "%s %d 点主光的亮度变了" % [age, int(at[0] / 60.0)])
			for other: Array in seen:
				var far := 0.0
				for k in 7:
					var a: Color = pal[k]
					var b: Color = other[1][k]
					far = maxf(far, absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b))
				check(far > 0.08, "%s 和 %s 在 %d 点看不出差别：%.3f" % [age, other[0], int(at[0] / 60.0), far])
			seen.append([age, pal])

	# 长大：从一头走到另一头，当中是当中
	var kid := Mood.tone("child")
	var teen := Mood.tone("teen")
	check(is_equal_approx(Mood.mix(kid, teen, 0.5).vivid, (kid.vivid + teen.vivid) * 0.5), "换颜色没有当中那一段")
	check(Mood.mix(kid, teen, 1.0) == teen, "换完了还不是新的那套")
	check(Mood.mix({}, kid, 0.0) == kid, "头一回该当场就是")
	for a: String in Mood.TONES:   # 哪两套之间都走得过去（有的没写天、树叶、水）
		for b: String in Mood.TONES:
			Mood.tint(Stage3D.palette_at(600.0, 0.0, 0.0), Mood.mix(Mood.tone(a), Mood.tone(b), 0.4), 0.0, 0.0, 0.0)

	# 收光：白天的屋里收得最多，夜里灯自己有明暗，屋外只收一点
	check(Look.pool_for(600.0, 0.0, true) > Look.pool_for(1100.0, 0.0, true), "白天的屋里该比傍晚收得多")
	check(Look.pool_for(1100.0, 0.0, true) > Look.pool_for(1300.0, 1.0, true), "夜里该收得最少")
	check(Look.pool_for(600.0, 0.0, false) < Look.pool_for(600.0, 0.0, true) * 0.5, "屋外不该收得和屋里一样重")

	# 夜里两边勾边：另一道从对面来、颜色两样；白天的街上没有，游戏厅白天也有
	var first: Array = Look.rim(Vector3(0.6, -0.4, -0.6), Color.WHITE, 1300.0, 1.0, 0.0, 0.0)
	var second: Array = Look.rim_b(first[0], 1.0, 0.0)
	check(signf(second[0].x) == -signf(first[0].x) and second[0].z > 0.0, "第二道光该从身后另一边来")
	check(first[1].b > first[1].r and second[1].r > second[1].b, "夜里两道光该一冷一暖")
	check(Look.rim_b(first[0], 0.0, 0.0)[2] == 0.0 and Look.rim_b(first[0], 0.0, 1.0)[2] > 1.0, "白天的街上不该有第二道光，游戏厅该有")

	# 副歌：踩着头一拍起，段落里是满的，出去一小节落回去；没有副歌的歌不动
	var song := {"bpm": 120.0, "beats": 4, "seconds": 40.0, "sections": [{"name": "verse", "bar": 0}, {"name": "chorus", "bar": 8}, {"name": "outro", "bar": 16}]}
	for at: Array in [[8.0, 0.0], [16.0, 0.0], [17.1, 1.0], [31.0, 1.0], [34.1, 0.0]]:
		check(is_equal_approx(SongBook.swell(song, at[0]), at[1]), "第 %.1f 秒该是 %.0f，算出来 %.2f" % [at[0], at[1], SongBook.swell(song, at[0])])
	check(SongBook.swell({"bpm": 96.0, "sections": [{"name": "loop", "bar": 0}]}, 5.0) == 0.0, "没有副歌的歌，画面不该跟着涨")
	print("ok unit_mood" if fails == 0 else "失败 %d 条" % fails)
	quit(1 if fails > 0 else 0)
