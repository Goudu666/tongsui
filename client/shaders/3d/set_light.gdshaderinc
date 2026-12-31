// 场景这一层的光（docs/ART_DIRECTION.md 第 2、5 节）：两块、硬边、边上一条窄网点。
// 约定：AMBIENT 是这个时段的影色，LIGHT_COLOR / PI 是「主光色 - 影色」。暗面 = 底色 × 影色，亮面 = 底色 × 主光色。
// 值全是 sRGB 原值：GL Compatibility 不做线性转换，写进去什么出来就是什么。
#include "ink.gdshaderinc"

// 台子是横的还是能四面走的（docs/TOWN3D.md「跟着镜头走的远近」）。
// g_me：主角脚下（米）。g_look：xz 是镜头朝哪（水平、一米长），y 写 1 就是能四面走的街，0 是横版的台子。
// 横版的场景谁也不用写：默认 (0,0,0) 和 (0,0,-1)，下头算出来的 z 就是原来的世界 z，一个像素都不变。
global uniform vec3 g_me;
global uniform vec3 g_look;
bool roam() { return g_look.y > 0.5; }

// 把「离人走的那条线多深」换成「顺着镜头看过去，比主角远多少」。四面走的时候往前那半边按直线距离算：转镜头，墙不跟着变颜色
vec3 stage_of(vec3 w) {
	vec2 q = w.xz - g_me.xz;
	float d = dot(q, g_look.xz);
	if (g_look.y > 0.5) {
		float r = length(q);
		d = mix(d, r, smoothstep(0.0, 0.6, d / max(r, 0.01)));
	}
	return vec3(w.x, w.y, -d);
}

// 空气：越远的楼和树越往天色里化，前后就拉开了。掺在底色里，夜里、傍晚照旧跟着那个时段的光走
const vec3 HAZE = vec3(0.70, 0.76, 0.80);
float haze_at(vec3 w) {
	vec3 world = stage_of(w);
	if (roam()) return 0.16 * smoothstep(8.0, 30.0, -world.z) + 0.52 * smoothstep(26.0, 150.0, -world.z);
	return 0.32 * smoothstep(1.8, 10.0, -world.z) + 0.44 * smoothstep(8.0, 46.0, -world.z);
}

// 跟前那一条（路沿、马路、花池）：压在画面最底下，收成一块沉的，眼睛才往人身上去，不往边上跑（docs/SCENE_CRAFT.md「四边压暗」）
float fore(vec3 world) {
	if (roam()) return 0.0;      // 四面走的街没有「台口」
	return smoothstep(0.95, 1.7, world.z) * (1.0 - smoothstep(0.35, 0.7, world.y));
}

// 明度分组：人身后那一层自己的深浅收拢，往一个中间的灰靠，颜色不变。背景归成一档，人才在另一档跳得出来
const float GROUP = 0.62;
vec3 grouped(vec3 col, vec3 w) {
	vec3 world = stage_of(w);
	float l = max(dot(col, vec3(0.30, 0.56, 0.14)), 0.02);
	float back = roam() ? 0.42 * smoothstep(5.0, 22.0, -world.z) : smoothstep(0.7, 2.8, -world.z);
	float front = fore(w);
	return col * clamp(mix(mix(l, 0.46, GROUP * back), 0.20, 0.72 * front) / l, 0.3, 3.0);
}

// 聚拢：细节留在人身边。越往后、越往人头顶上去、越往镜头跟前的地上来，料子上的花纹越淡，墙和地就是一整块颜色，眼睛才有地方歇（docs/SCENE_CRAFT.md「歇眼」）。回收掉几成
float hush(vec3 w) {
	vec3 world = stage_of(w);
	if (roam()) return 0.70 * smoothstep(9.0, 30.0, -world.z);
	float off = 0.66 * smoothstep(0.8, 3.2, -world.z) + 0.72 * smoothstep(0.35, 1.5, world.z);
	return 1.0 - (1.0 - off) * (1.0 - 0.60 * smoothstep(1.9, 3.3, world.y));
}

global uniform float g_wet;     // 下雨：1。天是一床匀匀的灰云，没有云影

// 云影：天上的云在人身后落下大块的影子，一屏里有一片亮、一片暗，人站的那条线总在太阳里（舞台上叫让开主角的光）。
// 顺着太阳的方向落：地上和墙上接得起来。慢慢地飘。to_sun 是世界里朝太阳的方向，返回照到几成
float cloud_cover(vec3 world, vec3 to_sun) {
	if (g_wet > 0.5) return 1.0;
	vec2 q = world.xz - to_sun.xz * (world.y / max(to_sun.y, 0.35));
	if (roam()) {
		// 四面走：云影大一圈、淡一点，主角站的那一圈总在太阳里，往外才有
		q = q * 0.34 + vec2(TIME * 0.03, 0.0);
		float sr = sin(q.x * 0.46 + 1.3 + 1.1 * sin(q.y * 0.42)) + 0.55 * sin(q.x * 0.93 - q.y * 0.61 + 2.0);
		return 1.0 - 0.72 * smoothstep(-0.12, 0.14, sr) * smoothstep(6.0, 13.0, length(world.xz - g_me.xz));
	}
	q.x += TIME * 0.05;
	float s = sin(q.x * 0.46 + 1.3 + 1.1 * sin(q.y * 0.42)) + 0.55 * sin(q.x * 0.93 - q.y * 0.61 + 2.0);
	return 1.0 - 0.80 * smoothstep(-0.22, 0.10, s) * smoothstep(0.9, 2.4, -world.z) * (1.0 - smoothstep(26.0, 44.0, -world.z));
}

// 投影边缘：阴影图自己糊出来的那一圈，换成一格格的网点。a 是照到几成
float shadow_edge(float a, vec2 frag, float px) {
	float tone = 1.0 - smoothstep(0.30, 0.62, a);   // 只留贴着边的一窄条：以前半影有多宽就点多宽，影子一多，地上全是点子
	return (1.0 - ink_dots(frag, px, tone) * step(0.02, tone)) * step(tone, 0.93);
}

// 太阳、月亮照没照到
float sun_lit(float ndl, float att, vec2 frag, float px) {
	return ink_step(0.05, ndl) * shadow_edge(att, frag, px);
}

// 灯有灯罩，光往下走：人身后的墙，灯只照亮下半截，越往上越沉进夜色里。
// 以前一面墙从地到顶一样亮、一样黄，夜里拍出来像傍晚；上头暗了，招牌、窗子和人才是亮的（docs/SCENE_CRAFT.md 第六轮）
// 快照不到的地方颜色先偏紫再黑，不是黄乘着黑（那是一片泥）
vec3 lamp_reach(vec3 world) {
	if (roam()) return mix(vec3(1.0), vec3(0.42, 0.30, 0.48), smoothstep(2.6, 5.4, world.y));
	float up = smoothstep(0.4, 1.4, -world.z) * smoothstep(1.5, 3.6, world.y);
	return mix(vec3(1.0), vec3(0.34, 0.22, 0.42), up);
}

// 路灯、台灯：灯底下整块亮，外头一窄圈网点，再外头淡下去。
// back：离人身后多远（0 到 1）。人跟前的地上是网点；身后的墙上慢慢暗下去，不然墙上印着一个硬边的圆，像舞台追光
// 灯开得多足只管亮度封顶，不管圈的大小（圈由 omni_range 定）
vec3 lamp_lit(vec3 lc, float ndl, float att, vec2 frag, float px, float back) {
	float v = att * smoothstep(-0.12, 0.3, ndl);
	float core = ink_step(0.34, v);
	// 网点只留贴着圈边的一窄条，再往外是一层淡下去的光。以前从圈边一直点到灯够得着的尽头，傍晚灯刚亮，整片地都蒙着一层点子
	float ring = max(ink_dots(frag + vec2(px * 0.5), px, smoothstep(0.25, 0.35, v) * 0.85), 0.42 * smoothstep(0.06, 0.34, v));
	float lit = mix(max(core, ring), smoothstep(0.02, 0.62, v), back);
	vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
	// 圈里不是一块死亮：灯底下最亮，往圈边上落一档
	return c * mix(0.66, 1.0, smoothstep(0.25, 1.0, v)) * lit;
}
