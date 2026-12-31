// 眼白。UV2 = 这只眼里的位置（x 往外眦，y 往上，半个眼裂是 1）：上头压着一道睫毛的影，两头偏粉。
#include "ink.gdshaderinc"
#include "backlight.gdshaderinc"
#include "anime_over.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform vec3 white = vec3(0.985, 0.970, 0.965);
uniform vec3 under = vec3(0.66, 0.60, 0.72);
uniform float drop = 0.30;
global uniform float g_night;

void fragment() {
	OWN_DEPTH
	float x = UV2.x;
	vec3 c = mix(white, vec3(0.95, 0.80, 0.78), smoothstep(0.55, 1.05, abs(x)) * 0.8);
	c *= mix(vec3(1.0), under, smoothstep(drop - 0.10, drop + 0.10, UV2.y + 0.22 * x * x));
	ALBEDO = skin_night(c, g_night * 0.4) * 0.94;
	EMISSION = own_glow(c * 0.05);
#ifdef OVER
	ALPHA = seen(NORMAL, VIEW) * FAINT;
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	vec3 key = LIGHT_COLOR / PI * (1.0 - back);
	if (!LIGHT_IS_DIRECTIONAL) {
		key = skin_lamp(key) * ATTENUATION;
	}
	DIFFUSE_LIGHT += key * 0.84;
}
