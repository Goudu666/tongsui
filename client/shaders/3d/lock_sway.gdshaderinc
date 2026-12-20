// 长发与它的描边必须一起动。头部坐标单位为米，肩颈附近贴身，越往发梢摆幅越大。
uniform vec2 lock_sway = vec2(0.0);

vec3 swept_position(vec3 position) {
	float weight = smoothstep(0.073, 0.334, -position.y);
	position.xz += lock_sway * vec2(weight, weight * weight);
	return position;
}
