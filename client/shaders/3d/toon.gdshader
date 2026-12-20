shader_type spatial;
// 日漫风的人：赛璐璐明暗（亮面、暗面两块颜色，交界软一点或硬一点看风格），暗面偏暖偏紫（不是变灰），
// 亮面边上一道轮廓光；头发多一圈「天使环」高光。布：可选横条纹、细织纹；纸感（水彩那一版）。
// 风格参数（soft、shade_tint、rim、paper……）由 figure3d.gd 按选的那一版统一设。
// 手办的味道：亮面里也有软渐变、皮肤交界透一点暖红、布在掠射角有一层绒光、关节领口的窝压暗（网格顶点色）。
render_mode cull_disabled, diffuse_lambert;

uniform vec3 base : source_color = vec3(0.9);
uniform vec3 shade_tint : source_color = vec3(0.72, 0.62, 0.72); // 暗面 = 底色 × 这个
uniform float band = 0.05;        // 明暗交界在哪（N·L）
uniform float soft = 0.05;        // 交界多软
uniform float shade_floor = 1.0;  // 暗面亮度（乘在 shade_tint 上）
uniform float lit_k = 0.36;      // 亮面多亮（赛璐璐整块亮，比朗伯平均亮，压一点）
uniform float rim = 0.35;         // 轮廓光
uniform vec3 rim_col : source_color = vec3(1.0, 0.96, 0.9);
uniform float stripes = 0.0;
uniform vec3 stripe_col : source_color = vec3(0.2, 0.5, 0.45);
uniform float stripe_pitch = 0.045;
uniform float weave = 0.02;
uniform float paper = 0.0;        // 水彩：纸纹、颜色晕开一点
uniform float hair = 0.0;         // 1 = 头发：天使环
uniform vec3 head_c = vec3(0.0);  // 头发：头心（物体空间）
uniform float ring_lat = 0.78;    // 天使环在头顶往下多少（纬度，弧度）
uniform float ring_w = 0.09;
uniform float ring_amt = 0.22;
uniform float sat = 1.0;
uniform vec2 zip = vec2(0.0);  // 校服拉链顶端和领口高度
uniform float panel = 0.0;        // 敞开的外套：前襟中间露出里面那件（panel_col），襟边一道线
uniform vec3 panel_col : source_color = vec3(0.95);
uniform float panel_w = 0.04;
uniform vec2 yoke = vec2(0.0);
uniform vec3 piping : source_color = vec3(0.0);
uniform float side = 0.0;         // 运动服：袖子、裤腿两侧的竖条
uniform vec3 side_col : source_color = vec3(0.95);
uniform float skin_k = 0.0;       // 皮肤：交界一道暖红（透光），暗面暖
uniform float sheen = 0.35;       // 布：掠射角一层软绒光（手办的哑光布）
uniform float crease = 0.7;       // 网格顶点色压暗多少（关节、领口、裙褶的窝）
uniform float grad = 0.2;         // 亮面里头也有一点渐变（正对光最亮，往交界慢慢暗）：手办上色的感觉
uniform float hem = 0.0;          // 下摆 / 袖口一道深一点的边（物体空间 y 低于 hem_y）
uniform float hem_y = -10.0;
uniform float vcol = 0.0;         // 远处街坊的低模（figure3d 的 set_lite）：各部件并成一张蒙皮网格，底色在 UV、UV2.x，下摆压暗在 UV2.y

varying vec3 obj;
varying vec3 objn;
varying vec3 vbase;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	obj = VERTEX;
	objn = NORMAL;
	vbase = vec3(UV, UV2.x) * UV2.y;
}

void fragment() {
	vec3 c = vcol > 0.5 ? vbase : base;
	if (stripes > 0.5) {
		float y = obj.y / stripe_pitch;
		float aa = fwidth(y) * 0.8;
		float b = smoothstep(0.5 - aa, 0.5 + aa, abs(fract(y) - 0.5) * 2.0);
		c = mix(c, stripe_col, 1.0 - b);
	}
	// 校服的肩片从后背绕到前胸，两条压线跟着同一道弧，不让领子和衣片穿插。
	if (yoke.x > 0.0) {
		float seam = obj.y - yoke.x - yoke.x * 0.30 * pow(min(abs(obj.x) / yoke.y, 1.0), 1.46);
		float aa = max(fwidth(seam), 0.0004);
		c = mix(c, side_col, smoothstep(-aa, aa, seam));
		c = mix(c, piping, 1.0 - smoothstep(0.006 - aa, 0.006 + aa, abs(seam)));
		c *= 1.0 - 0.24 * (1.0 - smoothstep(0.0006, 0.0006 + aa, abs(seam - 0.012)));
	}
	if (panel > 0.5 && obj.z > 0.0) {
		float wv = panel_w * (1.0 + 0.25 * (1.0 - smoothstep(-0.1, 0.1, obj.y)));
		if (zip.y > 0.0) {
			wv += 0.049 * smoothstep(zip.x, zip.y, obj.y);
		}
		float aa2 = max(fwidth(obj.x) * 1.2, 0.0001);
		float inner = 1.0 - smoothstep(wv - aa2, wv + aa2, abs(obj.x));
		float edge = 1.0 - smoothstep(0.0, aa2 * 1.5, abs(abs(obj.x) - wv) - 0.002);
		c = mix(c, panel_col, inner);
		c = mix(c, c * 0.55, edge * 0.8);
		if (zip.y > 0.0 && obj.y < zip.x) {
			float teeth = (obj.y + 0.002 * sign(obj.x)) * 990.0;
			float detail = 1.0 - smoothstep(1.5, 4.0, fwidth(teeth));
			c *= 1.0 - inner * (0.34 + 0.24 * cos(teeth) * detail);
		}
	}
	if (side > 0.5) {
		float a = abs(abs(atan(obj.x, obj.z)) - 1.5708);
		float aa3 = fwidth(a) * 1.2;
		c = mix(c, side_col, 1.0 - smoothstep(0.16 - aa3, 0.16 + aa3, a));
	}
	if (yoke.x < 0.0) {
		float edge = max(fwidth(obj.y), 0.0005);
		c = mix(c, side_col, smoothstep(yoke.x - edge, yoke.x + edge, obj.y));
		c = mix(c, piping, (1.0 - smoothstep(0.005, 0.005 + edge, abs(obj.y - yoke.x))) * 0.93);
	}
	if (hem > 0.5) {
		float aa4 = fwidth(obj.y) * 1.5;
		float hb = 1.0 - smoothstep(hem_y - aa4, hem_y + aa4, obj.y);
		c = mix(c, c * 0.84, hb);
		// 下摆上沿一道细缝线
		c *= 1.0 - 0.18 * (1.0 - smoothstep(0.0, aa4 * 1.2, abs(obj.y - hem_y - 0.006)));
	}
	// 斜纹棉布，丝线恰好到像素宽就收起来，防止角色走动时闪。织纹以衣片为坐标。
	if (weave > 0.0) {
		vec2 uv = vec2(obj.x + obj.z * 0.67, obj.y);
		vec2 w = vec2(uv.x + uv.y * 0.57, uv.y - uv.x * 0.18) * 1370.0;
		float detail = 1.0 - smoothstep(1.4, 4.9, length(fwidth(w)));
		float twill = 0.42 * cos(w.x) + 0.58 * cos(w.y) * sin(w.x * 0.5);
		c *= 1.0 + weave * (twill * detail + 0.58 * (noise(uv * 96.0) - 0.5));
	}
	// 顶点色是「窝」：关节、领口底下、裙褶里压暗一点（没有 SSAO，手办上色时这些地方都会扫一层暗）
	if (hair < 0.5) {
		c *= mix(1.0, COLOR.r, crease);
	}
	if (paper > 0.0) {
		vec2 q = obj.xy * 60.0 + obj.zx * 37.0;
		c *= 1.0 + (noise(q * 2.5) - 0.5) * 0.08 * paper + (noise(q * 0.13) - 0.5) * 0.22 * paper;
	}
	if (hair > 0.5) {
		// 头发：根上深、梢上浅一点（发丝透光），发束里头那面暗（有厚度）
		vec3 d = normalize(obj - head_c);
		float lat = acos(clamp(d.y, -1.0, 1.0));
		c *= mix(0.86, 1.2, smoothstep(0.8, 2.3, lat));
		if (!FRONT_FACING) {
			c *= 0.5;
		}
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.3, 0.7, ATTENUATION);
	float lit = smoothstep(band - soft, band + soft, ndl) * sh;
	vec3 lc = LIGHT_COLOR / PI;
	// 偏暖薰衣草紫的手涂赛璐璐暗面；点光只照亮面
	vec3 cloth_tint = mix(shade_tint, shade_tint * vec3(1.03, 0.94, 1.08), 0.36 * (1.0 - skin_k) * (1.0 - hair));
	vec3 dark = LIGHT_IS_DIRECTIONAL ? cloth_tint * shade_floor * 0.57 * lit_k : vec3(0.0);
	dark *= mix(0.68, 1.0, smoothstep(-0.55, 0.25, dot(LIGHT, VIEW)));
	// 亮面手涂柔和渐变（去掉光滑塑料筒感）
	float g = 1.0 - grad * 0.85 + grad * 1.05 * smoothstep(band, 0.94, ndl);
	// 交界内侧一道极轻的核心暗带（日漫水粉手绘层次）
	float ct = (ndl - (band - soft * 0.65)) / (soft * 1.2 + 0.16);
	float core = exp(-ct * ct) * (1.0 - lit) * (LIGHT_IS_DIRECTIONAL ? 0.1 : 0.0);
	vec3 lit_rgb = mix(dark * (1.0 - core), vec3(lit_k * g), lit);
	DIFFUSE_LIGHT += lc * lit_rgb;
	if (skin_k > 0.0) {
		// 皮肤：交界柔和蜜桃暖红透光，与脸部着色无缝衔接
		float t = (ndl - band) / (soft * 1.45 + 0.1);
		float sss = exp(-t * t) * mix(0.55, 1.0, sh);
		DIFFUSE_LIGHT += lc * vec3(0.52, 0.14, 0.07) * sss * lit_k * 0.52 * skin_k;
	}
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 1.0 - nv;
	if (hair < 0.5 && sheen > 0.0) {
		// 柔和哑光织物边缘绒光（偏棉布/呢绒质感，不发塑料白亮）
		float sw = pow(max(fres, 0.0001), 2.4) * (0.18 + 0.82 * lit) * clamp(ndl + 0.45, 0.0, 1.0);
		vec3 s_col = mix(vec3(1.0, 0.97, 0.95), rim_col, 0.45);
		DIFFUSE_LIGHT += lc * s_col * sw * sheen * lit_k * 1.05;
	}
	// 柔和手绘轮廓光
	float r = smoothstep(0.58, 0.88, fres) * (0.12 + 0.88 * lit) * rim;
	SPECULAR_LIGHT += lc * rim_col * r * 0.34;
	if (hair > 0.5) {
		// 天使环：柔和分段发带
		vec3 d = normalize(obj - head_c + vec3(0.0, 1e-5, 0.0));
		float lat = acos(clamp(d.y, -1.0, 1.0));
		float u = atan(d.x, d.z);
		float zig = sin(u * 16.0) * 0.025 + sin(u * 5.0) * 0.02;
		float ring = 1.0 - smoothstep(ring_w * 0.4, ring_w, abs(lat - ring_lat - zig));
		ring *= 0.55 + 0.45 * smoothstep(-0.3, 0.5, sin(u * 11.0 + 1.3));
		float face = smoothstep(-0.2, 0.5, dot(NORMAL, VIEW));
		SPECULAR_LIGHT += lc * mix(base * 1.65, vec3(0.95), 0.25) * ring * ring_amt * 0.7 * face * (0.35 + 0.65 * lit);
	}
}
