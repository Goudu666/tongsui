extends RefCounted
## 手机烫不烫、省电开没开：安卓系统自己的说法（PowerManager），不用插件。别的平台一律说不烫。
## 余量是系统按机身温度往后推十秒估的：1.0 是「严重」那条线。问得比十秒勤，系统回 NaN。

const EVERY := 11.0  ## 隔多久问一回（秒）
const WARM := 0.85
const HOT := 0.95
const SEVERE := 1.0

static var _pm: Object = null
static var _sdk := -1


static func _manager() -> Object:
	if _sdk < 0:
		_sdk = 0
		if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
			var ctx: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext()
			_pm = ctx.getSystemService("power") if ctx != null else null
			var v: Object = JavaClassWrapper.wrap("android.os.Build$VERSION")
			_sdk = int(v.get("SDK_INT")) if v != null and v.get("SDK_INT") != null else 0
	return _pm


## {"level": 0 凉 1 温 2 烫 3 很烫, "saver": 省电, "room": 系统给的余量，没有就是 -1}
static func read() -> Dictionary:
	var out := {"level": 0, "saver": false, "room": -1.0}
	var pm := _manager()
	if pm == null:
		return out
	out.saver = bool(pm.isPowerSaveMode())
	var status := int(pm.getCurrentThermalStatus()) if _sdk >= 29 else 0
	var room := float(pm.getThermalHeadroom(10)) if _sdk >= 30 else NAN
	out.room = -1.0 if is_nan(room) else room
	out.level = level(out.room, status)
	return out


## status：0 没事 1 轻 2 中 3 严重往上
static func level(room: float, status: int) -> int:
	if status >= 3 or room >= SEVERE:
		return 3
	if status == 2 or room >= HOT:
		return 2
	return 1 if status == 1 or room >= WARM else 0
