shader_type spatial;
// 人身后的一层镜头（浅景深）：立在人后头半米多的一大片板，读画面上已经画好的后景，虚一点、碎的明暗往大块里收，再画回去。
// 人在板前头，深度挡着，一个像素也碰不到人。引擎读画面只读得到不透明的料：半透明的描边排在它前头画，
// 身后的那些就被盖掉了，人这一层的留着，人有线、后景没线，本来就是动画片的画法。招牌上的字在它后头画，照旧清楚。
// GL Compatibility 读画面没有多级缩图，大块的明暗拿上一帧的四分之一糊图（soft）。
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D soft : repeat_disable, filter_linear;
uniform float px = 0.0;       // 虚的圆半径，几个像素（按 1080 高算）。镜头越近越虚，和真镜头一样（stage3d._sync_back）
uniform float on = 1.0;       // 开几成：看风景的时候慢慢收到 0，后景和它的描边一起回来
uniform float gather = 0.0;   // 碎的明暗往大块里收几成
uniform int taps = 10;        // 绕一圈取几个点：手机上少取几个

uniform sampler2D tones : repeat_disable, filter_nearest, hint_default_white;
uniform vec4 who[2];          // 两个人各一团：xyz 胸口在哪（世界坐标，米），w 这一团多大（0 是没有这个人）
uniform float apart = 0.0;    // 背后让开多少

const vec3 LUMA = vec3(0.30, 0.56, 0.14);
varying flat vec3 tone_a;   // 头一个人的头、上身、腿各有多深（figure_tone.gdshader 量的）
varying flat vec3 tone_b;
varying vec2 at;      // 板上这一点（世界坐标，米）
varying float tall;   // 这一点离人脚下多高（米）

// 背后该往哪边让、让多少：深衣服提亮，浅衣服压暗，一截一截之间是慢慢换的
float aside(vec4 w, vec3 t, vec2 p) {
	if (w.w <= 0.0) return 0.0;
	vec2 d = (p - w.xy) / w.w;
	float f = d.y > 0.0 ? mix(t.y, t.x, smoothstep(0.0, 0.8, d.y)) : mix(t.z, t.y, smoothstep(-0.95, 0.0, d.y));
	return exp(-dot(d, d) * 1.2) * (1.0 - 2.0 * smoothstep(0.30, 0.62, f)) * apart;
}

void vertex() {
	tall = VERTEX.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
	for (int i = 0; i < 3; i++) {
		tone_a[i] = textureLod(tones, vec2((float(i) + 0.5) / 3.0, 0.25), 0.0).r;
		tone_b[i] = textureLod(tones, vec2((float(i) + 0.5) / 3.0, 0.75), 0.0).r;
	}
}

void fragment() {
	float ease = smoothstep(0.0, 0.30, tall);   // 地面从人脚后头开始慢慢虚，不留一道切口
	vec2 k = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	vec3 sum = textureLod(scr, SCREEN_UV, 0.0).rgb * 0.8;
	for (int i = 0; i < taps; i++) {
		float a = float(i) * 2.39996;
		sum += textureLod(scr, SCREEN_UV + vec2(cos(a), sin(a)) * k * (px * ease / 1080.0) * sqrt((float(i) + 0.7) / float(taps)), 0.0).rgb;
	}
	vec3 big = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float a = float(i) * 1.5708 + 0.7;
		big += texture(soft, SCREEN_UV + vec2(cos(a), sin(a)) * k * 0.008).rgb * 0.25;
	}
	vec3 c = mix(sum / (float(taps) + 0.8), big, gather * ease);
	// 人的边认不出来，多半是衣服和背后都是中间调：照这个人衣服的深浅，把背后这一团往反的方向让一让
	float a = aside(who[0], tone_a, at);
	float b = aside(who[1], tone_b, at);
	float move = (a * abs(a) + b * abs(b)) / max(abs(a) + abs(b), 0.001);   // 两个人一深一浅，各管各的那一团，当中慢慢换；本来就亮的不再提，不然雪地发白
	move *= smoothstep(0.0, 0.14, tall);   // 贴着地的那一截不动，不然地上一道横线，像蒙了雾
	float l = dot(c, LUMA);
	float up = (1.0 - l) * move * smoothstep(0.0, 0.25, l) * (1.0 - 0.8 * smoothstep(0.45, 0.80, l));
	// 提亮多半是按比例提（颜色还在），只掺一点白：全掺白就成了一层雾
	c = move > 0.0 ? mix(c * (1.0 + up / max(l, 0.05)), c + up, 0.35) : c * (1.0 + move * 1.6);
	ALBEDO = c;
	ALPHA = on;
}
