extends RefCounted
## 手机烫不烫、省电开没开：安卓系统自己的说法（PowerManager），不用插件。别的平台一律说不烫。
## 余量是系统按机身温度往后推十秒估的：1.0 是「严重」那条线。问得比十秒勤，系统回 NaN。

const EVERY := 11.0  ## 隔多久问一回（秒）
const WARM := 0.75     ## 离「严重」那条线还有七度半：手心已经觉得出热了
const HOT := 0.95
const SEVERE := 1.0

const BODY := [38.0, 41.0, 44.0]   ## 电池到这么多度算温、烫、很烫。有的手机不给余量，只有这个数
const SETTLE := 4        ## 电流头几回忽高忽低，攒够这么多回才报

static var now := {"level": 0, "saver": false, "room": -1.0, "temp": -1.0, "plugged": false}   ## 上一回问到的
static var drain := 0.0   ## 照眼下这么用，一小时掉几成电（抹平过；0 是还不知道）
static var _asked := 0
static var _bm: Object = null
static var _filter: Object = null
static var _pm: Object = null
static var _sdk := -1


static func _manager() -> Object:
	if _sdk < 0:
		_sdk = 0
		if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
			var ctx: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext()
			_pm = ctx.getSystemService("power") if ctx != null else null
			_bm = ctx.getSystemService("batterymanager") if ctx != null else null
			var v: Object = JavaClassWrapper.wrap("android.os.Build$VERSION")
			_sdk = int(v.get("SDK_INT")) if v != null and v.get("SDK_INT") != null else 0
	return _pm


## {"level": 0 凉 1 温 2 烫 3 很烫, "saver": 省电, "room": 系统给的余量, "temp": 电池几度，没有就是 -1, "plugged": 插着电}
static func read() -> Dictionary:
	var out := {"level": 0, "saver": false, "room": -1.0, "temp": -1.0, "plugged": false}
	var pm := _manager()
	if pm == null:
		return out
	out.saver = bool(pm.isPowerSaveMode())
	var status := int(pm.getCurrentThermalStatus()) if _sdk >= 29 else 0
	var room := float(pm.getThermalHeadroom(10)) if _sdk >= 30 else NAN
	out.room = -1.0 if is_nan(room) else room
	_battery(out)
	out.level = level(out.room, status, out.temp)
	now = out
	return out


## 电池几度、插没插电、这会儿掉得多快。温度和插电写在系统一直挂着的那条广播里，不用申请权限
static func _battery(out: Dictionary) -> void:
	if _bm == null:
		return
	if _filter == null:
		var kind: Object = JavaClassWrapper.wrap("android.content.IntentFilter")
		_filter = kind.IntentFilter("android.intent.action.BATTERY_CHANGED") if kind != null else null
	var note: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext().registerReceiver(null, _filter) if _filter != null else null
	if note == null:
		return
	out.temp = float(note.getIntExtra("temperature", -10)) / 10.0
	out.plugged = int(note.getIntExtra("plugged", 0)) != 0
	var rate := rate_of(int(_bm.getIntProperty(2)), int(_bm.getIntProperty(1)), int(_bm.getIntProperty(4)))
	if out.plugged or rate <= 0.0:
		_asked = 0
		drain = 0.0
		return
	_asked += 1
	drain = rate if _asked == 1 else lerpf(drain, rate, maxf(0.05, 1.0 / _asked))


## 一小时掉几成电（0 到 1）。flow 这会儿的电流、left 剩多少电（微安、微安时，正负各家写法不一样），pct 剩百分之几。对不上的一律当不知道
static func rate_of(flow: int, left: int, pct: int) -> float:
	if left <= 0 or pct <= 0 or pct > 100:
		return 0.0
	var full := left * 100.0 / pct
	var amps := absf(float(flow))
	if amps < 20000.0:  # 有的厂给的是毫安
		amps *= 1000.0
	var r := amps / full
	return r if r > 0.01 and r < 1.0 else 0.0


## 给菜单看的一句：电池几度、照这样一小时掉多少。问不到就是空的
static func words() -> String:
	if float(now.temp) <= 0.0:
		return ""
	var out := "电池 %d 度" % roundi(now.temp)
	if now.plugged:
		return out + "，正充着电"
	return out + ("，照这样一小时掉 %d%%" % roundi(drain * 100.0) if _asked >= SETTLE and drain > 0.0 else "")


## status：0 没事 1 轻 2 中 3 严重往上；temp：电池几度，不知道就是 -1
static func level(room: float, status: int, temp := -1.0) -> int:
	if status >= 3 or room >= SEVERE or temp >= BODY[2]:
		return 3
	if status == 2 or room >= HOT or temp >= BODY[1]:
		return 2
	return 1 if status == 1 or room >= WARM or temp >= BODY[0] else 0
