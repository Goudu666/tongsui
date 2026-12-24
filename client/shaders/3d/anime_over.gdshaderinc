// 「眼透」：刘海盖住眼睛，也照样看得见眉眼。再画一遍，深度往镜头挪一截，只露几成（OVER 那一份）；脸转过去了就淡掉，别从鼻梁里透出来。
#ifdef OVER
uniform float through = 0.62;
const float AHEAD = 0.065;                    // 刘海离眼睛最多这么远（米）

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec4 f = PROJECTION_MATRIX * (v + vec4(0.0, 0.0, AHEAD, 0.0));
	c.z = f.z / f.w * c.w;
	POSITION = c;
}

float seen(vec3 n, vec3 view) {
	return through * smoothstep(0.10, 0.34, abs(dot(normalize(n), view)));
}
#endif
