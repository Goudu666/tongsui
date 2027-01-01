shader_type spatial;
// 公园的湖面：薄薄一层，底下是倒着搭的岸（town_mirror.gdshader），平着看倒影清楚，低头看是深绿的水。
// 冬天冻上：一张灰白的冰，几道裂纹、几圈冰刀印。颜色由 town_lake.gd 跟着天色倒进来。
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform vec3 sky_hor : source_color = vec3(0.84, 0.93, 0.99);
uniform vec3 sky_mid : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 disc_col : source_color = vec3(0.96, 0.94, 0.90);
uniform vec3 sun_dir = vec3(0.0, 0.5, 1.0);
uniform vec3 deep : source_color = vec3(0.16, 0.36, 0.34);
uniform float ice = 0.0;
global uniform float g_night;

varying vec3 wpos;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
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
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec2 fwd = normalize(v.xz + vec2(1e-4));
	vec2 p = vec2(dot(wpos.xz, vec2(-fwd.y, fwd.x)), dot(wpos.xz, fwd));
	float t = TIME;
	float down = clamp(-v.y, 0.0, 1.0);
	float n = noise(vec2(p.x * 0.5 + t * 0.10, p.y * 1.9 + t * 0.30)) * 0.6 + noise(vec2(p.x * 1.5 - t * 0.14, p.y * 5.0 + t * 0.5)) * 0.4;
	float shore = UV.y;                       // 0 贴着岸，1 离岸一米往里
	vec3 c = deep;
	float a = mix(0.20, 0.82, smoothstep(0.10, 0.62, down));
	// 一道一道横着的水纹：暗的把倒影切断，亮的映着天
	float dark = step(0.60, n);
	float lit = step(n, 0.33);
	a = mix(a, min(a + 0.34, 0.92), dark);
	c = mix(c, mix(sky_hor, sky_mid, 0.35), lit * 0.85);
	a = mix(a, max(a, 0.52), lit);
	// 贴着岸一道深的，再往里一圈碎白
	float edge = shore + (noise(vec2(wpos.x * 3.0 + t * 0.2, wpos.z * 3.0)) - 0.5) * 0.30;
	c = mix(c, deep * 0.62, 1.0 - step(0.30, edge));
	a = max(a, 0.66 * (1.0 - step(0.30, edge)));
	float foam = step(0.34, edge) * (1.0 - step(0.42, edge));
	c = mix(c, sky_hor, foam * 0.8);
	a = max(a, foam * 0.62);
	// 碎金子
	vec3 h = normalize(sun_dir) - v;
	vec2 off = h.xz / max(h.y, 0.02);
	vec2 sd = normalize(sun_dir.xz + vec2(1e-4));
	float along = dot(off, sd);
	float across = length(off - sd * along);
	float path = exp(-across * across * 46.0) * exp(-along * along * 2.4);
	float spark = step(1.0 - path * 0.72, noise(vec2(p.x * 3.4 + t * 0.6, p.y * 9.0 - t * 1.2)));
	c = mix(c, disc_col, spark);
	a = max(a, spark);
	// 冰
	if (ice > 0.5) {
		float patch_ = noise(wpos.xz * 0.35) * 0.65 + noise(wpos.xz * 1.3) * 0.35;
		vec3 base = mix(mix(deep, sky_mid, 0.55), sky_hor, 0.55);
		vec3 f = mix(base, mix(sky_hor, vec3(1.0), 0.45) * mix(1.0, 0.42, g_night), step(0.52, patch_));
		vec2 w = wpos.xz + vec2(noise(wpos.xz * 0.7), noise(wpos.zx * 0.7 + 9.0)) * 2.2;
		float crack = min(abs(fract(w.x * 0.17 + w.y * 0.05) - 0.5), abs(fract(w.y * 0.13 - w.x * 0.08) - 0.5));
		f = mix(f, mix(sky_hor, vec3(1.0), 0.3) * mix(1.0, 0.5, g_night), 0.8 * (1.0 - step(0.0045, crack)));
		float ring = length(wpos.xz - vec2(-101.5, 43.5));      // 滑冰的人一圈一圈绕出来的印子
		float groove = abs(fract(ring * 1.7 + noise(wpos.xz * 0.5) * 0.9) - 0.5);
		f = mix(f, mix(base, vec3(1.0), 0.45) * mix(1.0, 0.5, g_night), 0.55 * (1.0 - step(0.045, groove)) * step(2.6, ring) * (1.0 - step(7.4, ring)));
		c = f;
		a = mix(0.97, 0.84, (1.0 - smoothstep(0.05, 0.25, down)) * step(patch_, 0.52));
	}
	ALBEDO = c;
	ALPHA = a;
}
