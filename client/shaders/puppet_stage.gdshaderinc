uniform float phase = 0.0;
varying vec2 paper_pos;

vec2 swing(vec2 p, vec2 hinge, float a) {
	float s = sin(a);
	float c = cos(a);
	return hinge + mat2(vec2(c, s), vec2(-s, c)) * (p - hinge);
}

// 每四米分给一个关节，符号区分左右腿。2D、3D 用同一套纸样、铆钉、时间表。
vec2 pose(vec2 p, vec2 data, float time) {
	int part = int(data.x * 0.25);
	vec2 pivot = vec2(mod(data.x, 4.0) - 0.5, abs(data.y) - 1.0);
	float side = sign(data.y);
	float t = phase * (TAU / 4.0);
	float step_angle = sin(t * 6.0);
	float hop = abs(step_angle);
	if (part == 9) {
		// 灯下的绸带，越靠下摆得越开。
		float drop = pivot.y - p.y;
		p.x += drop * (0.14 + 0.17 * sin(3.5 * time + side - 6.0 * drop));
	} else if (part >= 5) {
		// 摇鼓，倒着走，走回来。脖子和尾巴错半拍。
		if (part == 6) p = swing(p, pivot, side * (0.27 * step_angle + 0.14));
		if (part == 7) p = swing(p, pivot, -0.18 + 0.27 * sin(4.0 * t + 1.2));
		if (part == 8) p = swing(p, pivot, 0.14 * sin(6.0 * t - 0.6) - 0.04);
		p += vec2(0.125 * cos(t), 0.046 * hop);
	} else if (part >= 2) {
		if (part == 3) p = swing(p, pivot, side * (0.33 * step_angle + 0.1));
		if (part == 4) p = swing(p, pivot, 0.29 * sin(4.0 * t) - 0.12);
		p += vec2(0.052 * cos(t), 0.028 * hop);
	}
	return p;
}

vec3 print_paper(vec2 pos, vec3 dye, float data, float illumination, float time) {
	// 旧床单的棉纹和褶子，天暗的时候从正中透出灯光，四角留着茶色。
	vec2 p = pos - vec2(1.5, 0.8);
	vec2 uv = p * vec2(0.6, 0.97);
	float rim = smoothstep(0.03, 1.38, dot(uv, uv));
	float flutter = 0.018 * sin(6.1 * time) + 0.014 * sin(11.3 * time);
	float folds = 0.022 * sin(p.x * 31.0 + p.y * 1.4) + 0.011 * sin(p.x * 78.0);
	float fibre = fract(sin(dot(floor(p * 116.0), vec2(12.9898, 78.233))) * 43758.5453);
	float light = 1.0 + folds + 0.047 * (fibre - 0.5) + flutter * illumination;
	vec3 sheet = mix(vec3(1.0, 0.93, 0.76), vec3(0.72, 0.48, 0.30), rim);
	vec3 lamp = mix(vec3(1.45, 0.94, 0.45), vec3(0.87, 0.37, 0.12), rim);
	vec3 ink = dye * (1.0 - 0.12 * rim);
	return light * (data < 4.0 ? mix(sheet, lamp, illumination) : ink);
}
