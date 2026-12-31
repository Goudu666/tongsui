// 发片（hair cards）的着色，两遍共用：第一遍实的（alpha 过半，写深度），第二遍半透明的边（SOFT）。
// 贴图四个通道、怎么画出来的，见 tools/art/figures/strands.py；发片怎么种怎么铺，见 groom.py。
// COLOR = (AO, 顺着发丝 0 根 ~ 1 梢, 第几层, 是头发 1 还是头皮 0)，UV2 = (这一片的号, 离根多远；负数是底子透了几成)，TANGENT = 发丝走向。
// 高光是 Kajiya-Kay：看的是光和发丝的夹角，不是和面的夹角，所以亮带会横着绕头走、顺着丝断开。

#include "res://shaders/3d/backlight.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform sampler2D cards : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base = vec3(0.16, 0.13, 0.13);   // 发色
uniform vec3 root = vec3(0.09, 0.07, 0.08);   // 发根、压在底下的
uniform vec3 tip = vec3(0.24, 0.18, 0.16);    // 发梢，晒浅了一点
uniform vec3 shine = vec3(0.62, 0.60, 0.62);  // 头一道高光：天光的颜色
uniform vec3 glow = vec3(0.42, 0.24, 0.20);   // 第二道：光进到头发里再出来，带发色
uniform vec3 scalp = vec3(0.62, 0.47, 0.42);  // 头缝里露出来的头皮
uniform float gloss = 70.0;
uniform vec2 sway = vec2(0.0);
// 头发往哪垂（头的坐标，长度一）：近根的一截跟得快，发梢慢半拍。由 hair3d.gd 的弹簧喂；头正着不动时就是正下方。
uniform vec3 hang_near = vec3(0.0, -1.0, 0.0);
uniform vec3 hang_far = vec3(0.0, -1.0, 0.0);
uniform vec3 hat = vec3(0.0);                 // 戴着帽子：帽口多高、帽子里头多宽（半径）、帽顶多高（米，头骨原点起算）。宽是 0 就是没戴
const float SPAN = 0.072;                     // UV2.y 的单位合几米（头的半径）

varying vec3 strand;
varying vec3 across;
varying vec3 hair_t;
varying vec3 hair_k;
varying vec3 round_n;     // 整颗头当一个球的法线：远了用它，一束束的沟不再各自发亮发暗
varying vec3 round_t;     // 那颗球上从头顶往下走的方向：天使环照它走，一圈是连着的
varying float hair_lock;  // 这一束的号，-0.5..0.5
varying float hair_edge;   // 这一束自己的面朝镜头几成：亮边要它也侧着才算
varying float hair_puff;  // 横着在一小绺的哪儿：1 是鼓着的中间，0 是绺边上的沟
varying float hair_end;   // 离梢多近：支出去的梢头是薄薄一片，整片都侧着，逆光的亮边不收就整根发黄，一头像戴了冠
varying float hair_far; // 离远了几成：一根根的深浅、偏移都收掉，只留大块和一圈高光，不然缩小以后全是白噪点

void vertex() {
	float loose = 1.0;                            // 压进帽子里的不跟着甩，不然长的那几束从帽子后头甩出来
	if (hat.y > 0.0) {                          // 帽口（前高后低）以上的头发（小辫、髻、立着的短发）压进帽子里，以下的照旧露着
		vec3 p = VERTEX;
		p.xz *= min(1.0, hat.y / max(length(p.xz), 0.001));
		p.y = min(p.y, hat.z);
		loose = 1.0 - smoothstep(hat.x - 0.015, hat.x + 0.010, VERTEX.y - 0.2 * VERTEX.z);
		VERTEX = mix(p, VERTEX, loose);
	}
	float far = max(UV2.y, 0.0);                  // 贴头皮的底是负数（透了几成），当零
	float k = far * far * 0.10;
	VERTEX.xz += sway * min(k, 1.0) * loose;
	{
		// 离根 len 米的地方，本来垂在正下方，现在垂到 hang 那边：越往梢偏得越多，贴着头皮的不动
		float len = far * SPAN;
		vec3 g = mix(hang_near, hang_far, smoothstep(0.05, 0.30, len));
		vec3 off = (g - vec3(0.0, -1.0, 0.0)) * len * smoothstep(0.02, 0.16, len) * loose;
		// 往头和脖子里钻的那一份挡掉大半：低头时后脑勺的头发搭在脖子上，两边的滑到脸前
		vec2 out_dir = normalize(VERTEX.xz + vec2(0.0001));
		float inward = min(0.0, dot(off.xz, out_dir));
		off.xz -= out_dir * inward * 0.85;
		// 歪着头，耳朵前头那绺会横着荡到脸上：盖住眼睛，中段埋进腮帮子，只剩发梢戳出一小块三角。脸前头的只许左右挪两成半
		off.x *= mix(1.0, 0.25, smoothstep(-0.03, 0.03, VERTEX.z));
		VERTEX += off;
	}
	vec3 ball = VERTEX - vec3(0.0, 0.09, 0.0);
	ball.y = max(ball.y, -0.25 * length(ball.xz)); // 垂下来的（马尾、胡子）当成竖着的柱子，不朝地
	round_n = normalize((MODELVIEW_MATRIX * vec4(ball, 0.0)).xyz);
	{
		vec3 n = normalize(ball);
		round_t = normalize((MODELVIEW_MATRIX * vec4(vec3(0.0, -1.0, 0.0) + n * n.y + vec3(0.0, 0.0, 0.001), 0.0)).xyz);
	}
	strand = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	across = normalize(cross(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), strand));
	// 太阳投影的时候整个人顺着光往后退一截，自己身上不落碎影（和身子一样）
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.75, 0.0)).xyz;
	}
}

void fragment() {
	OWN_DEPTH
	vec4 tx = texture(cards, UV);
	// 缩小以后 alpha 会糊成一片灰、头发变秃：按缩了几级补回来，再收紧边
	vec2 px = UV * vec2(textureSize(cards, 0));
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	float a = clamp(tx.a * (1.0 + mip * 0.55), 0.0, 1.0);
	// 外头几层的根往里化开，不然一片片的齐头露在外头，像鱼鳞
	a *= mix(1.0, smoothstep(0.02, 0.14, max(UV2.y, 0.0) + (tx.r - 0.5) * 0.08), step(0.05, COLOR.b));
	// 发梢：一根一个长短，不是剪刀剪齐的
	float last = mix(0.84, 1.0, tx.r);
	a *= 1.0 - smoothstep(last - 0.05, last, COLOR.g) * step(0.05, COLOR.b);
	// 贴头皮的底到发际线慢慢变透：不是一刀切，是一层越来越稀的短茬
	float bald = max(-UV2.y, 0.0);
	a *= 1.0 - smoothstep(0.0, 1.0, bald + (tx.r - 0.5) * 0.30 * step(0.001, bald));
	float fine = 1.0 - smoothstep(0.4, 1.8, mip); // 近看才分得出一根根
	float along = COLOR.g;
	vec3 c = mix(root, base, smoothstep(0.02, 0.30, max(along, UV2.y * 0.7)));
	c = mix(c, tip, 0.65 * smoothstep(0.45, 1.0, along));
	float away = smoothstep(0.6, 2.0, mip);
	hair_far = away;
	hair_lock = UV2.x - 0.5;
	hair_end = smoothstep(0.25, 0.70, along) * smoothstep(0.35, 0.9, max(UV2.y, 0.0));
	a *= 1.0 - away * step(0.95, COLOR.b);        // 飞出来的单丝，远了比一个像素还细，只会闪
	c *= 1.0 + (UV2.x - 0.5) * mix(0.24, 0.08, away);
	c *= 1.0 + (tx.r - 0.5) * 0.34 * fine;
	float deep = mix(0.72, tx.b, 0.45 + 0.55 * fine);
	float ao = mix(COLOR.r, 0.35 + 0.65 * COLOR.r, away) * mix(0.50, 1.0, mix(deep, 0.86, away)); // 远了，束和束之间的沟别压得太黑，不然一头的细黑线
	float bare = smoothstep(0.35, 0.85, 1.0 - COLOR.a);
	ALBEDO = mix(c * mix(0.42, 1.0, ao), scalp, bare);
	AO = 1.0;
	// 高光要的几样：发丝实际的走向（贴图里歪的那点加上去）、这一根的偏移、露出来几成
	vec3 T = normalize(normalize(strand) + normalize(across) * (tx.g - 0.5) * 1.1 * fine);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // 背面也按朝外算，片子两面一个样
	}
	hair_edge = max(dot(NORMAL, VIEW), 0.0);
	// 法线传递（normal transfer）：明暗照整颗头那个球算，一束束自己的鼓只留四成。各算各的，亮块就碎成一格一格
	NORMAL = normalize(mix(NORMAL, normalize(round_n), mix(0.62, 1.0, away)));
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	// 贴头皮的底不吃高光：它是平的一片，亮起来像在发际线上箍了一条灰带子
	hair_t = normalize(round_t + T * dot(T, round_t) * 0.18); // 横着梳的丝和经线垂直，分不出正反：乘夹角，不取正负号，不然耳朵后头齐刷刷断一道
	hair_puff = mix(smoothstep(0.50, 0.96, tx.b), 0.6, away);
	hair_k = vec3((tx.r - 0.5) * mix(0.35, 0.85, fine) + (UV2.x - 0.5) * mix(0.14, 0.05, away), mix(ao, 0.35 + 0.65 * ao, away) * (1.0 - bare) * mix(0.25, 1.0, step(0.05, COLOR.b)), mix(tx.r, 0.5, away));
#ifdef SOFT
	if (a < 0.02) {
		discard;                                  // 发片上空着的地方不记号
	}
	ALPHA = a * step(a, 0.5) * 1.6;
#else
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
}

float strand_spec(vec3 T, vec3 H, float power) {
	float d = dot(T, H);
	return smoothstep(-1.0, 0.0, d) * pow(max(0.0, 1.0 - d * d), power);
}

void light() {
	float back = backlit(LIGHT_IS_DIRECTIONAL, LIGHT, VIEW_MATRIX[2].xyz);
	// 逆光的亮边：一窄条，跟着一束束的鼓断开。照整颗球算、又宽，黑头发会亮出一大块，像染了一片黄
	// 远了 NORMAL 就是那颗球的，垂在两边的一整片都算侧着：要这一束自己的面也侧过去才亮，再封个顶、带上发色，不然像戴了个白头盔
	vec3 edge = LIGHT_COLOR / PI * back;
	edge *= min(1.0, 0.62 / max(dot(edge, vec3(0.30, 0.55, 0.15)), 0.001));
	edge *= mix(vec3(1.0), ALBEDO / max(max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 0.02), mix(0.45, 0.85, hair_end));
	// 光从梢头里透过来带的是发色，不是灯色；一小绺只亮两边的沟沿，当中还是头发
	edge *= mix(1.0, mix(0.34, 0.05, hair_puff), hair_end);
	SPECULAR_LIGHT += edge_glow(edge, NORMAL, VIEW, LIGHT, ATTENUATION, 1.0, 0.0) * (1.0 - smoothstep(0.30, 0.62, hair_edge)) * mix(0.55, 0.9, hair_k.z);
	vec3 lc = LIGHT_COLOR / PI * (1.0 - back);
	float ndl = dot(NORMAL, LIGHT);
	float att = ATTENUATION * mix(0.28, 1.0, smoothstep(0.2, 0.4, SPECULAR_AMOUNT)); // 夜里给脸补的那盏（stage3d.gd 的 fill，高光 0.2）头发只吃三成，不然黑头发照成灰的
	if (!LIGHT_IS_DIRECTIONAL) {
		lc = lc / max(1.0, max(lc.r, max(lc.g, lc.b))) * 0.55; // 屋里三四盏灯叠上来，黑头发会照成灰的
	}
	// 三档明暗，边是收紧的：和脸上那一刀合得上。交界不照网格走，顺着一束束的号错开，切出来是一缕一缕的
	float cutline = ndl + (hair_lock * 0.20 + (hair_k.z - 0.5) * 0.22) * (1.0 - hair_far * 0.8);
	float wrap = 0.62 * smoothstep(-0.03, 0.11, cutline) + 0.38 * smoothstep(0.30, 0.70, cutline);
	float lum = wrap * att;
	if (LIGHT_IS_DIRECTIONAL) {
		// 影子的颜色偏蓝，乘在白头发上就成了一头蓝黑，老人看着像中年：浅色的头发照不到太阳也留几成主光（和皮肤的 SKIN_SHADE 一个道理）
		float pale = smoothstep(0.10, 0.28, dot(base, vec3(0.30, 0.55, 0.15)));
		lc = mix(lc, LIGHT_COLOR / PI, pale * 0.6);
		lum = mix(pale * 0.36, 1.0, lum);
	}
	DIFFUSE_LIGHT += lc * lum;
	vec3 H = normalize(LIGHT + VIEW);
	vec3 N = normalize(mix(NORMAL, round_n, 0.75)); // 高光那一圈照整颗头走，一束束的鼓只留一成：不然梳到后头去的头发，亮块各亮各的，碎成一格一格
	vec3 T1 = normalize(hair_t + N * (-0.10 + hair_k.x * 0.42));
	vec3 T2 = normalize(hair_t + N * (0.16 + hair_k.x * 0.36));
	float s1 = strand_spec(T1, H, gloss);
	float s2 = strand_spec(T2, H, gloss * 0.22);
	// 天使环（angel ring）：高光只有一圈，边是利落的，上下沿顺着每根丝错开，像拿笔点出来的；不要铺一片雾
	// 一小绺一个亮块，中间长、往两边收成尖：绺边上的沟要更正对着光才亮
	float bar = 0.86 - 0.42 * hair_puff;
	float ring = smoothstep(bar - 0.05, bar + 0.07, s1) * mix(1.0, 0.55, hair_far);
	float under = smoothstep(0.25, 0.85, s2) * (1.0 - ring);
	float lit = (LIGHT_IS_DIRECTIONAL ? 1.0 : 0.45) * att * smoothstep(0.02, 0.16, cutline) * hair_k.y * mix(1.0, hair_k.y, 0.4);
	// 太阳的份额是「主光减影色」，偏黄；高光映的是天，只取它有多亮
	vec3 sky = mix(vec3(dot(lc, vec3(0.34))), lc, 0.25) * 1.5;
	// 亮块带着发色：灰白的亮块压在棕头发上像落了灰，黑头发的亮块偏青才显得油亮
	vec3 hue = mix(vec3(1.0), base / max(max(base.r, max(base.g, base.b)), 0.02), 0.55);
	SPECULAR_LIGHT += sky * lit * (shine * hue * ring * 0.80 + glow * under * 0.42);
}
