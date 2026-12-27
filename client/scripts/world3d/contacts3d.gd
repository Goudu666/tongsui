extends RefCounted
## 接触点：做事的时候人该在哪儿、坐多高、桌面多高、棋盘在哪。
##
## 手和屁股落不落得到东西上，先要知道东西在哪。这张表记的是每张图里已经摆好的家具（世界坐标，米；地面 y = 0）。
## stage3d._sync_actors 每帧拿「哪张图、站在哪、做什么」来问（at），把人从走路那条线领到座位上，
## 再把高矮远近交给小人（figure3d.place），小人的手自己够过去（motion3d._hand）。
## 表里没有的地方，小人自己带一张马扎、一张小桌（motion3d 的 own_*），总归不坐在空气上。
##
## 家具挪了要跟着改这里；client/tests/unit_contacts.gd 会拿真的场景量一遍，对不上就红。

## 每一处：
##   x      这处东西的中间；人离它 reach 米以内、做的是 loops 里的动作，就算在用它
##   slots  座位 [x, z, 朝向（度，0 朝镜头，90 朝右）]，左边的在前；两个人各坐一个，一个人坐离自己近的
##   seat   坐面高；没有就是站着做；own = 1 坐面底下没有现成的凳子，自己带一张
##   only   只有这几个年纪才摆着（孩子的小书桌，有了孩子才有）
##   rail   身后的栏杆多高；back 离人多远（人背靠着它，手搭在上头）
##   table  桌面高；edge 桌沿离座位多远；board 棋盘、车轴这类手要去够的那一点
const SPOTS := {
	"street": [
		{"x": 20.1, "reach": 1.3, "loops": ["chess"], "slots": [[19.42, -0.65, 82], [20.78, -0.65, -82]], "seat": 0.41, "table": 0.73, "edge": 0.28, "board": [20.1, 0.735, -0.62]},
		{"x": 5.3, "reach": 1.2, "loops": ["cook"], "slots": [[5.72, -1.24, 4], [6.20, -1.24, -10]], "table": 0.93, "edge": 0.27},
		{"x": 5.3, "reach": 1.4, "loops": ["eat"], "slots": [[6.30, -0.75, 74], [7.20, -0.75, -74]], "seat": 0.34, "table": 0.72, "edge": 0.17},
		{"x": 10.8, "reach": 1.2, "loops": ["write"], "slots": [[11.40, -1.22, 6], [11.95, -1.22, -8]], "table": 0.86, "edge": 0.26},
		{"x": 27.1, "reach": 1.0, "loops": ["fix"], "slots": [[26.98, -1.06, 14], [27.62, -1.10, -30]], "board": [27.14, 0.72, -0.62]},
		{"x": 35.8, "reach": 1.2, "loops": ["sit", "read"], "slots": [[35.54, -1.30, 8], [36.06, -1.30, -8]], "seat": 0.47, "table": 0.80, "edge": 0.20},
	],
	"building": [
		{"x": 5.2, "reach": 0.75, "loops": ["write", "read", "type"], "slots": [[4.86, -1.60, 10], [5.38, -1.60, -2]], "seat": 0.47, "own": [1, 1], "table": 0.775, "edge": 0.29},
		{"x": 6.6, "only": ["young", "middle", "old"], "reach": 0.6, "loops": ["write"], "slots": [[6.44, -1.30, 4], [6.80, -1.34, -8]], "seat": 0.40, "own": [1, 1], "table": 0.595, "edge": 0.27},
		{"x": 8.0, "reach": 0.8, "loops": ["eat", "type"], "slots": [[7.70, -1.72, 12], [8.30, -1.72, -12]], "seat": 0.44, "own": [1, 1], "table": 0.735, "edge": 0.24},
		{"x": 8.0, "reach": 0.8, "loops": ["cook"], "slots": [[7.70, -1.72, 12], [8.30, -1.72, -12]], "table": 0.735, "edge": 0.24},
		{"x": 14.8, "reach": 0.8, "loops": ["write", "read"], "slots": [[14.80, -0.61, 14], [15.42, -0.61, -16]], "seat": 0.30, "own": [0, 1]},
		{"x": 24.0, "reach": 0.8, "loops": ["eat", "type"], "slots": [[23.70, -1.72, 12], [24.30, -1.72, -12]], "seat": 0.42, "own": [1, 1], "table": 0.695, "edge": 0.24},
		{"x": 24.0, "reach": 0.8, "loops": ["cook"], "slots": [[23.70, -1.72, 12], [24.30, -1.72, -12]], "table": 0.695, "edge": 0.24},
		{"x": 25.4, "only": ["young", "middle", "old"], "reach": 0.6, "loops": ["write"], "slots": [[25.24, -1.30, 4], [25.60, -1.34, -8]], "seat": 0.38, "own": [1, 1], "table": 0.555, "edge": 0.27},
		{"x": 26.8, "reach": 0.75, "loops": ["write", "read", "type"], "slots": [[26.82, -1.60, -4], [27.44, -1.60, -12]], "seat": 0.43, "own": [1, 1], "table": 0.765, "edge": 0.29},
	],
	"hospital": [
		{"x": 23.3, "reach": 0.9, "loops": ["sit", "eat", "busy"], "slots": [[22.52, -0.74, 46], [23.18, -0.79, 38]], "seat": 0.48, "own": [1, 0]},
	],
	"market": [
		{"x": 3.3, "reach": 1.1, "loops": ["eat"], "slots": [[2.75, -1.00, 72], [3.85, -1.00, -72]], "seat": 0.34, "table": 0.72, "edge": 0.17},
	],
	"park": [
		{"x": 10.8, "reach": 1.0, "loops": ["gaze"], "slots": [[9.10, -1.24, 20], [9.74, -1.24, -20]], "rail": 0.895, "back": 0.26},
		# 湖边两条长椅
		{"x": 7.4, "reach": 0.9, "loops": ["sit", "read", "knit"], "slots": [[7.06, -1.00, 10], [7.74, -1.00, -10]], "seat": 0.46},
		{"x": 14.5, "reach": 0.9, "loops": ["sit", "read", "knit"], "slots": [[14.16, -1.00, 10], [14.84, -1.00, -10]], "seat": 0.46},
	],
	"middle": [
		{"x": 10.9, "reach": 0.9, "loops": ["write", "read"], "slots": [[10.60, -1.52, 4], [11.14, -1.52, -4]], "seat": 0.46, "table": 0.745, "edge": 0.28},
	],
	"primary": [
		{"x": 15.3, "reach": 0.9, "loops": ["write", "read"], "slots": [[15.03, -1.66, 4], [15.57, -1.66, -4]], "seat": 0.58, "table": 0.875, "edge": 0.28},
	],
	"newhome": [
		{"x": 5.1, "reach": 0.9, "loops": ["eat"], "slots": [[4.62, -1.92, 8], [5.58, -1.92, -8]], "seat": 0.47, "table": 0.77, "edge": 0.14},
		{"x": 7.3, "reach": 0.8, "loops": ["read"], "slots": [[6.52, -1.30, 60], [7.28, -1.43, 68]], "seat": 0.50, "own": [1, 0]},
		{"x": 9.0, "reach": 0.7, "loops": ["write"], "slots": [[8.36, -1.40, 56], [8.99, -1.52, 62]], "seat": 0.41, "own": [1, 0]},
	],
	"rental": [
		{"x": 4.8, "reach": 0.9, "loops": ["eat"], "slots": [[4.54, -1.92, 8], [5.06, -1.92, -8]], "seat": 0.44, "table": 0.75, "edge": 0.13},
		{"x": 7.0, "reach": 0.8, "loops": ["read"], "slots": [[6.30, -1.36, 60], [6.99, -1.49, 66]], "seat": 0.47, "own": [1, 0]},
	],
	"river": [
		{"x": 13.1, "reach": 1.0, "loops": ["gaze"], "slots": [[12.72, -0.80, 20], [13.46, -0.80, -20]], "rail": 0.985, "back": 0.25},
		{"x": 5.6, "reach": 1.0, "loops": ["gaze"], "slots": [[5.18, -0.68, 20], [5.94, -0.68, -20]], "seat": 0.435},
		{"x": 20.0, "reach": 1.0, "loops": ["fish"], "slots": [[19.45, -0.62, 126], [20.55, -0.60, 132]], "seat": 0.32},
	],
	"away": [
		{"x": 21.5, "reach": 1.6, "loops": ["eat"], "slots": [[21.90, -0.83, 16], [22.70, -0.83, -16]], "seat": 0.37},
		{"x": 24.2, "reach": 1.0, "loops": ["talk", "sit"], "slots": [[23.86, -1.08, 40], [24.54, -1.08, -40]], "seat": 0.48},
		{"x": 14.7, "reach": 1.0, "loops": ["write", "read"], "slots": [[14.36, -1.12, 16], [15.00, -1.12, -12]], "seat": 0.48},
	],
	"across": [
		{"x": 34.4, "reach": 1.0, "loops": ["eat"], "slots": [[33.86, -0.98, 72], [34.94, -0.98, -72]], "seat": 0.48, "own": [1, 1]},
	],
	"village": [
		{"x": 27.0, "reach": 1.2, "loops": ["fish"], "slots": [[26.62, -0.20, 126], [27.42, -0.20, 132]]},
	],
	"seaside": [
		{"x": 34.0, "reach": 1.0, "loops": ["eat"], "slots": [[33.15, -2.12, 74], [34.85, -2.12, -74]], "seat": 0.46, "table": 0.79, "edge": 0.24},
	],
	# 12-22 添的十五张图。四档人家一人一套，右头那家是左头翻过来的（x → 图宽 - x）
	"yard": [
		{"x": 3.6, "reach": 0.9, "loops": ["write", "brush"], "slots": [[3.42, -1.32, 150], [3.88, -1.32, -150]], "seat": 0.42, "own": [0, 1], "table": 0.71, "edge": 0.26},
		{"x": 3.6, "reach": 0.9, "loops": ["read"], "slots": [[3.42, -1.32, 20], [4.08, -1.05, -20]], "seat": 0.42, "own": [0, 1]},
		{"x": 5.3, "reach": 0.8, "loops": ["eat", "type"], "slots": [[4.50, -1.50, 80], [5.94, -1.50, -80]], "seat": 0.32, "table": 0.6, "edge": 0.22},
		{"x": 28.6, "reach": 0.9, "loops": ["write", "brush"], "slots": [[28.32, -1.32, 150], [28.78, -1.32, -150]], "seat": 0.42, "own": [1, 0], "table": 0.71, "edge": 0.26},
		{"x": 28.6, "reach": 0.9, "loops": ["read"], "slots": [[28.12, -1.05, 20], [28.78, -1.32, -20]], "seat": 0.42, "own": [1, 0]},
		{"x": 26.9, "reach": 0.8, "loops": ["eat", "type"], "slots": [[26.26, -1.50, 80], [27.70, -1.50, -80]], "seat": 0.32, "table": 0.6, "edge": 0.22},
		{"x": 14.5, "reach": 1.0, "loops": ["read", "talk"], "slots": [[14.30, -0.78, 15], [14.86, -0.78, -15]], "seat": 0.36},
		{"x": 14.5, "reach": 1.0, "loops": ["write", "brush"], "slots": [[13.88, -1.40, 82], [14.60, -1.92, -4]], "seat": 0.32, "own": [1, 1], "table": 0.54, "edge": 0.22},
	],
	"nook": [
		{"x": 3.8, "reach": 0.9, "loops": ["write", "brush"], "slots": [[3.62, -1.34, 158], [4.10, -1.34, -158]], "seat": 0.44, "own": [0, 1], "table": 0.74, "edge": 0.26},
		{"x": 3.8, "reach": 0.9, "loops": ["read"], "slots": [[3.62, -1.34, 20], [4.24, -1.10, -20]], "seat": 0.44, "own": [0, 1]},
		{"x": 6.2, "reach": 0.9, "loops": ["eat", "type"], "slots": [[5.40, -1.60, 84], [7.00, -1.60, -84]], "seat": 0.45, "table": 0.746, "edge": 0.28},
		{"x": 21.8, "reach": 0.9, "loops": ["write", "brush"], "slots": [[21.50, -1.34, 158], [21.98, -1.34, -158]], "seat": 0.44, "own": [1, 0], "table": 0.74, "edge": 0.26},
		{"x": 21.8, "reach": 0.9, "loops": ["read"], "slots": [[21.36, -1.10, 20], [21.98, -1.34, -20]], "seat": 0.44, "own": [1, 0]},
		{"x": 19.4, "reach": 0.9, "loops": ["eat", "type"], "slots": [[18.60, -1.60, 84], [20.20, -1.60, -84]], "seat": 0.45, "table": 0.746, "edge": 0.28},
		{"x": 15.4, "reach": 1.0, "loops": ["cook"], "slots": [[15.12, -1.68, 172], [15.72, -1.68, -172]], "table": 0.83, "edge": 0.29},
	],
	"tongzi": [
		{"x": 3.6, "reach": 0.9, "loops": ["write", "brush"], "slots": [[3.42, -1.55, 155], [3.92, -1.55, -155]], "seat": 0.44, "own": [0, 1], "table": 0.77, "edge": 0.25},
		{"x": 3.6, "reach": 0.9, "loops": ["read"], "slots": [[3.42, -1.55, 20], [4.10, -1.25, -20]], "seat": 0.44, "own": [0, 1]},
		{"x": 5.7, "reach": 0.8, "loops": ["eat", "type"], "slots": [[5.12, -1.50, 86], [6.38, -1.50, -86]], "seat": 0.42, "table": 0.735, "edge": 0.18},
		{"x": 30.4, "reach": 0.9, "loops": ["write", "brush"], "slots": [[30.08, -1.55, 155], [30.58, -1.55, -155]], "seat": 0.44, "own": [1, 0], "table": 0.77, "edge": 0.25},
		{"x": 30.4, "reach": 0.9, "loops": ["read"], "slots": [[29.90, -1.25, 20], [30.58, -1.55, -20]], "seat": 0.44, "own": [1, 0]},
		{"x": 28.3, "reach": 0.8, "loops": ["eat", "type"], "slots": [[27.62, -1.50, 86], [28.88, -1.50, -86]], "seat": 0.42, "table": 0.735, "edge": 0.18},
		{"x": 18.4, "reach": 1.0, "loops": ["write", "brush", "read"], "slots": [[17.84, -2.00, 82], [19.16, -2.00, -82]], "seat": 0.30, "table": 0.54, "edge": 0.21},
	],
	"compound": [
		{"x": 6.0, "reach": 1.0, "loops": ["write", "brush"], "slots": [[5.60, -1.74, 172], [6.15, -1.74, -164]], "seat": 0.47, "own": [0, 1], "table": 0.78, "edge": 0.27},
		{"x": 5.6, "reach": 0.8, "loops": ["read"], "slots": [[5.05, -1.30, 25], [6.25, -1.30, -25]], "seat": 0.42, "own": [1, 1]},
		{"x": 10.0, "reach": 1.1, "loops": ["eat", "type"], "slots": [[10.22, -2.32, 5], [10.83, -2.32, -5]], "seat": 0.47, "table": 0.776, "edge": 0.22},
		{"x": 40.0, "reach": 1.0, "loops": ["write", "brush"], "slots": [[39.85, -1.74, 164], [40.40, -1.74, -172]], "seat": 0.47, "own": [1, 0], "table": 0.78, "edge": 0.27},
		{"x": 40.4, "reach": 0.8, "loops": ["read"], "slots": [[39.75, -1.30, 25], [40.95, -1.30, -25]], "seat": 0.42, "own": [1, 1]},
		{"x": 36.0, "reach": 1.1, "loops": ["eat", "type"], "slots": [[35.17, -2.32, 5], [35.78, -2.32, -5]], "seat": 0.47, "table": 0.776, "edge": 0.22},
		{"x": 24.2, "reach": 1.0, "loops": ["read", "talk"], "slots": [[23.90, -1.75, 15], [24.50, -1.75, -15]], "seat": 0.45},
	],
	"villa": [
		{"x": 8.2, "reach": 1.2, "loops": ["piano"], "slots": [[7.23, -1.97, 90], [7.23, -1.45, 90]], "seat": 0.52, "table": 0.795, "edge": 0.44, "keys": true},
		{"x": 42.8, "reach": 1.2, "loops": ["piano"], "slots": [[43.77, -1.97, -90], [43.77, -1.45, -90]], "seat": 0.52, "table": 0.795, "edge": 0.44, "keys": true},
		{"x": 5.4, "reach": 0.8, "loops": ["write", "brush"], "slots": [[5.05, -2.29, 6], [5.68, -2.29, -6]], "seat": 0.48, "own": [1, 1], "table": 0.82, "edge": 0.24},
		{"x": 5.4, "reach": 0.8, "loops": ["read"], "slots": [[5.35, -0.82, 15], [6.30, -0.95, -25]], "seat": 0.46, "own": [0, 1]},
		{"x": 6.9, "reach": 0.6, "loops": ["write"], "slots": [[6.78, -1.92, 6], [7.24, -1.92, -6]], "seat": 0.34, "own": [1, 1], "table": 0.6, "edge": 0.22},
		{"x": 11.5, "reach": 1.0, "loops": ["eat", "type"], "slots": [[11.15, -2.15, 5], [11.95, -2.15, -5]], "seat": 0.52, "table": 0.8, "edge": 0.20},
		{"x": 45.6, "reach": 0.8, "loops": ["write", "brush"], "slots": [[45.32, -2.29, 6], [45.95, -2.29, -6]], "seat": 0.48, "own": [1, 1], "table": 0.82, "edge": 0.24},
		{"x": 45.6, "reach": 0.8, "loops": ["read"], "slots": [[44.70, -0.95, 25], [45.65, -0.82, -15]], "seat": 0.46, "own": [1, 0]},
		{"x": 44.1, "reach": 0.6, "loops": ["write"], "slots": [[43.76, -1.92, 6], [44.22, -1.92, -6]], "seat": 0.34, "own": [1, 1], "table": 0.6, "edge": 0.22},
		{"x": 39.5, "reach": 1.0, "loops": ["eat", "type"], "slots": [[39.05, -2.15, 5], [39.85, -2.15, -5]], "seat": 0.52, "table": 0.8, "edge": 0.20},
		{"x": 19.0, "reach": 1.0, "loops": ["read", "talk"], "slots": [[18.28, -1.72, 40], [19.72, -1.72, -40]], "seat": 0.45},
		{"x": 19.0, "reach": 1.0, "loops": ["write", "brush"], "slots": [[18.28, -1.76, 88], [19.72, -1.76, -88]], "seat": 0.45, "table": 0.73, "edge": 0.32},
	],
	"fair": [
		{"x": 34.2, "reach": 1.0, "loops": ["gaze"], "slots": [[33.80, -0.92, -38], [34.50, -0.92, -38]], "seat": 0.38},
	],
	"library": [
		{"x": 19.6, "reach": 1.0, "loops": ["read", "write"], "slots": [[18.91, -2.40, 4], [20.17, -2.40, -4]], "seat": 0.46, "table": 0.8, "edge": 0.26},
		{"x": 22.1, "reach": 1.0, "loops": ["read", "write"], "slots": [[21.43, -2.40, 4], [22.69, -2.40, -4]], "seat": 0.46, "table": 0.8, "edge": 0.26},
	],
	"station": [
		{"x": 3.3, "reach": 1.0, "loops": ["talk"], "slots": [[2.60, -1.32, 18], [3.50, -1.32, -18]], "seat": 0.45},
		{"x": 14.8, "reach": 1.0, "loops": ["talk"], "slots": [[14.16, -1.32, 18], [15.00, -1.32, -18]], "seat": 0.45},
	],
	"zoo": [
		{"x": 15.5, "reach": 1.0, "loops": ["read", "talk"], "slots": [[15.20, -2.53, 18], [15.80, -2.53, -18]], "seat": 0.45},
	],
	"store": [
		{"x": 21.5, "reach": 1.0, "loops": ["read", "talk"], "slots": [[21.20, -1.71, 15], [21.80, -1.71, -15]], "seat": 0.43},
		{"x": 28.3, "reach": 0.8, "loops": ["eat"], "slots": [[28.30, -2.30, 40], [29.25, -2.30, -40]], "seat": 0.82},
		{"x": 32.0, "reach": 1.2, "loops": ["eat", "talk"], "slots": [[31.98, -1.75, 82], [33.22, -1.75, -82]], "seat": 0.45, "table": 0.76, "edge": 0.20},
	],
	"lane": [
		{"x": 8.2, "reach": 0.8, "loops": ["gaze"], "slots": [[7.86, -3.12, -8], [8.46, -3.12, -14]], "seat": 0.46},
		{"x": 15.8, "reach": 1.0, "loops": ["gaze"], "slots": [[14.90, -2.68, 0], [16.80, -2.68, 0]], "seat": 0.55},
		{"x": 20.8, "reach": 1.0, "loops": ["read", "talk"], "slots": [[20.45, -1.52, 12], [21.10, -1.52, -12]], "seat": 0.45},
		{"x": 26.6, "reach": 1.0, "loops": ["gaze", "eat"], "slots": [[26.60, -2.20, 8], [28.25, -2.20, -14]], "seat": 0.45},
	],
	"hotel": [
		{"x": 12.4, "reach": 1.0, "loops": ["eat", "talk"], "slots": [[11.28, -2.20, 86], [13.52, -2.20, -86]], "seat": 0.46, "table": 0.77, "edge": 0.20},
		{"x": 21.4, "reach": 1.0, "loops": ["eat", "talk"], "slots": [[20.28, -2.20, 86], [22.52, -2.20, -86]], "seat": 0.46, "table": 0.77, "edge": 0.20},
		{"x": 31.4, "reach": 1.0, "loops": ["wash"], "slots": [[30.98, -2.44, 176], [32.03, -2.44, 184]]},
		{"x": 34.1, "reach": 1.0, "loops": ["eat", "talk"], "slots": [[33.48, -1.75, 86], [34.82, -1.75, -86]], "seat": 0.36, "table": 0.62, "edge": 0.22},
	],
	"bus": [
		{"x": 3.0, "reach": 0.8, "loops": ["gaze", "talk"], "slots": [[2.84, -1.26, 6], [3.28, -1.26, -6]], "seat": 0.58},
		{"x": 10.1, "reach": 0.6, "loops": ["gaze"], "slots": [[9.70, -0.70, 20], [10.42, -0.60, -20]]},
		{"x": 12.3, "reach": 0.7, "loops": ["gaze"], "slots": [[11.95, -0.72, 200], [12.75, -0.72, 170]]},
		{"x": 16.6, "reach": 1.0, "loops": ["gaze", "read"], "slots": [[16.00, -1.52, -80], [17.00, -1.52, -80]], "seat": 0.46},
	],
	"blossom": [
		{"x": 22.7, "reach": 1.2, "loops": ["talk"], "slots": [[22.34, -1.94, 6], [23.06, -1.94, -6]], "seat": 0.50},
		{"x": 11.6, "reach": 1.0, "loops": ["talk"], "slots": [[11.26, -1.87, 10], [11.94, -1.87, -10]], "seat": 0.475},
		{"x": 7.6, "reach": 1.2, "loops": ["gaze"], "slots": [[7.15, -1.55, 174], [8.05, -1.55, 186]]},
		{"x": 15.8, "reach": 1.2, "loops": ["gaze"], "slots": [[15.40, -1.75, 174], [16.25, -1.75, 186]]},
		{"x": 29.0, "reach": 1.2, "loops": ["gaze"], "slots": [[28.55, -3.10, 172], [29.45, -3.10, 188]]},
	],
	"campus": [
		{"x": 20.15, "reach": 1.1, "loops": ["read", "write"], "slots": [[19.83, -1.92, -86], [20.67, -1.92, -86]], "seat": 0.46, "table": 0.77, "edge": 0.26},
		{"x": 27.9, "reach": 1.4, "loops": ["read", "write"], "slots": [[27.05, -2.50, 6], [28.75, -2.50, -6]], "seat": 0.60, "table": 0.90, "edge": 0.38},
		{"x": 12.5, "reach": 1.0, "loops": ["talk"], "slots": [[12.16, -1.87, 10], [12.84, -1.87, -10]], "seat": 0.475},
		{"x": 8.0, "reach": 1.2, "loops": ["gaze"], "slots": [[7.55, -1.55, 174], [8.45, -1.55, 186]]},
	],
	"beacon": [
		{"x": 12.5, "reach": 1.3, "loops": ["sit", "talk", "read", "gaze"], "slots": [[12.0, -2.05, 0], [13.0, -2.05, 0]], "seat": 0.45},
		{"x": 21.4, "reach": 1.2, "loops": ["chess", "talk", "write"], "slots": [[20.48, -1.65, 80], [22.32, -1.65, -80]], "seat": 0.45, "table": 0.75, "edge": 0.46},
	],
	"aquarium": [
		{"x": 17.0, "reach": 2.4, "loops": ["sit", "talk", "read", "gaze"], "slots": [[16.6, -2.55, 180], [17.4, -2.55, 180]], "seat": 0.24},
	],
	"ownshop": [
		{"x": 5.4, "reach": 1.2, "loops": ["eat", "talk", "read", "write"], "slots": [[4.50, -1.60, 80], [6.30, -1.60, -80]], "seat": 0.45, "table": 0.74, "edge": 0.30},
		{"x": 22.4, "reach": 1.2, "loops": ["eat", "talk", "read", "write"], "slots": [[21.50, -1.60, 80], [23.30, -1.60, -80]], "seat": 0.45, "table": 0.74, "edge": 0.30},
	],
	"dunes": [
		{"x": 11.5, "reach": 1.2, "loops": ["eat", "talk"], "slots": [[10.66, -2.30, 80], [12.34, -2.30, -80]], "seat": 0.40, "table": 0.60, "edge": 0.29},
		{"x": 18.0, "reach": 1.2, "loops": ["gaze"], "slots": [[17.55, -1.60, 172], [18.45, -1.60, 188]]},
	],
	"lijiang": [
		{"x": 26.9, "reach": 1.2, "loops": ["eat", "talk"], "slots": [[26.06, -2.0, 80], [27.74, -2.0, -80]], "seat": 0.40, "table": 0.60, "edge": 0.29},
		{"x": 6.3, "reach": 1.2, "loops": ["talk", "gaze"], "slots": [[5.92, -1.78, 12], [6.68, -1.78, -12]], "seat": 0.47},
		{"x": 12.4, "reach": 1.2, "loops": ["fish", "gaze"], "slots": [[12.02, -6.0, 172], [12.80, -6.0, 188]]},
		{"x": 17.6, "reach": 1.2, "loops": ["gaze"], "slots": [[17.15, -1.60, 172], [18.05, -1.60, 188]]},
	],
	"steppe": [
		{"x": 9.6, "reach": 1.2, "loops": ["eat", "talk"], "slots": [[8.74, -2.30, 80], [10.46, -2.30, -80]], "seat": 0.40, "table": 0.60, "edge": 0.24},
		{"x": 17.2, "reach": 1.2, "loops": ["talk", "gaze"], "slots": [[15.65, -2.20, 62], [18.75, -2.20, -62]], "seat": 0.44},
		{"x": 24.6, "reach": 1.0, "loops": ["chalk"], "slots": [[22.50, -2.50, 160], [24.20, -2.50, 206]]},
		{"x": 5.2, "reach": 1.2, "loops": ["gaze"], "slots": [[5.90, -1.35, 172], [6.80, -1.35, 188]]},
		{"x": 30.6, "reach": 1.2, "loops": ["gaze"], "slots": [[30.15, -1.60, 174], [31.05, -1.60, 186]]},
	],
	"snowtown": [
		{"x": 14.7, "reach": 1.2, "loops": ["talk"], "slots": [[13.15, -2.20, 62], [16.25, -2.20, -62]], "seat": 0.44},
		{"x": 14.7, "reach": 1.2, "loops": ["gaze"], "slots": [[13.70, -1.45, 172], [15.70, -1.45, 188]]},
	],
	"lantern": [
		{"x": 15.0, "reach": 1.0, "loops": ["brush"], "slots": [[14.55, -1.30, 176], [15.45, -1.30, 184]]},
		{"x": 15.0, "reach": 1.0, "loops": ["gaze"], "slots": [[14.50, -1.25, 172], [15.40, -1.25, 188]]},
		{"x": 27.6, "reach": 1.0, "loops": ["talk", "gaze"], "slots": [[27.26, -1.16, 12], [27.94, -1.16, -12]], "seat": 0.47},
	],
	"greatwall": [
		{"x": 9.4, "reach": 0.9, "loops": ["gaze"], "slots": [[9.20, -1.02, 178], [10.20, -1.25, 196]]},
		{"x": 16.5, "reach": 1.0, "loops": ["talk"], "slots": [[16.15, -2.86, 10], [16.85, -2.86, -10]], "seat": 0.40},
		{"x": 16.5, "reach": 1.0, "loops": ["gaze"], "slots": [[14.10, -2.45, 172], [14.75, -2.45, 188]]},
		{"x": 28.2, "reach": 1.0, "loops": ["talk", "gaze"], "slots": [[27.86, -1.34, 12], [28.54, -1.34, -12]], "seat": 0.47},
	],
	"arcade": [
		{"x": 11.4, "reach": 0.8, "loops": ["type"], "slots": [[11.18, -3.18, 180], [11.72, -3.18, 180]], "seat": 0.50, "table": 1.02, "edge": 0.33},
		{"x": 11.5, "reach": 0.8, "loops": ["gaze"], "slots": [[11.00, -1.95, 176], [11.95, -1.95, 184]]},
		{"x": 15.8, "reach": 0.8, "loops": ["gaze"], "slots": [[15.40, -2.50, 176], [16.15, -2.50, 186]]},
		{"x": 17.9, "reach": 0.7, "loops": ["hop"], "slots": [[17.30, -2.60, 8], [18.20, -2.60, -8]]},
		{"x": 24.3, "reach": 1.0, "loops": ["type", "write"], "slots": [[23.65, -3.10, 180], [24.95, -3.10, 180]], "seat": 0.46, "table": 0.84, "edge": 0.30},
	],
}
## 没有现成棋桌的地方下棋（楼下打牌、教孩子下棋）：两张马扎、中间一只倒扣的木箱当桌子
const LOOSE_CHESS := {"seat": 0.38, "table": 0.56, "gap": 0.66, "z": -0.10}


## 人在这儿做这件事，该到哪去。x：站的地方（米）；other_x、other_loop：对门站的地方、在做什么（不在跟前就给 INF）。
## 返回空的 = 就站在原处做；有的话：at 座位（世界坐标，y 是地面）、place 交给小人的那一份
static func at(scene: String, loop: String, x: float, other_x := INF, other_loop := "") -> Dictionary:
	var pair := is_finite(other_x)
	var together := pair and other_loop == loop
	# 两个人一起做时各往两边让了半步，按两人中间算
	var best := _find(scene, loop, x, (x + other_x) * 0.5 if together else x)
	if best.is_empty():
		return _loose_chess(x, other_x if together else INF) if loop == "chess" else {}
	var slots: Array = best.slots
	var k := 0
	if pair and not together:
		# 各做各的，可用的是同一张桌子：也得一人一边
		var his := _find(scene, other_loop, other_x, other_x)
		pair = not his.is_empty() and absf(float(his.slots[0][0]) - float(slots[0][0])) < 0.4
	if pair:
		k = 0 if x <= other_x else 1
	elif absf(x - float(slots[1][0])) < absf(x - float(slots[0][0])):
		k = 1
	return _seat(best, k)


## 第 k 个座位：坐哪、朝哪、多高
static func _seat(best: Dictionary, k: int) -> Dictionary:
	var c: Array = best.slots[k]
	var place := {"yaw": deg_to_rad(float(c[2]))}
	if best.has("seat"):
		place.seat = best.seat
		place.own = best.has("own") and int(best.own[k]) == 1
	for key in ["table", "edge", "rail", "back", "keys"]:
		if best.has(key):
			place[key] = best[key]
	var pos := Vector3(float(c[0]), 0.0, float(c[1]))
	if best.has("board"):
		var b: Array = best.board
		place.board = Vector3(b[0], b[1], b[2]) - pos
	return {"at": pos, "place": place}


## 歇脚（stage3d 的 _rests）：没事做、站久了，跟前有现成的长椅、栏杆就过去。
## 要坐得开的：不带桌子、不用自己拿马扎、脸大致朝镜头
static func restable(s: Dictionary) -> bool:
	if not (s.has("seat") or s.has("rail")) or s.has("table") or s.has("own") or s.has("only"):
		return false
	return absf(float(s.slots[0][2])) <= 45.0 and absf(float(s.slots[1][2])) <= 45.0


## 跟前哪儿能歇着。other_x：对门站在哪（不在跟前给 INF），给 TA 留着靠 TA 的那个座；
## his：TA 已经坐下的地方，我坐 TA 旁边，站得稍远一点也过去
static func rest(scene: String, x: float, other_x := INF, his := Vector3.INF) -> Dictionary:
	var with := his.is_finite()
	var best := _find(scene, "", x, (x + his.x) * 0.5 if with else x, true)
	if best.is_empty():
		return {}
	var a: float = best.slots[0][0]
	var b: float = best.slots[1][0]
	if with and minf(absf(his.x - a), absf(his.x - b)) < 0.05:
		return _seat(best, 1 if absf(his.x - a) < 0.05 else 0)
	return _seat(best, (0 if x <= other_x else 1) if is_finite(other_x) else (0 if absf(x - a) <= absf(x - b) else 1))


static func _find(scene: String, loop: String, x: float, mid: float, idle := false) -> Dictionary:
	var best := {}
	var near := INF
	for s: Dictionary in SPOTS.get(scene, []):
		var d := minf(absf(x - float(s.x)), absf(mid - float(s.x)))
		if (restable(s) if idle else loop in s.loops) and d <= float(s.reach) and d < near:
			near = d
			best = s
	return best


static func _loose_chess(x: float, other_x: float) -> Dictionary:
	var c := LOOSE_CHESS
	var mid := (x + other_x) * 0.5 if is_finite(other_x) else x + float(c.gap)
	var side := -1.0 if x < mid else 1.0
	var pos := Vector3(mid + side * float(c.gap), 0.0, float(c.z))
	# 木箱只由左边那个人带着，不然两只叠在一起
	return {"at": pos, "place": {"yaw": -side * deg_to_rad(80.0), "seat": c.seat, "own": true, "table": c.table, "edge": float(c.gap) - 0.26,
		"board": Vector3(-side * float(c.gap), float(c.table) + 0.012, 0.03), "crate": side < 0.0}}
