extends RefCounted
## 表情册：四十二种脸，和它们一张接一张的走向。只写「想要什么表情」，一块块肌肉怎么使劲在 muscles3d.gd。
##   一张脸上可以有两股劲：想笑又抿着（press）、想哭又撑着（ache 加 smile）、撑不住了嘴角直抖（shake）。单一一股劲的脸只会「笑」和「哭」，不会「忍」
##   五个岁数各有各的规矩（AGE）：小孩藏不住，少年最怕被看出来，青年会演，中年先压住再说，老人慢、眼睛先湿
##   两个人也不一样（OWN）：小满往里收，嘴角只挑一边；阿蘅往外放，眼睛先笑
## 怎么来的、看过哪些资料：docs/MOTION.md「表情册」

## face 里用得到的数，和 acting3d.gd 的姿势通用
const KEYS := ["smile", "open", "happy", "brow_up", "brow_knit", "wide", "squint", "round", "blink", "flush", "smirk", "puff", "ache", "press", "shake", "wink", "tear", "pale"]

## name 中文名；kind 哪一类；face 表情；look 眼睛看哪（x 正往对方那边，y 往上）；head 头怎么摆（低头、转、歪，x 正低头，y 正往对方那边转）；
## 岁数名 → 这个岁数另有样子，写了哪个数就换哪个
const BOOK := {
	# —— 平常 ——
	"calm": {"name": "平静", "kind": "平", "face": {"smile": 0.10}},
	"think": {"name": "琢磨", "kind": "平", "face": {"brow_knit": 0.40, "squint": 0.30, "round": 0.55, "smile": -0.05}, "look": Vector2(-0.45, 0.45), "head": Vector3(-0.03, -0.08, -0.08)},
	"doubt": {"name": "不信", "kind": "平", "face": {"smirk": -0.75, "squint": 0.45, "press": 0.35, "brow_knit": 0.15}, "look": Vector2(0.55, 0.0), "head": Vector3(0.03, -0.10, 0.08)},
	"bored": {"name": "没话说", "kind": "平", "face": {"blink": 0.42, "press": 0.55, "smile": -0.12}, "look": Vector2(0.30, 0.02), "head": Vector3(0.0, 0.0, 0.05)},
	"sleepy": {"name": "犯困", "kind": "平", "face": {"blink": 0.66, "brow_up": 0.55, "open": 0.12, "smile": 0.0}, "look": Vector2(0.0, -0.25), "head": Vector3(0.10, 0.0, 0.10)},
	"tired": {"name": "累了", "kind": "平", "face": {"blink": 0.38, "smile": -0.18, "ache": 0.35}, "look": Vector2(-0.10, -0.45), "head": Vector3(0.10, -0.03, 0.05)},
	"firm": {"name": "下了决心", "kind": "平", "face": {"brow_knit": 0.62, "press": 0.55, "smile": 0.12, "wide": 0.12}, "look": Vector2(0.10, 0.06), "head": Vector3(0.05, 0.0, 0.0)},
	"wonder": {"name": "好奇", "kind": "平", "face": {"brow_up": 0.80, "wide": 0.40, "round": 0.40, "open": 0.10, "smile": 0.15}, "look": Vector2(0.45, 0.05), "head": Vector3(0.0, 0.07, -0.15)},
	# —— 喜 ——
	"soft": {"name": "浅笑", "kind": "喜", "face": {"smile": 0.45, "brow_up": 0.18, "squint": 0.15, "flush": 0.08}},
	"smile": {"name": "真笑", "kind": "喜", "face": {"smile": 0.85, "brow_up": 0.35, "happy": 0.32, "flush": 0.18}, "head": Vector3(-0.02, 0.0, -0.05)},
	"beam": {"name": "笑弯了眼", "kind": "喜", "face": {"smile": 0.95, "happy": 1.0, "press": 0.4, "brow_up": 0.5, "flush": 0.30}, "head": Vector3(-0.03, 0.0, -0.10)},
	"laugh": {"name": "大笑", "kind": "喜", "face": {"smile": 1.0, "open": 0.85, "happy": 0.95, "brow_up": 0.65, "flush": 0.30}, "head": Vector3(-0.09, 0.0, -0.06)},
	"bright": {"name": "眼睛亮了", "kind": "喜", "face": {"smile": 0.80, "wide": 0.62, "brow_up": 0.80, "open": 0.42, "flush": 0.25}, "head": Vector3(-0.04, 0.04, 0.0)},
	"smug": {"name": "得意", "kind": "喜", "face": {"smile": 0.60, "smirk": 0.45, "blink": 0.48, "brow_up": 0.55}, "look": Vector2(0.20, -0.05), "head": Vector3(-0.09, 0.0, -0.06)},
	"smirk": {"name": "坏笑", "kind": "喜", "face": {"smirk": 0.95, "smile": 0.35, "squint": 0.50, "brow_knit": 0.18}, "look": Vector2(0.50, 0.05), "head": Vector3(0.06, -0.06, -0.06)},
	"wink": {"name": "挤眼", "kind": "喜", "face": {"wink": 1.0, "smile": 0.75, "smirk": 0.30, "brow_up": 0.35}, "head": Vector3(0.0, 0.0, -0.14)},
	"giggle": {"name": "偷着乐", "kind": "喜", "face": {"smile": 0.75, "press": 0.55, "happy": 0.62, "flush": 0.35, "brow_up": 0.3}, "look": Vector2(-0.30, -0.20), "head": Vector3(0.09, -0.05, -0.08)},
	"hold_laugh": {"name": "憋笑", "kind": "喜", "face": {"smile": 1.0, "press": 0.85, "shake": 1.0, "happy": 0.52, "brow_up": 0.95, "squint": 0.60, "flush": 0.85}, "look": Vector2(-0.45, 0.28), "head": Vector3(0.05, -0.08, 0.05)},
	"yum": {"name": "好吃", "kind": "喜", "face": {"happy": 0.95, "smile": 0.62, "smirk": 0.70, "open": 0.10, "brow_up": 0.60, "flush": 0.25}, "head": Vector3(-0.02, 0.0, 0.09)},
	"relief": {"name": "松了口气", "kind": "喜", "face": {"blink": 0.85, "smile": 0.35, "round": 0.60, "open": 0.20, "ache": 0.45, "brow_up": 0.4}, "head": Vector3(-0.05, 0.0, 0.05)},
	# —— 情 ——
	"fond": {"name": "看着你", "kind": "情", "face": {"smile": 0.72, "happy": 0.40, "blink": 0.18, "ache": 0.10, "flush": 0.60, "brow_up": 0.30}, "look": Vector2(0.58, 0.04), "head": Vector3(0.0, 0.09, -0.12)},
	"shy": {"name": "害羞", "kind": "情", "face": {"smile": 0.42, "press": 0.62, "ache": 0.42, "blink": 0.30, "flush": 1.0}, "look": Vector2(-0.40, -0.55), "head": Vector3(0.11, -0.14, 0.09)},
	"fluster": {"name": "慌了", "kind": "情", "face": {"wide": 0.60, "flush": 1.0, "shake": 0.65, "open": 0.24, "ache": 0.55, "smile": -0.12}, "look": Vector2(-0.65, 0.20), "head": Vector3(-0.04, -0.12, 0.0)},
	"peek": {"name": "偷看", "kind": "情", "face": {"brow_up": 0.45, "press": 0.30, "smile": 0.28, "flush": 0.45, "blink": 0.12}, "look": Vector2(0.92, 0.10), "head": Vector3(0.06, -0.14, 0.06)},
	"pout": {"name": "撒娇", "kind": "情", "face": {"puff": 1.0, "press": 1.0, "ache": 0.55, "smile": -0.75, "flush": 0.75, "wide": 0.55}, "look": Vector2(0.50, 0.24), "head": Vector3(0.09, 0.06, -0.16)},
	"miss_you": {"name": "想起从前", "kind": "情", "face": {"smile": 0.34, "ache": 0.55, "blink": 0.26, "tear": 0.30}, "look": Vector2(-0.45, 0.38), "head": Vector3(-0.04, -0.07, 0.07)},
	# —— 惊、怕、窘 ——
	"surprise": {"name": "惊讶", "kind": "惊", "face": {"wide": 0.90, "brow_up": 1.0, "open": 0.48, "round": 0.80}, "look": Vector2(0.20, 0.05), "head": Vector3(-0.07, 0.0, 0.0)},
	"stun": {"name": "愣住", "kind": "惊", "face": {"wide": 1.0, "brow_up": 0.60, "open": 0.13, "smile": 0.0, "pale": 0.35}, "look": Vector2(0.10, 0.02)},
	"afraid": {"name": "害怕", "kind": "惊", "face": {"wide": 0.80, "ache": 0.95, "shake": 0.55, "smile": -0.35, "open": 0.22, "pale": 0.9}, "look": Vector2(0.30, 0.10), "head": Vector3(0.05, -0.10, 0.03)},
	"awkward": {"name": "尴尬", "kind": "惊", "face": {"smile": 0.55, "ache": 0.70, "shake": 0.30, "smirk": 0.45, "squint": 0.30, "flush": 0.35, "pale": 0.55}, "look": Vector2(-0.55, 0.10), "head": Vector3(0.0, -0.09, 0.08)},
	# —— 哀 ——
	"worry": {"name": "担心", "kind": "哀", "face": {"ache": 0.75, "smile": -0.25, "press": 0.35, "wide": 0.12, "pale": 0.2}, "look": Vector2(0.52, 0.0), "head": Vector3(0.04, 0.09, -0.09)},
	"sad": {"name": "难过", "kind": "哀", "face": {"smile": -0.75, "ache": 0.90, "blink": 0.32}, "look": Vector2(-0.12, -0.60), "head": Vector3(0.14, -0.05, 0.06)},
	"hurt": {"name": "委屈", "kind": "哀", "face": {"smile": -0.45, "ache": 1.0, "press": 0.50, "puff": 0.30, "shake": 0.25, "tear": 0.45, "flush": 0.35}, "look": Vector2(0.35, 0.18), "head": Vector3(0.10, -0.06, -0.06)},
	"hold_tears": {"name": "忍着不哭", "kind": "哀", "face": {"ache": 0.85, "press": 0.90, "shake": 0.90, "smile": -0.22, "wide": 0.22, "tear": 0.58, "flush": 0.40}, "look": Vector2(-0.18, 0.52), "head": Vector3(-0.07, -0.07, 0.04)},
	"cry": {"name": "哭了", "kind": "哀", "face": {"ache": 1.0, "smile": -0.85, "blink": 0.72, "open": 0.18, "shake": 0.60, "tear": 1.0, "flush": 0.55}, "look": Vector2(0.0, -0.4), "head": Vector3(0.13, 0.0, 0.05)},
	"bawl": {"name": "放声哭", "kind": "哀", "face": {"ache": 1.0, "blink": 1.0, "open": 0.95, "shake": 0.45, "tear": 1.0, "flush": 0.75}, "head": Vector3(-0.10, 0.0, 0.0)},
	"smile_tears": {"name": "含着泪笑", "kind": "哀", "face": {"smile": 0.72, "ache": 0.95, "press": 0.15, "shake": 0.30, "tear": 0.85, "flush": 0.45, "blink": 0.15}, "look": Vector2(0.35, 0.05), "head": Vector3(0.0, 0.04, -0.08)},
	# —— 怒、嫌 ——
	"mad": {"name": "生气", "kind": "怒", "face": {"brow_knit": 1.0, "wide": 0.25, "press": 0.55, "smile": -0.35, "flush": 0.25}, "look": Vector2(0.45, 0.05), "head": Vector3(0.09, 0.04, 0.0)},
	"shout": {"name": "急了", "kind": "怒", "face": {"brow_knit": 1.0, "wide": 0.45, "open": 0.80, "smile": -0.20, "flush": 0.45}, "look": Vector2(0.45, 0.05), "head": Vector3(0.05, 0.06, 0.0)},
	"sulk": {"name": "赌气", "kind": "怒", "face": {"brow_knit": 0.75, "puff": 0.85, "press": 0.60, "smile": -0.40, "flush": 0.30}, "look": Vector2(-0.65, 0.10), "head": Vector3(-0.02, -0.20, 0.04)},
	"cold": {"name": "冷着脸", "kind": "怒", "face": {"blink": 0.36, "brow_knit": 0.38, "press": 0.45, "smile": -0.10}, "look": Vector2(-0.70, -0.08), "head": Vector3(-0.04, -0.24, 0.0)},
	"ugh": {"name": "嫌弃", "kind": "怒", "face": {"squint": 0.80, "brow_knit": 0.55, "smirk": -0.55, "smile": -0.40, "open": 0.12, "pale": 0.45}, "look": Vector2(0.50, -0.10), "head": Vector3(-0.06, -0.12, 0.09)},
}

## 岁数的规矩。x 是倍数（没写就是 1），add 是平白多出来的，slow 是换一张脸要多久（倍数），leak 是忍的时候漏出来几分
const AGE := {
	# 小孩：眉头皱不起来，嘴角两边一样高，想哭就哭；脸上肉多，抿嘴带着鼓腮
	"childhood": {"x": {"brow_knit": 0.55, "smirk": 0.45, "press": 0.70, "open": 1.20, "wide": 1.15, "tear": 1.30, "squint": 0.6}, "slow": 0.75, "leak": 0.75},
	# 少年：最怕被看出来，脸却最藏不住红；眉毛动静大
	"teen": {"x": {"flush": 1.35, "press": 1.15, "brow_up": 1.10, "happy": 0.90}, "slow": 0.90, "leak": 0.55},
	"young": {"x": {}, "slow": 1.0, "leak": 0.40},
	# 中年：幅度小，嘴多半闭着，先压住再说；眼角比嘴先笑
	"middle": {"x": {"open": 0.70, "wide": 0.70, "puff": 0.40, "flush": 0.55, "smirk": 0.75, "press": 1.15, "brow_up": 0.75, "tear": 0.85, "pale": 0.7}, "add": {"squint": 0.08}, "slow": 1.20, "leak": 0.20},
	# 老年：眼皮沉，一笑眼睛就没了；动了情眼眶先湿；眉头不再使劲
	"old": {"x": {"open": 0.75, "wide": 0.60, "puff": 0.30, "flush": 0.45, "smirk": 0.50, "brow_knit": 0.60, "shake": 0.80, "brow_up": 0.80, "tear": 1.15, "pale": 0.6}, "add": {"blink": 0.08}, "slow": 1.60, "leak": 0.30},
}
## 每个岁数单独换过的脸：同一种心情，做出来不是同一张脸
const BY_AGE := {
	"childhood": {
		"sad": {"smile": -0.90, "press": 0.55, "puff": 0.35, "blink": 0.10, "ache": 1.0},
		"hold_tears": {"puff": 0.55, "wide": 0.55, "tear": 0.46, "shake": 1.0},
		"cry": {"open": 0.10, "blink": 0.45, "smile": -0.90, "press": 0.6},
		"shy": {"smile": 0.70, "press": 0.25, "happy": 0.55},
		"mad": {"puff": 0.95, "press": 0.30},
		"soft": {"smile": 0.62, "wide": 0.15},
		"smile": {"smile": 0.90, "open": 0.55, "happy": 0.15, "wide": 0.15},
		"cold": {"puff": 0.70, "blink": 0.10},
		"tired": {"blink": 0.58, "ache": 0.15},
	},
	"teen": {
		"soft": {"smile": 0.40, "press": 0.35, "blink": 0.08},
		"shy": {"smirk": 0.25, "press": 0.85, "smile": 0.25, "brow_knit": 0.0},
		"fond": {"blink": 0.10, "flush": 0.80, "press": 0.40, "smile": 0.35},
		"bored": {"blink": 0.52, "smirk": -0.25},
		"sad": {"press": 0.45, "smile": -0.50, "brow_knit": 0.10},
		"cold": {"smirk": -0.30, "blink": 0.46},
	},
	"middle": {
		"smile": {"smile": 0.75, "happy": 0.55, "brow_up": 0.20},
		"soft": {"smile": 0.40, "squint": 0.42},
		"laugh": {"open": 0.90, "happy": 1.0},
		"sad": {"smile": -0.35, "press": 0.75, "blink": 0.36, "ache": 0.65},
		"cry": {"press": 0.80, "open": 0.0, "blink": 0.90, "smile": -0.45},
		"mad": {"press": 0.95, "brow_knit": 0.80, "wide": 0.0, "squint": 0.35},
		"shy": {"press": 0.35, "smile": 0.55, "ache": 0.20, "blink": 0.20},
		"fluster": {"wide": 0.35, "open": 0.05, "press": 0.50, "smile": 0.20},
	},
	"old": {
		"hold_tears": {"tear": 0.52, "puff": 0.0},
		"soft": {"smile": 0.50, "happy": 0.40, "brow_up": 0.35},
		"smile": {"smile": 0.85, "happy": 0.50, "brow_up": 0.45},
		"beam": {"happy": 1.0, "smile": 1.0, "press": 0.45, "tear": 0.25, "flush": 0.6},
		"fond": {"happy": 0.52, "smile": 0.62, "tear": 0.30, "ache": 0.10},
		"sad": {"smile": -0.45, "blink": 0.50, "tear": 0.35, "ache": 0.75},
		"cry": {"open": 0.0, "press": 0.55, "blink": 0.85, "smile": -0.35, "shake": 0.80},
		"mad": {"brow_knit": 1.0, "puff": 0.60, "smile": -0.55, "wide": 0.0},
		"surprise": {"round": 0.55, "open": 0.55, "brow_up": 1.0},
		"shy": {"smile": 0.75, "happy": 0.80, "press": 0.10, "ache": 0.10, "blink": 0.0},
		"miss_you": {"tear": 0.48, "smile": 0.45},
		"smile_tears": {"happy": 0.60, "smile": 0.80},
	},
}
## 两个人的习惯：加在同类的脸上
const OWN := {
	"qing": {"喜": {"smirk": 0.16, "happy": -0.06}, "情": {"press": 0.10, "smirk": 0.08}, "哀": {"press": 0.12, "ache": -0.06}, "怒": {"squint": 0.10}},
	"mei": {"喜": {"happy": 0.05, "flush": 0.05}, "情": {"smile": 0.06}, "哀": {"ache": 0.05}, "怒": {"puff": 0.12}},
}

## 走向：[第几秒, 多久换过去, 哪张脸, 几分]。心里的事不是一下摆到底的，先漏、再压、再漏
const ARCS := {
	# 憋笑：先绷着，漏一下，赶紧收回去，最后还是破功
	"hold_laugh": [[0.0, 0.20, "calm", 1.0], [0.35, 0.18, "giggle", 0.6], [0.70, 0.20, "hold_laugh", 0.8], [1.70, 0.12, "giggle", 1.0], [1.95, 0.14, "hold_laugh", 1.0], [3.10, 0.14, "laugh", 1.0], [5.00, 0.50, "smile", 1.0], [6.4, 0.60, "soft", 1.0]],
	# 忍泪：眼睛往上看，抿着，咽一下；掉了一颗，拿笑盖过去
	"hold_tears": [[0.0, 0.30, "sad", 0.7], [0.90, 0.35, "hold_tears", 0.8], [3.00, 0.20, "hold_tears", 1.0], [3.60, 0.30, "cry", 0.75], [4.60, 0.45, "smile_tears", 1.0], [7.40, 0.80, "soft", 0.8]],
	# 害羞（Keltner 的次序）：先低眼，再抿住笑，再把头别开，偷偷看回来一眼
	"shy": [[0.0, 0.10, "stun", 0.35], [0.30, 0.16, "shy", 0.55], [1.10, 0.25, "shy", 1.0], [2.40, 0.14, "peek", 1.0], [3.10, 0.12, "shy", 1.0], [4.20, 0.45, "soft", 1.0]],
	# 偷看叫人逮着
	"caught": [[0.0, 0.20, "calm", 1.0], [0.40, 0.14, "peek", 1.0], [1.90, 0.08, "stun", 0.8], [2.15, 0.12, "fluster", 1.0], [3.10, 0.30, "shy", 1.0], [4.60, 0.50, "soft", 1.0]],
	# 吵完：急了，冷下来别过脸，忍不住溜回去瞟一眼，又别开；再瞟，嘴撅着，松了
	"quarrel": [[0.0, 0.12, "shout", 1.0], [0.95, 0.20, "mad", 1.0], [1.90, 0.35, "cold", 1.0], [4.00, 0.12, "peek", 0.75], [4.70, 0.14, "sulk", 1.0], [6.60, 0.14, "peek", 0.8], [7.30, 0.35, "hurt", 0.6], [8.60, 0.60, "soft", 0.9]],
	# 装没事：真心漏出来不到半秒，赶紧换上笑
	"mask": [[0.0, 0.10, "calm", 1.0], [0.30, 0.10, "hurt", 0.9], [0.55, 0.16, "soft", 1.0], [2.40, 0.60, "miss_you", 0.8]],
	# 不敢信，再高兴
	"joy": [[0.0, 0.08, "stun", 1.0], [0.60, 0.16, "bright", 1.0], [1.20, 0.16, "laugh", 1.0], [2.80, 0.40, "beam", 1.0], [4.40, 0.60, "smile", 1.0]],
	# 逮着人偷看的那一个：觉出来了，扭头，挑一下眉，乐了
	"notice": [[0.0, 0.20, "calm", 1.0], [1.80, 0.12, "wonder", 1.0], [2.35, 0.20, "smirk", 0.9], [3.40, 0.35, "fond", 1.0], [5.20, 0.50, "soft", 1.0]],
	# 叫人传染：看他憋得辛苦，自己也绷不住了
	"catch": [[0.0, 0.20, "calm", 1.0], [1.55, 0.14, "wonder", 1.0], [2.05, 0.16, "hold_laugh", 1.0], [3.45, 0.14, "laugh", 1.0], [5.20, 0.40, "beam", 1.0], [6.40, 0.60, "soft", 1.0]],
	# 吵完各站各的。两个人瞟过来的时候总差着一拍，直到第三回撞上了
	"cold": [[0.0, 0.30, "cold", 1.0], [2.60, 0.10, "peek", 0.7], [3.25, 0.14, "cold", 1.0], [6.00, 0.10, "peek", 0.8], [6.60, 0.14, "sulk", 1.0], [9.00, 0.30, "cold", 1.0]],
	"cold_too": [[0.0, 0.30, "sulk", 1.0], [2.00, 0.30, "cold", 1.0], [4.30, 0.10, "peek", 0.7], [5.00, 0.14, "sulk", 1.0], [6.05, 0.10, "peek", 0.8], [6.70, 0.16, "hurt", 0.8], [9.00, 0.30, "cold", 1.0]],
	# 给台阶下了：还想绷着，绷不住
	"thaw": [[0.0, 0.10, "cold", 1.0], [0.45, 0.12, "peek", 1.0], [1.20, 0.16, "sulk", 0.8], [1.90, 0.16, "hold_laugh", 0.9], [3.00, 0.30, "smile", 1.0], [4.60, 0.50, "fond", 1.0]],
	# 他难受，我看着他；他觉出来了，硬撑着笑一下
	"comfort": [[0.0, 0.30, "worry", 1.0], [2.60, 0.45, "fond", 0.7], [4.20, 0.45, "worry", 0.8], [6.20, 0.60, "soft", 1.0]],
	"comforted": [[0.0, 0.30, "sad", 1.0], [1.40, 0.16, "peek", 0.5], [1.90, 0.35, "hold_tears", 1.0], [3.70, 0.45, "smile_tears", 0.9], [6.20, 0.70, "sad", 0.5]],
	# 看见他乐了、招手了、得意了、害羞了、发火了
	"greet": [[0.0, 0.10, "wonder", 1.0], [0.30, 0.16, "bright", 1.0], [1.20, 0.35, "smile", 1.0], [2.60, 0.50, "soft", 1.0]],
	"share": [[0.0, 0.10, "wonder", 1.0], [0.35, 0.16, "bright", 1.0], [0.80, 0.18, "laugh", 1.0], [2.40, 0.40, "beam", 1.0], [3.60, 0.50, "smile", 1.0]],
	"tease": [[0.0, 0.12, "wonder", 1.0], [0.50, 0.20, "smirk", 1.0], [1.70, 0.35, "fond", 1.0], [3.40, 0.50, "soft", 1.0]],
	"scolded": [[0.0, 0.08, "stun", 1.0], [0.70, 0.16, "awkward", 1.0], [1.90, 0.25, "hurt", 0.8], [3.60, 0.40, "worry", 0.9]],
	# 对视：看着，笑漫上来，谁先撑不住谁低头
	"gaze": [[0.0, 0.25, "wonder", 0.4], [0.60, 0.70, "fond", 1.0], [2.60, 0.20, "shy", 0.8], [3.60, 0.30, "fond", 1.0], [5.2, 0.6, "soft", 1.0]],
}
## 别处的姿势（acting3d、drama3d、duo3d 里按名字存的）脸上用册子里的哪一张：身子怎么摆归那边，脸归这里，五个岁数才各有各的样
const POSE := {
	"ha": "laugh", "sad": "sad", "shy": "shy", "mad": "mad",
	"%lean_glad": "smile", "%bright": "bright", "%guard": "worry", "%guard_off": "tired", "%firm": "firm",
	"%win": "laugh", "%wipe": "smile_tears", "%beam": "beam", "%exhale": "relief", "%soft": "smile", "%soft_small": "soft",
	"%aside": "sad", "%cover": "cry", "%brave": "smile_tears", "%warm": "fond", "%apart": "sad", "%apart_peek": "worry",
	"@tiptoe": "wonder", "@circle": "shy", "@pant_up": "relief",
	"%grief": "cry", "%grief_up": "hold_tears", "%stun": "stun", "%tense": "afraid", "%thanks": "smile_tears",
}
## 同一个姿势，两个人的脸不一样：小满乐起来先把眼睛笑弯了，睁大眼乐在他脸上像着急
const POSE_OWN := {"qing": {"%bright": "laugh"}}
## 演到最后停多久再从头来（出片、试看用）
const REST := 1.2


## 这个人摆这个姿势配哪张脸，没说过就是空的（脸照姿势自己写的来）
static func pose(name: String, role: String) -> String:
	return POSE_OWN.get(role, {}).get(name, POSE.get(name, ""))


static func has(id: String) -> bool:
	return BOOK.has(id)


## 这个人这个岁数做这张脸，各个数是多少
static func of(id: String, stage: String, role := "") -> Dictionary:
	var e: Dictionary = BOOK[id]
	var face: Dictionary = (e.face as Dictionary).duplicate()
	var own: Dictionary = OWN.get(role, {}).get(e.kind, {})
	for k: String in own:
		if k != "smirk" or not (face.has("wink") or face.has("smirk")):
			face[k] = float(face.get(k, 0.0)) + float(own[k])
	face.merge(BY_AGE.get(stage, {}).get(id, {}), true)
	var rule: Dictionary = AGE.get(stage, AGE.young)
	for k: String in rule.get("add", {}):
		face[k] = float(face.get(k, 0.0)) + float(rule.add[k])
	for k: String in face:
		face[k] = clampf(float(face[k]) * float(rule.x.get(k, 1.0)), -1.0 if k in ["smile", "smirk", "wink"] else 0.0, 1.0)
	return face


static var _kept := {}      ## 算过的脸：每帧都要，别每帧重算


## 把几张脸按分量掺在一起：[[脸, 几分], …]，返回 {face, look, head, k}
static func blend(parts: Array, stage: String, role := "") -> Dictionary:
	var out := {"face": {}, "look": Vector2.ZERO, "head": Vector3.ZERO}
	for k: String in KEYS:
		out.face[k] = 0.0
	for q: Array in parts:
		var w := float(q[1])
		if w <= 0.0:
			continue
		var key := "%s|%s|%s" % [q[0], stage, role]
		if not _kept.has(key):
			_kept[key] = of(q[0], stage, role)
		var one: Dictionary = _kept[key]
		for k: String in one:
			out.face[k] = float(out.face.get(k, 0.0)) + float(one[k]) * w
		out.look += (BOOK[q[0]].get("look", Vector2.ZERO) as Vector2) * w
		out.head += (BOOK[q[0]].get("head", Vector3.ZERO) as Vector3) * w
	return out


## 一段走向演到第 t 秒，脸上是哪几张、各几分。岁数大了走得慢
static func at(arc: String, t: float, stage: String, role := "") -> Dictionary:
	var rows: Array = ARCS[arc]
	t /= float(AGE.get(stage, AGE.young).slow)
	var mix := {"calm": 1.0}
	for r: Array in rows:
		if t < float(r[0]):
			break
		var u := smoothstep(0.0, 1.0, (t - float(r[0])) / maxf(float(r[1]), 0.01))
		for id: String in mix:
			mix[id] = float(mix[id]) * (1.0 - u)
		mix[r[2]] = float(mix.get(r[2], 0.0)) + u * float(r[3])
		mix["calm"] = float(mix.get("calm", 0.0)) + u * (1.0 - float(r[3]))
	var parts: Array = []
	for id: String in mix:
		parts.append([id, mix[id]])
	return blend(parts, stage, role)


static func length(arc: String, stage: String) -> float:
	var last: Array = ARCS[arc][-1]
	return (float(last[0]) + float(last[1])) * float(AGE.get(stage, AGE.young).slow)


## 写进姿势 p。mask 几分盖过原来的脸；dir 对方在哪边（1 镜头里的右边）；body 头跟着动几分
## eyes 眼睛跟几分（手上有活的时候眼睛归活）
static func put(p: Dictionary, mix: Dictionary, mask: float, dir: int, body := 1.0, eyes := 1.0) -> void:
	if mask <= 0.001:
		return
	for k: String in KEYS:
		var v := float(mix.face.get(k, 0.0))
		if k in ["smirk", "wink"]:
			v *= dir
		if k == "tear" and v < 0.001 and not p.has("tear"):
			continue
		p[k] = lerpf(float(p.get(k, 0.0)), v, mask)
	var l: Vector2 = mix.look
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(l.x * dir, l.y), mask * eyes)
	var h: Vector3 = mix.head * mask * body
	p.neck = (p.get("neck", Vector3.ZERO) as Vector3) + Vector3(h.x, h.y * dir, h.z * dir) * 0.45
	p.head = (p.get("head", Vector3.ZERO) as Vector3) + Vector3(h.x, h.y * dir, h.z * dir) * 0.55
