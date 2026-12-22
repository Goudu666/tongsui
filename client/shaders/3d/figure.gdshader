shader_type spatial;
// 人的身子：一整张蒙皮网格，颜色按顶点里的格子号从 pal 里取（换衣服颜色只改 pal）。
// 画风见 docs/ART_DIRECTION.md：硬边两块明暗，窝里直接到墨，明暗交界压一条窄网点。
// 网格由 tools/art/figures 生成：UV = (颜色格, 窝)，UV2 = (描边粗细, 花样坐标)。
render_mode cull_disabled, diffuse_lambert;

#include "res://shaders/3d/set_light.gdshaderinc"

global uniform float g_night;

uniform vec3 pal[16];
uniform float prop = 0.0;       // 手上的小东西：没有格子号，整件一个颜色
uniform float dots = 0.0;       // 交界上的网点。人身上不用，明暗就两块；留着给特写卡
uniform float dot_cell = 5.0;
uniform float shade_form = 0.5; // 站在影子里还留几成明暗：不留就黑成一块，人看不见了
uniform float edge_light = 1.0; // 迎光那边的一道亮边

varying flat int slot;
varying float cave;
varying float pat;

void vertex() {
	slot = prop > 0.5 ? 1 : int(floor(UV.x * 16.0));
	cave = prop > 0.5 ? 0.0 : UV.y;
	pat = UV2.y;
	// 太阳投影的时候整个人顺着光往后退一截：地上的影子位置不变，自己身上不落碎影（头发、胳膊、领子的影都是画的）
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, mix(0.25, 0.75, smoothstep(0.35, 0.8, VERTEX.y)), 0.0)).xyz;
	}
}

void fragment() {
	vec3 c = pal[clamp(slot, 0, 15)];
	if (slot == 12) {
		// 横条：条纹格和点缀色一条隔一条
		float aa = fwidth(pat) + 0.001;
		c = mix(c, pal[6], smoothstep(0.5 - aa, 0.5 + aa, abs(fract(pat) - 0.5) * 2.0));
	}
	if (pat > 50.0) {
		// 织纹：一道道竖的细线，离远了自己收掉
		float w = fwidth(pat) + 0.001;
		float rib = 1.0 - smoothstep(0.10 - w, 0.10 + w, abs(fract(pat) - 0.5));
		c *= 1.0 - 0.20 * rib * (1.0 - smoothstep(0.25, 0.6, w));
	}
	bool skin = slot == 0;
	if (skin) {
		// 下巴落在脖子上的影：整整一块（wear.py 的 neck_shade 存的坡，在这里切）
		c *= mix(vec3(1.0), vec3(0.80, 0.66, 0.70), smoothstep(0.44, 0.46, cave));
		c = skin_night(c, g_night);
	} else {
		// 窝：领下、褶心。只有真夹住的地方才压墨，细细一道
		// 2 往上是贴上去的影子片（tools/art/figures/folds.py），颜色不动，light() 里按没照到光算
		c = mix(c, mix(INK, c, 0.30), smoothstep(0.66, 0.72, cave) * (1.0 - step(1.5, cave)));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (skin) {
		// 和脸一样自带两成光（figure_face.gdshader 的 own）
		ALBEDO = c * 0.82;
		EMISSION = own_glow(c * 0.18);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO = c * 0.5;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	// 反光、亮边用不带色偏的亮度（主光减影色以后偏黄）
	vec3 lw = vec3(dot(lc, vec3(0.4, 0.4, 0.2)));
	bool painted = slot != 0 && cave > 1.5;     // 画上去的衣褶
	float at = 0.10 + (slot == 0 || painted ? 0.0 : cave * 0.45);
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = mix(shade_form, 1.0, smoothstep(0.42, 0.58, ATTENUATION));
		float lit = painted ? 0.0 : ink_step(at, ndl);
		// 交界往亮面里渗一条网点
		float band = 1.0 - clamp((ndl - at) / 0.17, 0.0, 1.0);
		if (slot != 0 && dots > 0.0) {
			lit *= 1.0 - ink_dots(FRAGCOORD.xy, dot_cell, band * 0.62) * dots;
		}
		DIFFUSE_LIGHT += lc * (slot == 0 ? mix(SKIN_SHADE, vec3(1.0), lit) : vec3(lit)) * sun;
		float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float rim = step(0.70, 1.0 - nv) * step(0.25, ndl) * (1.0 - smoothstep(0.2, 0.4, cave));
		SPECULAR_LIGHT += lw * rim * sun * edge_light * 0.20;
		if (slot == 4 || slot == 9 || slot == 11) {
			// 皮子、金属：一块硬的反光
			float s = dot(normalize(LIGHT + VIEW), NORMAL);
			SPECULAR_LIGHT += lw * (slot == 9 ? vec3(0.55) : mix(ALBEDO, vec3(0.3), 0.15) * 0.55) * step(slot == 9 ? 0.86 : 0.991, s) * step(cave, 1.5) * sun;
		}
	} else {
		// 路灯、店里的灯：和场景同一套（set_light.gdshaderinc）。几盏灯只取最亮的，不叠
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, c * 0.9 * smoothstep(0.196, 0.204, ATTENUATION * smoothstep(-0.12, 0.3, ndl)));
	}
}
