shader_type spatial;
// 湖里的倒影：把岸上的树、亭子、栏杆照水面翻过来另搭一份粗的（town_lake.gd 的 _mirror），隔着一层水看。一整份画一次。
// UV.x：0 照顶点色，1 树叶（颜色跟季节），2 天，3 灯（立着的一道光）。法线写的是没翻以前的，太阳从上头照下来才对
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

uniform vec3 sky_hor : source_color = vec3(0.84, 0.93, 0.99);
uniform vec3 sky_mid : source_color = vec3(0.42, 0.68, 0.95);
uniform vec3 sky_top : source_color = vec3(0.16, 0.42, 0.86);
uniform vec3 disc_col : source_color = vec3(0.96, 0.94, 0.90);
uniform vec3 shade : source_color = vec3(0.55, 0.60, 0.72);
uniform vec3 sun_dir = vec3(0.0, 0.5, 1.0);
uniform vec3 leaf_a[8] : source_color;
uniform vec3 leaf_b[8] : source_color;
uniform float lamps = 0.0;
uniform float bare = 0.0;
global uniform float g_night;

varying vec3 wpos;
varying vec3 nn;

void vertex() {
	vec3 w = VERTEX;
	nn = NORMAL;
	if (UV.x > 2.5) {
		vec3 to = normalize(vec3(w.x - CAMERA_POSITION_WORLD.x, 0.0, w.z - CAMERA_POSITION_WORLD.z));
		w += vec3(-to.z, 0.0, to.x) * UV2.x * step(0.3, lamps);
		w.y += UV2.y;
	} else if (UV.x < 1.5) {
		float d = clamp(-w.y * 0.35, 0.0, 1.0);      // 离水面越深晃得越开
		w.x += sin(w.y * 5.0 + TIME * 1.4 + w.z * 0.6) * 0.07 * d;
		w.z += sin(w.y * 4.0 - TIME * 1.1 + w.x * 0.6) * 0.07 * d;
		if (UV.x > 0.5 && bare > 0.5) {
			w = vec3(0.0, 1e5, 0.0);
		}
	}
	VERTEX = w;
	wpos = w;
}

void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float up = clamp(-v.y, 0.0, 1.0);
	vec3 sky = mix(sky_hor, sky_mid, smoothstep(0.02, 0.28, up));
	sky = mix(sky, sky_top, smoothstep(0.28, 0.80, up));
	vec3 c = sky;
	if (UV.x < 1.5) {
		vec3 base = COLOR.rgb;
		float lit = step(0.12, dot(normalize(nn), normalize(sun_dir)));
		if (UV.x > 0.5) {
			int k = int(COLOR.r * 255.0 + 0.5);
			base = mix(leaf_a[k], leaf_b[k], lit * 0.8);
		}
		vec3 sunny = mix(vec3(1.0), disc_col, 0.5);
		c = base * mix(mix(shade, vec3(1.0), 0.25), sunny, lit) * mix(1.0, 0.42, g_night);
		c = mix(c, sky, 0.14);
	} else if (UV.x > 2.5) {
		if (abs(UV.y) > 0.5 + 0.5 * sin(wpos.y * 22.0 + TIME * 3.0) || lamps < 0.3) {
			discard;
		}
		c = COLOR.rgb;
	}
	ALBEDO = c;
}
