// 场景料子的 light()：surface（各种料）和 indoor（楼里的墙、地、木作）共用。
// 用它的着色器在 vertex() 里写 wpos（世界坐标），在 fragment() 里写 dot_px、in_room、puddle。
#include "set_light.gdshaderinc"

varying vec3 wpos;
varying float dot_px;    // 网点一格多少像素
varying float puddle;    // 这儿多湿（0 干）：映得出灯
varying float in_room;   // 1 = 在屋里：太阳光要过一遍窗棂
varying vec3 bump;       // 带细纹起伏的法线（看的坐标系）。明暗两块的界还按平的 NORMAL 切，起伏只在每一块里头出深浅

// 细纹朝着光还是背着光：砖的上沿亮、下沿暗，跟着太阳走
float relief_lit(vec3 n, vec3 l) {
	return clamp(1.0 + (dot(bump, l) - dot(n, l)) * 1.15, 0.45, 1.5);
}

// 前墙上一排窗：每扇四格宽两格高。q 是光线倒着追到前墙上的位置（米），返回 1 = 透光
float window_light(vec2 q, float aa) {
	float x = fract(q.x / 3.7) * 3.7;
	float inside = smoothstep(0.55 - aa, 0.55 + aa, x) * (1.0 - smoothstep(3.0 - aa, 3.0 + aa, x));
	inside *= 1.0 - smoothstep(4.0 - aa, 4.0 + aa, q.y);
	float bar = abs(fract((x - 0.55) / 0.8167 + 0.5) - 0.5) * 0.8167;
	inside *= smoothstep(0.045 - aa, 0.045 + aa, bar) + step(x, 0.7) + step(2.85, x);
	inside *= smoothstep(0.05 - aa, 0.05 + aa, abs(q.y - 2.35));
	return clamp(inside, 0.0, 1.0);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI * relief_lit(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		// 屋里：光从（看不见的）前墙那几扇窗斜进来，窗棂的影子落在后墙、家具、地上
		float gobo = 1.0;
		// 人身后的墙和东西：影子边是虚的，明暗差也小一档。画面里的线有一大半是影子边，全都利落，人就埋进去了
		float back = roam() ? 0.7 * smoothstep(9.0, 26.0, -stage_of(wpos).z) : smoothstep(0.7, 2.8, -wpos.z);
		if (in_room > 0.5 && !roam()) {
			vec3 l = normalize(mat3(INV_VIEW_MATRIX) * LIGHT);
			vec2 q = wpos.xy + l.xy * (1.3 - wpos.z) / max(l.z, 0.1);
			gobo = window_light(q, 0.6 * max(fwidth(q.x), fwidth(q.y)) + 0.16 * back);   // 窗棂离得越远，影子边越虚
		}
		float lit = sun_lit(ndl, ATTENUATION, FRAGCOORD.xy, dot_px);
		lit = mix(lit, ink_step(0.05, ndl) * smoothstep(0.05, 0.95, ATTENUATION), back) * gobo;
		lit = mix(lit, 0.62 * ink_step(0.05, ndl), 0.16 * back);   // 大片的明暗交给云影（cloud_cover），这里只收一点
		if (in_room < 0.5) lit *= cloud_cover(wpos, mat3(INV_VIEW_MATRIX) * LIGHT);
		DIFFUSE_LIGHT += lc * lit;
	} else {
		// 几盏灯的圈叠在一块不越叠越白：取最亮的那盏
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, ndl, ATTENUATION, FRAGCOORD.xy, dot_px, roam() ? 0.55 : smoothstep(0.4, 1.4, -wpos.z)) * (in_room > 0.5 ? vec3(1.0) : lamp_reach(wpos)));
	}
	// 湿地上灯的倒影：竖着拉长的一条，硬边，横着断成几截（水面在动）。水洼里亮，光是湿的地面只有淡淡一层。
	// 走 SPECULAR_LIGHT：不乘底色，墨黑的水洼里照样映得出来
	if (puddle > 0.01 && !LIGHT_IS_DIRECTIONAL) {
		vec3 hv = normalize(LIGHT + VIEW);
		vec3 lp = hv - NORMAL * dot(hv, NORMAL);
		float wob = sin(wpos.z * 21.0 + TIME * 1.7) * 0.012 + sin(wpos.z * 47.0 - TIME * 2.3) * 0.007;
		float d = length(vec2((lp.x + wob) * 5.5, (lp.z + lp.y) * 0.62));
		float cut = step(-0.55, sin(wpos.z * 33.0 + sin(wpos.x * 3.0) * 1.4 + TIME * 0.9));
		vec3 c = lc / max(1.0, max(lc.r, max(lc.g, lc.b)));
		if (roam()) {      // 四面走：镜头会转，断口按离镜头多远排；边上散开，亮的是灯的颜色，不是一片白碴子
			float far = length(wpos.xz - INV_VIEW_MATRIX[3].xz);
			d = length(vec2((lp.x + sin(far * 9.0 + TIME * 1.7) * 0.016) * 5.0, (lp.z + lp.y) * 0.55));
			float gap = 0.45 + 0.55 * smoothstep(-0.7, 0.1, sin(far * 15.0 + sin(wpos.x * 2.3 + wpos.z * 1.9) * 1.6 + TIME * 0.9));
			float body = (1.0 - smoothstep(0.10, 0.34, d)) * 0.34 + (1.0 - smoothstep(0.05, 0.13, d)) * 0.26;
			SPECULAR_LIGHT += c * c * body * gap * smoothstep(0.0, 0.10, ATTENUATION) * smoothstep(0.30, 1.0, puddle + 0.08);
		} else
		SPECULAR_LIGHT += c * step(d, 0.30) * mix(cut, 1.0, step(d, 0.10)) * step(0.02, ATTENUATION) * smoothstep(0.30, 1.0, puddle + 0.08) * 0.9;
	}
}
