shader_type spatial;
// 海河 / 公园湖 / 大海的水（river3d、park3d、seaside3d）：
// 去掉容易产生斜向硬条纹锯齿的尖锐定向正弦波，换成按距离衰减的多层有机波纹（无 sin 哈希，保持移动端精度安全）；
// 新增水面星芒高光（きらきら）：白天清澈银金碎光、黄昏暖金玫瑰、夜晚化作柔和路灯倒影波光；
// 完整保留冰面裂纹、雨滴涟漪、对岸柔影与 Fresnel 天色反射。
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

global uniform float g_night;
global uniform float g_snow;
global uniform float g_wet;

uniform vec3 deep : source_color = vec3(0.025, 0.19, 0.23);   // 近处往下看：深绿褐
uniform vec3 murk : source_color = vec3(0.035, 0.29, 0.31);      // 浑一点的地方
uniform vec3 sky_hor : source_color = vec3(0.78, 0.84, 0.9);   // 天边色（stage3d 的天，每帧更新）
uniform vec3 sky_top : source_color = vec3(0.32, 0.52, 0.82);  // 天顶色
uniform vec3 bank_col : source_color = vec3(0.16, 0.17, 0.16); // 对岸楼群、树的倒影
uniform float far_z = -62.0;    // 对岸河堤在哪
uniform float refl = 0.95;      // 天光倒影多亮
// 新增可选参数（默认值保持 river3d.gd 零改动兼容）
uniform vec3 sun_dir = vec3(0.3, 0.5, -0.8);
uniform vec3 glint_col : source_color = vec3(1.0, 0.94, 0.78);
uniform float sparkle_k = 1.0;

varying vec3 wpos;

// 不用 sin 的哈希：大坐标在手机 GPU 上精度安全，远处水纹不成块
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 to_cam = cam - wpos;
	float dist = length(to_cam);
	vec3 V = to_cam / max(dist, 0.0001);
	float t = TIME;

	// 按距离衰减，彻底杜绝远景斜向硬条纹锯齿
	float att_far = 1.0 / (1.0 + dist * 0.036);
	float att_mid = 1.0 / (1.0 + dist * 0.072);
	float att_near = 1.0 / (1.0 + dist * 0.15);

	// 多层旋转有机波纹（无尖锐定向正弦波），整体沿 +X 缓缓流动
	vec2 p = wpos.xz * vec2(0.58, 1.0) + vec2(-t * 0.18, 0.0);
	mat2 r1 = mat2(vec2(0.866, -0.500), vec2(0.500, 0.866));
	vec2 p1 = (r1 * p) * vec2(0.42, 0.72) + vec2(t * 0.08, -t * 0.05);
	float n1 = noise(p1);
	vec2 g = vec2(noise(p1 + vec2(0.12, 0.0)) - n1, noise(p1 + vec2(0.0, 0.12)) - n1) * 1.35 * att_far;

	mat2 r2 = mat2(vec2(0.766, 0.643), vec2(-0.643, 0.766));
	vec2 p2 = (r2 * (wpos.xz + vec2(-t * 0.24, t * 0.04))) * vec2(0.82, 1.50);
	float n2 = noise(p2);
	g += vec2(noise(p2 + vec2(0.10, 0.0)) - n2, noise(p2 + vec2(0.0, 0.10)) - n2) * 1.15 * att_mid;

	// 近处横向细涟漪（日漫水面柔波质感）
	vec2 p3 = wpos.xz * vec2(1.35, 3.4) + vec2(-t * 0.34, t * 0.15);
	float n3 = noise(p3);
	g += vec2(noise(p3 + vec2(0.08, 0.0)) - n3, noise(p3 + vec2(0.0, 0.08)) - n3) * 0.95 * att_near;

	// 下雨：细碎水花 + 扩展雨滴涟漪环（不下雨不算，省手机性能）
	if (g_wet > 0.0) {
		vec2 r = wpos.xz * 6.5 + vec2(t * 1.4, -t * 1.0);
		float rn = noise(r);
		g += vec2(noise(r + vec2(0.12, 0.0)) - rn, noise(r + vec2(0.0, 0.12)) - rn) * 1.8 * g_wet * att_near;
		vec2 rc = floor(wpos.xz * 1.8);
		vec2 rf = fract(wpos.xz * 1.8) - 0.5;
		float rh = hash(rc);
		float rt = fract(t * 0.85 + rh);
		float ring = exp(-abs(length(rf) - rt * 0.42) * 40.0) * (1.0 - rt);
		vec2 rdir = length(rf) > 0.001 ? normalize(rf) : vec2(0.0, 1.0);
		g += rdir * ring * 0.18 * g_wet * att_near;
	}

	float ice = smoothstep(0.25, 0.33, g_snow);
	g *= 1.0 - ice * 0.92;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));

	float ndv = clamp(dot(n, V), 0.0, 1.0);
	float fres = 0.07 + 0.93 * pow(max(1.0 - ndv, 0.0001), 3.8);
	vec3 R = reflect(-V, n);
	vec3 sky = mix(sky_hor, sky_top, clamp(R.y * 2.1, 0.0, 1.0));

	// 对岸的倒影：贴着对岸一溜柔暗，边上被波纹揉碎
	float wob = (noise(vec2(wpos.x * 0.55, wpos.z * 2.2 + t * 0.35)) - 0.5) * 4.2;
	float bank = 1.0 - smoothstep(far_z + 1.5, far_z + 13.0, wpos.z + wob);
	sky = mix(sky, bank_col * (1.0 - 0.55 * g_night), bank * 0.78);

	// 水本身：近处深邃、有一块块柔和浊色变化
	float m = noise(wpos.xz * 0.12 + vec2(t * 0.02, 0.0));
	vec3 body = mix(deep, murk, smoothstep(0.35, 0.9, m) * 0.58);

	// 水面星芒高光（きらきら）：横向细碎银金光斑，随天色自适配黄昏玫瑰与夜晚灯影
	float warm_sky = clamp((sky_hor.r - sky_hor.b) * 1.8, 0.0, 1.0);
	vec3 auto_glint = mix(vec3(1.0, 0.97, 0.90), vec3(1.0, 0.76, 0.52), warm_sky);
	auto_glint = mix(auto_glint, vec3(1.0, 0.84, 0.62), g_night);
	vec3 gcol = mix(auto_glint, glint_col, 0.30);

	vec3 sd = length(sun_dir) > 0.001 ? normalize(sun_dir) : vec3(0.3, 0.5, -0.8);
	float facing_sun = max(dot(R, sd), 0.0);
	float sun_band = pow(max(facing_sun, 0.0001), 16.0) * 0.42 + pow(max(facing_sun, 0.0001), 170.0) * 1.25;
	vec2 sp1 = wpos.xz * vec2(1.15, 5.2) + vec2(-t * 0.52, t * 0.24);
	vec2 sp2 = wpos.xz * vec2(2.3, 9.4) + vec2(-t * 0.32, -t * 0.40);
	float s_mix = noise(sp1) * 0.60 + noise(sp2) * 0.46;
	float twinkle = smoothstep(0.70, 0.94, s_mix);
	float kirakira = smoothstep(0.78, 0.96, s_mix) * fres * 0.30 * att_far;
	float glint_vis = (1.0 - g_wet * 0.65) * mix(1.0, 0.38, g_night) * (1.0 - ice * 0.92) * sparkle_k;
	vec3 sparkles = gcol * (sun_band * (0.042 + twinkle * 1.06) + kirakira) * glint_vis * (0.45 + 0.55 * att_far);

	// 冰：灰白、有一道道裂纹；下雪了盖白（没结冰不算）
	vec3 icec = vec3(0.0);
	if (ice > 0.0) {
		vec2 ip = wpos.xz * 0.45;
		float c1 = abs(noise(ip) - 0.5);
		float c2 = abs(noise(ip * 2.3 + 7.0) - 0.5);
		float crack = 1.0 - smoothstep(0.0, 0.025, min(c1, c2 * 1.4));
		icec = mix(vec3(0.42, 0.5, 0.55), vec3(0.6, 0.66, 0.7), noise(wpos.xz * 0.3));
		icec = mix(icec, icec * 0.72, crack * 0.8);
		icec = mix(icec, vec3(0.86, 0.88, 0.92), smoothstep(0.6, 1.0, g_snow) * smoothstep(0.3, 0.7, noise(wpos.xz * 0.8)));
	}

	ALBEDO = mix(body * (1.0 - fres), icec, ice);
	float fleck = smoothstep(0.068, 0.086, g.y) * (1.0 - smoothstep(32.0, 60.0, dist));
	EMISSION = sky * fres * refl * (1.0 - ice * 0.7) + sparkles
		+ sky_hor * fleck * (1.0 - ice) * (1.0 - g_night) * 0.52;
	ROUGHNESS = mix(0.08, 0.55, ice);
	SPECULAR = mix(0.38, 0.2, ice);
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
