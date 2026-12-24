// 「眼透」：刘海盖住眼睛，也照样看得见眉眼。再画一遍，深度往镜头挪一截，只露几成（OVER 那一份）；脸转过去了就淡掉，别从鼻梁里透出来。
#ifdef OVER
// 眼白、虹膜只在「最前头是头发」的地方透：头发记 7，皮肤、眼白、衣服记 1，谁在最前头谁最后写上，不管先画哪个。
// 不能反过来让眼白在头发之前记号：不透明的东西由近到远画，render_priority 管不着，头发一挡，号就记不上。
uniform float through = 0.62;
uniform float shut : hint_range(0.0, 1.0) = 0.0;   // 眼睛闭上几分（muscles3d.gd 每帧喂）：闭着就不透，免得从头发底下睁着一只
const float AHEAD = 0.065;                    // 刘海离眼睛最多这么远（米）

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	vec4 f = PROJECTION_MATRIX * (v + vec4(0.0, 0.0, AHEAD, 0.0));
	c.z = f.z / f.w * c.w;
	POSITION = c;
}

float seen(vec3 n, vec3 view) {
	return through * (1.0 - smoothstep(0.12, 0.45, shut)) * smoothstep(0.10, 0.34, abs(dot(normalize(n), view)));
}
#endif
