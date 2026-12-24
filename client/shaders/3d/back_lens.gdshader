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

varying float tall;   // 这一点离人脚下多高（米）

void vertex() {
	tall = VERTEX.y;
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
	ALBEDO = mix(sum / (float(taps) + 0.8), big, gather * ease);
	ALPHA = on;
}
