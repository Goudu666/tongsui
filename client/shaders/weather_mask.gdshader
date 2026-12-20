shader_type canvas_item;
// 雨雪柳絮的粒子：落进「敞着前脸的屋里」（学校教室剖面、车棚）那几块就不画。
// rects 是世界坐标（像素）里的框 x0, y0, x1, y1；n 用了几个。
uniform int n = 0;
uniform vec4 canopy = vec4(0.0); // 伞顶 x, y、半径、脚下地面（像素）
uniform vec4 rects[8];
varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if (canopy.z > 0.0 && wpos.y <= canopy.w) {
		float side = (wpos.x - canopy.x) / canopy.z;
		if (abs(side) < 1.0 && wpos.y > canopy.y + 44.0 * side * side) {
			discard;
		}
	}
	for (int i = 0; i < 8; i++) {
		if (i >= n) {
			break;
		}
		vec4 r = rects[i];
		if (wpos.x > r.x && wpos.x < r.z && wpos.y > r.y && wpos.y < r.w) {
			discard;
		}
	}
}
