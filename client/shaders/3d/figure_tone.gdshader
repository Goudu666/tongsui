shader_type canvas_item;
// 量两个人身上三处（头、上身、大腿根）这会儿有多深，给 back_lens.gdshader 用。画在 3 × 2 个像素的小图上，一行一个人。
// 小图不清，每帧只盖上去一点（keep）：走路时手脚晃来晃去，取到的深浅跟着跳，背后就会一闪一闪；这样是慢慢跟上去。
uniform sampler2D soft : filter_linear;
uniform vec2 at[6];        // 六处在画面上的位置（0 到 1）
uniform float keep = 1.0;  // 这一帧盖上去几成（1 是当场换：换图、出图的时候）

void fragment() {
	int i = clamp(int(UV.x * 3.0), 0, 2) + 3 * clamp(int(UV.y * 2.0), 0, 1);
	vec3 c = textureLod(soft, at[i] + vec2(0.006, 0.0), 0.0).rgb + textureLod(soft, at[i] - vec2(0.006, 0.0), 0.0).rgb;
	COLOR = vec4(vec3(dot(c, vec3(0.30, 0.56, 0.14)) * 0.5), keep);
}
