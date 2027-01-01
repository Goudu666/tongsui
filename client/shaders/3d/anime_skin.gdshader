shader_type spatial;
render_mode cull_back;
// 日漫脸的皮肤（docs/CHARACTERS.md 第三套）。脸、脖子、手共用：明暗只切一刀，刀口窄窄一道渗红；脸的切法由贴图里画的偏置改，
// 鼻影、远眼底下那块三角亮都是画的，不靠真鼻子去投。UV2 = (1 有贴图 0 平色, 1 不描线，给 figure_line 用)。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform sampler2D skin_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable; // R 偏置（光从人的左手来） G 恒暗 B 高光 A 脸红
uniform vec3 tone = vec3(0.98, 0.88, 0.82);
uniform bool body = false;            // 手和身上：没有贴图
uniform float flush : hint_range(0.0, 1.0) = 0.0;   // 脸红：两颊到鼻梁一条红，带几道斜线；整张脸只跟着暖一点
uniform float tear : hint_range(0.0, 1.0) = 0.0;    // 眼眶湿了几分：下眼皮红一圈
uniform vec2 drip = vec2(0.0);        // 左眼、右眼那滴泪淌到哪了：0 还没掉，1 到下巴，过了 1 只剩一道印子慢慢干
uniform float pale : hint_range(0.0, 1.0) = 0.0;    // 脸色发青：吓着了、窘住了，从额头往下灰下来，刷几道竖线
uniform float bold = 1.0;            // 离得远，泪痕画粗几倍，不然只剩一根头发丝
uniform float edge = 0.46;            // 半兰伯特过了这个数算亮
uniform float blur = 0.055;
uniform vec3 seep = vec3(0.30, 0.02, -0.03);   // 交界那一道往红里偏多少
uniform vec3 sun_skin = vec3(0.92, 0.48, 0.60);     // 太阳那份光收几成，stage3d.gd 照这张图、这个钟点的影色算好喂进来
uniform vec3 sun_shade = vec3(0.607, 0.331, 0.184);  // 暗面也留几成主光：影色发灰发紫，不留就没有血色
uniform vec3 fill_skin = vec3(0.92, 0.48, 0.60);     // 补光、轮廓光收几成：不是太阳那几盏（light_specular 都不到 0.5，太阳是 1）
uniform vec3 fill_shade = vec3(0.607, 0.331, 0.184);
uniform vec3 head_x = vec3(1.0, 0.0, 0.0);
global uniform float g_night;

varying vec3 k;
varying vec3 wet;                     // 泪痕：几分、反不反光、几分发暗
varying float own;
varying float flip;

void vertex() {
	own = body ? 0.0 : UV2.x;
	NORMAL = normalize(NORMAL);
	// 太阳投影的那一趟整个人顺着光往后退：地上的影子不变，自己身上不落碎影
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

// 一道泪：从眼睑外侧往下淌，走两步停一停，路是弯的；头上一颗珠子，后头拖着一道细的。q 从下眼皮量起，贴图坐标（五官贴图的排法各岁数都一样）
vec3 streak(vec2 q, float run) {
	const float LONG = 0.235;
	float y = q.y / LONG;
	float x = (q.x - 0.030 * y - 0.007 * sin(y * 7.0 + 0.6)) / bold;
	float head = min(run, 1.0);
	float dry = 1.0 - smoothstep(1.0, 2.2, run);
	float w = 0.0036 + 0.0012 * sin(y * 19.0);
	float trail = (1.0 - smoothstep(w, w + 0.0016, abs(x))) * step(0.0, y) * step(y, head) * dry;
	vec2 b = vec2(x, (y - head) * LONG / bold) / vec2(0.0068, 0.0098);
	b.x *= 1.0 + 0.5 * max(0.0, -b.y);                                  // 珠子上头尖、下头圆
	float r = length(b);
	float bead = (1.0 - smoothstep(0.86, 1.06, r)) * step(0.001, run) * (1.0 - smoothstep(0.96, 1.04, run));
	float shine = max(bead * (1.0 - smoothstep(0.22, 0.42, length(b - vec2(-0.30, -0.25)))), trail * (1.0 - smoothstep(0.0006, 0.0018, abs(x + 0.0012))) * 0.5);
	float rim = bead * smoothstep(0.62, 0.95, r) + trail * smoothstep(w * 0.4, w + 0.0008, x) * 0.6;
	return vec3(max(trail * 0.62, bead * 0.75), shine, rim);
}

void fragment() {
	OWN_DEPTH
	vec3 col = tone;
	wet = vec3(0.0);
	k = vec3(0.0, 1.0, 0.0);
	flip = 0.0;
	if (own < 0.5) {
		k.g = 1.0 - 0.9 * smoothstep(0.35, 0.65, UV.x);   // 下巴落在脖子上的影
	}
	if (own > 0.5) {
		col = texture(skin_tex, UV).rgb;
		vec4 m = texture(mask_tex, UV);
		k = m.rgb;
		col = mix(col, vec3(0.93, 0.45, 0.42), flush * 0.62 * smoothstep(0.0, 0.49, m.a));
		col = mix(col, vec3(0.80, 0.26, 0.28), flush * 0.85 * smoothstep(0.62, 0.90, m.a));
		k.r = k.r * 2.0 - 1.0;
		flip = texture(mask_tex, vec2(1.0 - UV.x, UV.y)).r * 2.0 - 1.0;   // 光从右手来，偏置左右翻过来用
	}
	if (own > 0.5 && pale > 0.001) {
		float fall = 1.0 - smoothstep(0.42, 0.74, UV.y);
		float bars = smoothstep(0.55, 0.95, sin(UV.x * 210.0) * 0.5 + 0.5) * (1.0 - smoothstep(0.50, 0.63 + 0.03 * sin(UV.x * 97.0), UV.y));
		col = mix(col, col * vec3(0.70, 0.76, 0.93), pale * (0.25 + 0.75 * fall));
		col = mix(col, col * vec3(0.62, 0.66, 0.88), pale * 0.28 * bars);
	}
	if (own > 0.5 && tear > 0.001) {
		vec2 q = vec2(abs(UV.x - 0.5) - 0.150, UV.y - 0.612);
		vec2 lid = (q + vec2(0.012, -0.004)) / vec2(0.085, 0.030);
		col = mix(col, vec3(0.90, 0.42, 0.42), tear * 0.50 * (1.0 - smoothstep(0.35, 1.0, length(lid))));   // 眼圈红
		float run = UV.x > 0.5 ? drip.x : drip.y;
		if (run > 0.0) {
			wet = streak(q, run);
			col = mix(col, mix(col, vec3(0.93, 0.97, 1.0), 0.65), wet.x);
			col *= 1.0 - 0.30 * wet.z;
		}
	}
	col = mix(col, col * vec3(1.0, 0.95, 0.94), flush);
	ALBEDO = skin_night(col, g_night * 0.50);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.62, 0.86, f) * smoothstep(-0.3, 0.5, NORMAL.y + 0.4 * abs(NORMAL.x));
	EMISSION = own_glow(col * vec3(0.10, 0.085, 0.09) * rim * k.g * (own > 0.5 ? 1.0 : 0.35) + col * vec3(0.14, 0.10, 0.08) * g_night + vec3(0.62, 0.68, 0.74) * wet.y);
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	// 脸上的亮边带着肤色、别顶满：鬓角缝里露出来的那一小块脸，亮成纯白就是一块斑
	SPECULAR_LIGHT += edge_glow(LIGHT_COLOR / PI, NORMAL, VIEW, LIGHT, ATTENUATION, back, 0.3) * ALBEDO * vec3(0.62, 0.50, 0.46);
	vec3 key = LIGHT_COLOR / PI * (1.0 - back);
	float nl = dot(NORMAL, LIGHT);
	// 夜里几盏灯凑到一张脸上，越加越收：路灯、店里的灯、补光、月光叠满了，脸就是一张白纸，五官和血色都没了
	float room = 1.0 - g_night * 0.92 * smoothstep(0.12, 0.62, dot(DIFFUSE_LIGHT, vec3(0.30, 0.55, 0.15)));
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hx = normalize((VIEW_MATRIX * vec4(head_x, 0.0)).xyz);
		float side = dot(LIGHT, hx);
		float bias = mix(flip, k.r, step(0.0, side)) * smoothstep(0.05, 0.35, abs(side));
		float h = nl * 0.5 + 0.5 + bias;
		float lit = smoothstep(edge - blur, edge + blur, h) * k.g;
		lit *= mix(1.0, smoothstep(0.35, 0.65, ATTENUATION), 0.55);
		float band = lit * (1.0 - lit) * 4.0;
		float sunny = step(0.5, SPECULAR_AMOUNT);
		vec3 c = mix(mix(fill_shade, fill_skin, lit), mix(sun_shade, sun_skin, lit), sunny) + seep * band * 0.35;
		// 太阳是黄的，肤色本来就浅，乘完红绿两格一起顶满，脸就成了一张淡黄的纸：绿和蓝收一点，留住血色
		DIFFUSE_LIGHT += key * c * room;
		SPECULAR_LIGHT += key * k.b * lit * 0.42;
	} else {
		// 灯是橙的，脸跟着暖三四成就够；几盏叠上来收着亮。屋里的环境光偏紫，灯这一份多给点红，脸才有血色
		float l = dot(key, vec3(0.30, 0.55, 0.15));
		key = mix(vec3(l), key, 0.42) * vec3(1.22, 0.92, 0.74) * 1.0 / (1.0 + 1.1 * l);
		float w = smoothstep(-0.55, 0.75, nl);
		DIFFUSE_LIGHT += key * w * ATTENUATION * mix(0.7, 1.0, k.g) * room;
		SPECULAR_LIGHT += key * k.b * w * ATTENUATION * 0.25;
	}
}
