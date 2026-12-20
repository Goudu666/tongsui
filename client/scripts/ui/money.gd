extends RefCounted
## 钱怎么写给人看（docs/MONEY.md）。
##
## 小时候兜里是零花钱，论块。成年以后（18 岁起）一个日子顶一年，给人看的钱一律乘 YEAR，当成这一年的数：
## 一天富余一块，折子上一年多三百；首付 200 就是 6 万，坐办公室一年攒下 7200。
## 规则里的数一个没动，这里只管写法。和服务器 server/src/money.ts 是一对（server/test/money.test.mjs 钉着两个常数和写法）。

const YEAR := 300
const ADULT_AGE := 18

## 现在是不是按年算。main 每回拿到岁数就设（两个人同岁，一局一个答案）
static var grown := false


static func set_age(age: int) -> void:
	grown = age >= ADULT_AGE


## [数, 单位]：["3", "块"]、["9600", "块"]、["6.4", "万"]、["5.97", "万"]。u 是规则里的数，不带正负。
## 上万写「万」，留两位小数、往下截不进位：规则里的整数乘 300 都是整百，两位小数正好写得尽，
## 「5.97 万 / 6 万」不会被四舍五入成「6 万 / 6 万」
static func parts(u: float, by_year := grown) -> Array:
	var y := absf(u * YEAR if by_year else u)
	if y >= 9999.5:
		var t := "%.2f" % (floor(y / 100.0 + 0.000001) / 100.0)
		return [t.trim_suffix("0").trim_suffix("0").trim_suffix("."), "万"]
	return [str(int(round(y))), "块"]


## 「3 块」「6.4 万」
static func text(u: float, by_year := grown) -> String:
	var p := parts(u, by_year)
	return "%s %s" % [p[0], p[1]]


## 手里有多少（HUD 那张小签）：只往下截。小时候截到整块；成年以后规则里的一毛是三十块，截到一毛
static func held(u: float, by_year := grown) -> String:
	return text(floor(u * 10.0 + 0.000001) / 10.0, true) if by_year else text(floor(u + 0.000001), false)


## 带正负号：「+7200 块」「−2.4 万」
static func signed_text(u: float, by_year := grown) -> String:
	return ("+" if u > 0.0 else "−") + text(u, by_year)


## 一条线上的数：单位是「块」的按钱写，别的照旧「12 分」
static func amount(n: float, unit: String, by_year := grown) -> String:
	return text(n, by_year) if unit == "块" else "%d %s" % [int(n), unit]


## 「5.2 万 / 6 万」「12 / 20 块」「58 / 70 分」
static func pair(have: float, need: float, unit: String, by_year := grown) -> String:
	if unit == "块" and by_year:
		return "%s / %s" % [text(have, true), text(need, true)]
	return "%d / %d %s" % [int(have), int(need), unit]


## 行动按钮上的花销：小时候「2 块」，成年以后「一年 600 块」
static func cost(u: float, by_year := grown) -> String:
	return ("一年 " if by_year else "") + text(u, by_year)


## 行动按钮上的进项：小时候「挣 3 块」，成年以后「一年挣 900 块」
static func earn(u: float, by_year := grown) -> String:
	return ("一年挣 " if by_year else "挣 ") + text(u, by_year)
