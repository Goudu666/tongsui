shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 「显影」第 1 遍：横着模糊。XDoG 要两个尺度的高斯模糊（σ 和 kσ），高斯可分离，横一遍竖一遍，
// 每个像素 17 + 17 次采样（原型是一遍 162 次，手机上取景器跑不动）。
// 两个模糊值差得很小，8 位存不下（相减以后全是台阶），各拆成 16 位塞进两个通道：rg = G_σ，ba = G_kσ。
// 所以这一遍和下一遍都要「最近点」采样，SubViewport 要透明底（alpha 也拿来存数）。

uniform float sigma = 1.3;
uniform float k = 1.6;
// 色阶：取景器每半秒量一次画面的明暗（develop.gd 的 _meter），暗的照片、逆光的照片印出来才不会一片黑
uniform float lo = 0.0;
uniform float hi = 1.0;
uniform float gamma = 1.0;

const int R = 8;

float tone(float l) {
	return pow(clamp((l - lo) / max(0.001, hi - lo), 0.0, 1.0), gamma);
}

vec2 pack(float v) {
	float x = clamp(v, 0.0, 1.0) * 65535.0;
	float h = floor(x / 256.0);
	return vec2(h, x - h * 256.0) / 255.0;
}

void fragment() {
	float a = 0.0;
	float b = 0.0;
	float wa = 0.0;
	float wb = 0.0;
	float s2 = sigma * k;
	for (int i = -R; i <= R; i++) {
		float d = float(i);
		float l = tone(texture(TEXTURE, UV + vec2(d * TEXTURE_PIXEL_SIZE.x, 0.0)).r);
		float w1 = exp(-d * d / (2.0 * sigma * sigma));
		float w2 = exp(-d * d / (2.0 * s2 * s2));
		a += l * w1;
		wa += w1;
		b += l * w2;
		wb += w2;
	}
	COLOR = vec4(pack(a / wa), pack(b / wb));
}
