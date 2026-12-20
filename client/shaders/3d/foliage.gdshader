shader_type spatial;
// 树冠：模型树那种海绵团（微缩模型里树就是这么做的）。一团团颜色深浅不一、表面细碎起伏，风一吹整团轻轻晃。
// 季节：leaf 颜色由 stage3d 按春夏秋冬设；冬天整团藏起来只剩枝子。
// 光照自己算（light()）：漫反射还是 Burley；叶子是透的——背着太阳、被别的叶团挡住太阳的那面也透出一层叶子本色；
// 路灯贴着树冠的时候，灯跟前那几团叶子不照成一团白。

global uniform float g_snow;
global uniform float g_night;
uniform vec3 leaf : source_color = vec3(0.32, 0.45, 0.2);
uniform vec3 leaf2 : source_color = vec3(0.5, 0.58, 0.25);
uniform float sway = 1.0;
uniform bool distant = false;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * 0.7 + w.y * 0.4) * 0.03 + sin(TIME * 3.1 + w.z * 2.0) * 0.008;
	VERTEX.x += s * sway * clamp(VERTEX.y + 0.5, 0.0, 1.5);
	// 表面碎一点：一团团的叶子
	float n = noise(w * 7.0) * 0.7 + noise(w * 19.0) * 0.3;
	VERTEX += NORMAL * (n - 0.5) * 0.16;
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// 树冠边缘留小块透光空隙。远岸树木按整簇叶片来画，避免细叶在镜头移动时闪烁。
	float n = noise(wpos * (distant ? vec3(2.5, 3.6, 2.5) : vec3(14.0, 21.0, 10.0)));
	if (dot(NORMAL, VIEW) < (distant ? 0.68 : 0.42) * n) {
		discard;
	}
	float n2 = noise(wpos * 3.0);
	// 叶簇留深色的底，在朝上的枝叶画两级浅色斑块。
	// 对岸的树冠缩到几十个像素时只留大块，避免小叶片在远处闪。
	float detail = 1.0 - smoothstep(24.0, 58.0, -VERTEX.z);
	float lightness = n2 * 0.65 + n * 0.35 + wnrm.y * 0.1;
	vec3 c = mix(leaf, leaf2, 0.58 * smoothstep(0.41, 0.5, lightness)
			+ 0.42 * smoothstep(0.59, 0.63, lightness));
	c *= 0.79 + 0.21 * smoothstep(0.44, 0.57, n);
	c = mix(mix(leaf, leaf2, 0.27) * (0.66 + 0.28 * n2), c, detail);
	if (distant) {
		c = mix(leaf, leaf2, 0.39 * smoothstep(0.45, 0.56, lightness));
	}
	// 朝上的面亮一点（叶子顶上受光多）
	c *= 0.85 + 0.25 * clamp(wnrm.y, 0.0, 1.0);
	float snow = g_snow * smoothstep(0.3, 0.8, wnrm.y) * step(0.4, n);
	// 夜里树上的雪跟地上的一样压成月光下的灰蓝（不然冬夜一树白得发亮）
	c = mix(c, mix(vec3(0.92, 0.94, 0.97), vec3(0.34, 0.38, 0.48), g_night * 0.85), snow);
	ALBEDO = c;
	ROUGHNESS = 0.9;  // 自己写了 light()、不出高光，SPECULAR 写了也不起作用
	// 透光的颜色跟着叶子走：夏天黄绿、秋天暖黄（原来写死一个黄绿，秋天的叶子透出来发乌）；积了雪的地方不透
	vec3 lt = mix(leaf, leaf2, 0.5);
	BACKLIGHT = sqrt(lt / max(max(lt.r, lt.g), 0.001)) * 0.20 * (1.0 - snow);
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float att = ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) {
		// 路灯贴着树冠（河边的栏杆灯、桥头灯离柳叶不到一米）：比两三米开外再亮的部分慢慢封顶，
		// 不然灯跟前那一团叶子比灯还亮，满树冠就数它最显眼
		// 河边一棵柳树罩在两三盏十米的灯里，秋天叶子又亮（橙黄反照率是夏天的两倍）：原来过了 0.3 才封顶，
		// 十米内一树冠都顶在封顶那一档，平平地亮成一片像自己发光。改成压一半再往上收，离灯远的那半边照样暗下去
		att = 0.45 * att / (1.0 + att);
	}
	// 漫反射：Burley（跟原来的 render_mode diffuse_burley 一样）
	vec3 h = normalize(VIEW + LIGHT);
	float ldh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float fd90 = 2.0 * ldh * ldh * ROUGHNESS - 0.5;
	float fv = 1.0 - max(dot(NORMAL, VIEW), 1e-4);
	float fl = 1.0 - ndl;
	float d = (1.0 + fd90 * fv * fv * fv * fv * fv) * (1.0 + fd90 * fl * fl * fl * fl * fl) * ndl;
	vec3 lc = LIGHT_COLOR / PI;
	// 夜里（天黑透了才算）这盏平行光是月光，stage3d 从晚霞的暖色慢慢换过去，九十点钟还带着暖：叶团一大片朝上朝外、
	// 秋天又亮，照足了一树冠像自己发光。夜里树主要靠路灯照出来，月光只留一层。
	// g_night 在傍晚（晚霞 +0.25）、阴雨天（+0.2）也会抬一点，减掉这一截，白天傍晚的太阳照旧。
	// （冬天不压：只剩花池里盖着雪的矮灌木，雪得跟地上的雪一样被月光照着）
	if (LIGHT_IS_DIRECTIONAL && g_snow <= 0.0) {
		lc *= 1.0 - 0.55 * clamp((g_night - 0.3) / 0.7, 0.0, 1.0);
	}
	DIFFUSE_LIGHT += lc * (0.60 * d + 0.25 * smoothstep(0.35, 0.45, d)) * att;
	// 透光：太阳照得着的地方跟原来的 BACKLIGHT 一样（背着光那面透亮）；
	// 照不着的地方（叶团自己、别的叶团挡住了太阳）原来就一点不透、只剩发蓝的天光，秋天的黄叶一乘就成了黑的——
	// 叶子是透的，影子里也留一层带叶子色的光（冠里透过来、弹过来的）
	// 路灯只透灯跟前那几团，远一点的背面不透（不然一盏十米的灯把整棵柳树从里往外照透）
	float tr = LIGHT_IS_DIRECTIONAL ? mix(0.35, max(1.0 - d, 0.0), att) : max(1.0 - d, 0.0) * att * att * 0.8;
	DIFFUSE_LIGHT += lc * BACKLIGHT * tr * (distant ? 0.23 : 1.0);
}
