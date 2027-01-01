// 场景的料：红砖、灰砖、抹灰墙、方砖、柏油、木板、波纹铁皮、玻璃、雨棚、油毡、瓦。
// 画法（docs/ART_DIRECTION.md、docs/STAGE3D.md「细纹」）：光还是照到和没照到两块、硬边；每一块里头是真料子——
// 砖一块块有深浅、有缝有缺角，灰墙有抹痕和裂纹，木头有木纹，漆面有划痕和磕碰，边角磨亮，墙根发黑。
// 花样按世界坐标排，细纹取自一张八层的贴图（grain.gdshaderinc）。全局参数：g_wet 地湿、g_snow 朝上的面积雪、g_night 夜里亮窗。
// 屋里（楼里各家、教室、铺面里头、车棚底下）不下雪也不淋雨：set3d._dry 登记几个盒子，落在盒子里的面不湿不积雪。

#include "set_shade.gdshaderinc"
#include "grain.gdshaderinc"

global uniform float g_snow;
global uniform float g_night;

#ifdef BOOK
// 并成一份的写法（town_kit.gd）：几十样料登记在一张表里，顶点的 UV2.x 写着是第几样，UV2.y 是这批料顺着哪条街（弧度）
uniform vec4 book_a[64];          // 主色，花纹（整数）加颜色差（小数）
uniform vec4 book_b[64];          // 第二色，脏
uniform vec4 book_c[64];          // 一块多大（两格），粗糙，起伏
uniform vec4 book_d[64];          // 自己发光的颜色，发多少
varying flat int v_id;
varying flat vec2 v_turn;
#else
uniform int pattern = 0;          // 0 实色 1 砖 2 方砖 3 柏油 4 竖木板 5 波纹铁皮 6 抹灰 7 条纹帆布 8 玻璃窗 9 油毡 10 横木板 11 瓦 12 书包帆布
uniform vec3 col_a : source_color = vec3(0.6);
uniform vec3 col_b : source_color = vec3(0.4);  // 砖缝 / 方砖缝 / 条纹第二色
uniform vec2 cell = vec2(0.24, 0.065);           // 一块砖（米）
uniform float rough = 0.85;
uniform float relief = 1.0;       // 法线起伏多明显
uniform float grime = 0.5;        // 墙根发黑、雨水往下流的印子
uniform float vary = 0.18;        // 一块一块颜色差多少
uniform float metal = 0.0;
uniform float emit = 0.0;         // 自己发光（灯罩、招牌灯）乘 g_night
uniform vec3 emit_col : source_color = vec3(1.0, 0.8, 0.5);
uniform vec2 turn = vec2(1.0, 0.0);   // 这批料跟着哪条街转（余弦、正弦）：斜着的街，瓦垄和地砖顺着街走，不顺着南北
#endif
uniform float lit_chance = 0.55;  // 玻璃窗：夜里亮灯的几成
uniform vec3 lit_col : source_color = vec3(1.0, 0.66, 0.36);
uniform float keep = 0.0;         // 1：不往背景的中灰里收，本来多亮就多亮（草原上的白毡、羊）
uniform float ground_y = 0.0;     // 墙根在哪个高度
uniform int dry_n = 0;            // 屋里的盒子有几个（最多 8）
uniform vec3 dry_lo[8];           // 每个盒子的最小角（世界坐标，米）
uniform vec3 dry_hi[8];           // 最大角

uniform vec3 sky_tint : source_color = vec3(0.42, 0.62, 0.72);  // 玻璃上那两刀天光，stage3d 按时段给

uniform sampler2D last_shot : filter_linear, repeat_disable, hint_default_black;   // 上一帧的糊图：下雨天湿地里照出来的就是它
uniform float mirror_on = 0.0;

varying vec3 wnrm;

// 湿地里照出来的东西。真的镜子只照得见墙根那一截，画画的人都往下多拉几倍（docs/SCENE_CRAFT.md「第四轮」），这里拉四倍。
// 人跟前的地照人，人身后的地照后头那排房子。竖着多取几下，倒影就是拖长的
vec3 wet_mirror(vec3 at, vec3 eye, mat4 to_clip, float wob) {
	float wall = mix(-4.2, -0.15, smoothstep(-0.35, 0.05, at.z));
	vec3 v = at - eye;
	float k = (wall - at.z) / min(v.z, -0.01);
	if (roam()) k = 7.0 / max(length(v.xz), 0.5);      // 四面走：当对面七米有一堵墙
	vec3 c = vec3(0.0);
	float sum = 0.0;
	for (int i = 0; i < 4; i++) {
		float up = max(-v.y * k, 0.0) * (3.0 + 1.1 * float(i)) + 0.05;
		vec4 p = to_clip * vec4(at.x + v.x * k + wob * (0.5 + up), at.y + up, roam() ? at.z + v.z * k : wall, 1.0);
		vec2 uv = p.xy / p.w * 0.5 + 0.5;
		uv.y = 1.0 - uv.y;
		float w = 1.0 - 0.18 * float(i);
		c += texture(last_shot, clamp(uv, vec2(0.004), vec2(0.996))).rgb * w;
		sum += w;
	}
	return c / sum;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	if (IN_SHADOW_PASS && COLOR.a < 0.75) VERTEX = vec3(0.0, -50.0, 0.0);   // 细条不落影（kit3d.gd 的 THIN）
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#ifdef BOOK
	v_id = int(UV2.x + 0.5);
	v_turn = vec2(cos(UV2.y), sin(UV2.y));
#endif
}

// 1 = 屋外（会湿、会积雪），0 = 在哪个屋里的盒子里
float outdoor(vec3 p) {
	for (int i = 0; i < 8; i++) {
		if (i >= dry_n) break;
		if (all(greaterThanEqual(p, dry_lo[i])) && all(lessThanEqual(p, dry_hi[i]))) return 0.0;
	}
	return 1.0;
}

// 一道线：离线 d 米、线宽 w 米，远了细过一个像素就淡掉，不闪
float stroke(float d, float w, float aa) {
	return (1.0 - smoothstep(w * 0.5 - aa, w * 0.5 + aa, d)) * clamp(w / (aa * 1.6), 0.0, 1.0);
}

void fragment() {
#ifdef BOOK
	int pattern = int(book_a[v_id].w);
	vec3 col_a = book_a[v_id].rgb;
	vec3 col_b = book_b[v_id].rgb;
	float grime = book_b[v_id].w;
	vec2 cell = book_c[v_id].xy;
	float rough = book_c[v_id].z;
	float relief = book_c[v_id].w;
	vec3 emit_col = book_d[v_id].rgb;
	float emit = book_d[v_id].w;
	float vary = fract(book_a[v_id].w);
	vec2 turn = v_turn;
#endif
	vec3 an = abs(wnrm);
	// 按朝向取平面坐标：地面 xz，朝前后的墙 xy，朝左右的墙 zy
	vec2 uv;
	vec3 tu = vec3(1.0, 0.0, 0.0);   // 面上往右、往上各是世界里哪个方向
	vec3 tv = vec3(0.0, 1.0, 0.0);
	bool floor_face = an.y > 0.6;
	if (floor_face) {
		uv = wpos.xz * vec2(1.0, -1.0);
		uv = vec2(uv.x * turn.x + uv.y * turn.y, uv.y * turn.x - uv.x * turn.y);
		tv = vec3(0.0, 0.0, -1.0);
	} else if (an.x > an.z) {
		uv = vec2(wpos.z, wpos.y);
		tu = vec3(0.0, 0.0, 1.0);
	} else {
		uv = vec2(wpos.x, wpos.y);
	}
	float aa = max(0.0004, 0.6 * max(fwidth(uv.x), fwidth(uv.y)));
	vec3 col = col_a;
	vec3 emission = vec3(0.0);
	vec4 dirt = grain_at(uv, vec2(4.3), G_DIRT);        // 近处的脏：R 大团 G 中团 B 细点 A 往下淌
	vec4 broad = grain_at(uv + 1.7, vec2(17.0), G_DIRT); // 远看的深浅：一面墙不是一个颜色
	vec4 g = vec4(0.5);
	vec2 nn = vec2(0.0);       // 起伏
	// 人前头朝着镜头的面（路沿、楼板断面、墙基）：压在画面最底下，只要一块颜色，不要花
	float sill = floor_face || roam() ? 0.0 : step(0.9, wpos.z) * step(wpos.y, ground_y + 0.02);
	float cut = 0.0;           // 缝：往里凹，光进不去
	float rim = 0.0;           // 磨亮的边角
	float worn = 0.0;          // 这种料边角磨不磨得亮
	if (pattern == 1) {
		// 砖：一块块深浅不一，缝里是灰，缺角、气孔在贴图里；东一片西一片熏黑了，缝就看不大清
		g = grain_at(uv, cell * vec2(8.0, 16.0), G_BRICK);
		float row = floor(uv.y / cell.y);
		float bx = floor(uv.x / cell.x - mod(row + 1.0, 2.0) * 0.5);
		float rnd = hash(vec2(bx, row) + 3.0);
		float far_k = clamp(cell.y / (aa * 5.0), 0.0, 1.0);  // 远了一块块就不分了
		// 墙要让眼睛歇一歇：大片只看得出淡淡的缝，东一块西一块才露出一砖一砖的花（照着美术片背景的画法）
		float show = smoothstep(0.52, 0.72, broad.b * 0.55 + dirt.r * 0.45) * (1.0 - sill);
		float busy = mix(0.30, 1.0, show);
		g = mix(g, vec4(0.5, 0.5, 0.5, 1.0), 0.6 * sill);
		col *= 1.0 + (g.b - 0.5) * mix(0.9, 2.0, show);
		col *= 1.0 - (0.10 + vary) * step(1.0 - vary * 0.6, rnd) * far_k * busy;
		col = mix(col, mix(col, col_b, 0.34), step(rnd, vary * 0.34) * far_k * show);
		col *= mix(0.86, 1.08, broad.r);
		float sooty = smoothstep(0.45, 0.85, broad.g);
		vec3 lime = mix(col_a * 0.60, col_b * 0.92, 0.42);
		col = mix(col, lime * (0.8 + 0.4 * dirt.b), (1.0 - g.a) * mix(0.85, 0.30, sooty) * mix(0.42, 1.0, show));
		cut = (1.0 - g.a) * 0.30 * mix(0.5, 1.0, show);
#ifdef BOOK
		// 走到跟前（一个像素不到四毫米）一砖一砖都是磨圆的：缝浅一点、砖鼓一点、各接各的光
		float close_k = (1.0 - smoothstep(0.0016, 0.0050, aa)) * (floor_face ? 0.0 : 1.0);
		col = mix(col, lime * 1.25 + 0.03, (1.0 - g.a) * 0.45 * close_k);
		col *= 1.0 + (rnd - 0.5) * 0.16 * close_k;
		nn = (g.rg * 2.0 - 1.0) * mix(mix(0.4, 0.9, show), 1.5, close_k);
		worn = floor_face ? 0.0 : 0.75;
#else
		nn = (g.rg * 2.0 - 1.0) * mix(0.4, 0.9, show);
#endif
	} else if (pattern == 2) {
		// 方砖：一块块深浅不同，边沿磨圆，缝里积灰长草
		g = grain_at(uv, vec2(1.35), G_STONE);
		vec2 q = uv / cell;
		vec2 f = fract(q);
		vec2 e = min(f, 1.0 - f) * cell;
		vec2 id = floor(q);
		float rnd = hash(id + 1.7);
		// 脚下占着画面三分之一：缝画满了，整张图就没有歇眼的地方。大片只留淡淡的影子，东一块西一块才看得出一格一格
		float show = mix(0.55, 1.0, smoothstep(0.50, 0.72, broad.b * 0.6 + dirt.r * 0.4));
		show *= 1.0 - 0.75 * sill;
		if (floor_face) show = mix(0.16, 0.46, smoothstep(0.50, 0.80, broad.b * 0.62 + dirt.r * 0.38));
		col *= 1.0 + (g.b - 0.5) * 1.2 * show;
		col *= 1.0 + (rnd - 0.55) * vary * 1.2 * mix(0.6, 1.0, show);
		col *= mix(0.90, 1.06, dirt.r);
		float chip = 0.006 * step(0.80, dirt.g);
		float d = min(e.x, e.y) - chip;
		float gap = stroke(max(d, 0.0), 0.018, aa) * show;
		// 缝要匀：以前东一截西一截全黑，看着是裂了，不是缝
		col = mix(col, mix(col_b * (floor_face ? 0.78 : 0.62), vec3(0.30, 0.33, 0.20), 0.25 * step(0.72, dirt.g)), gap);
		// 磨圆的边：朝着光的那两边亮，另外两边暗
		float lip = (1.0 - smoothstep(0.010, 0.030, d)) * (1.0 - gap) * clamp(0.02 / aa, 0.0, 1.0) * show;
		nn = (g.rg * 2.0 - 1.0) * 0.8 * show;
		if (e.x < e.y) nn.x += (f.x < 0.5 ? -1.0 : 1.0) * 0.40 * lip;
		else nn.y += (f.y < 0.5 ? -1.0 : 1.0) * 0.40 * lip;
#ifdef BOOK
		worn = 0.8;
#endif
	} else if (pattern == 3) {
		// 柏油：石子露着，几块补丁颜色深，边上一道缝
		g = grain_at(uv, vec2(1.1), G_ASPHALT);
		col *= 1.0 + (g.b - 0.5) * 0.9;
		float patch = broad.r;
		col *= 1.0 - 0.20 * step(0.62, patch);
		col *= 1.0 - 0.40 * stroke(abs(patch - 0.62) * 2.4, 0.03, aa * 2.0);
		col *= mix(0.92, 1.08, dirt.r);
		nn = (g.rg * 2.0 - 1.0) * 0.4;
	} else if (pattern == 4 || pattern == 10) {
		// 木板：竖的（门、板墙）或横的（雨搭、地板）。一块板取一段木纹，板和板之间一道缝
		vec2 q = pattern == 4 ? uv : uv.yx;
		float b = floor(q.x / cell.x);
		float f = fract(q.x / cell.x);
		float rnd = hash(vec2(b, 3.0));
		g = grain_at(vec2(f * cell.x + rnd * 7.0, q.y + rnd * 11.0), vec2(0.42, 1.7), G_WOOD);
		col *= 1.0 + (rnd - 0.6) * (0.16 + vary);
		col *= 1.0 + (g.b - 0.5) * 2.4;
		col = mix(col, col_b, 0.42 * g.a);
		col *= mix(0.90, 1.07, dirt.r);
		float d = min(f, 1.0 - f) * cell.x;
		float gap = stroke(d, 0.007, aa);
		col = mix(col, floor_face ? mix(col, col_b * 0.6, 0.62) : col_b * 0.45, gap);
		nn = (g.rg * 2.0 - 1.0) * 0.9;
		nn.x += (f < 0.5 ? -1.0 : 1.0) * 0.35 * (1.0 - smoothstep(0.003, 0.011, d)) * clamp(0.008 / aa, 0.0, 1.0);
		if (pattern == 10) nn = nn.yx;
		// 漆掉了露出木头：只在脏的木料上（老门、老窗）
		float bare = step(0.93 - grime * 0.13, dirt.g) * step(0.3, dirt.b);
		col = mix(col, mix(col_b, vec3(0.55, 0.44, 0.33), 0.5), bare * step(0.4, grime) * 0.75);
		worn = 0.7;
	} else if (pattern == 5) {
		// 波纹铁皮：一道道圆鼓的棱，锈从底下和钉眼往上爬
		float w = uv.x / cell.x * 6.2832;
		float near = clamp(cell.x / (aa * 5.0), 0.0, 1.0);
		g = grain_at(uv, vec2(1.3), G_ENAMEL);
		col *= 1.0 + (g.b - 0.5) * 1.6;
		col *= 1.0 + 0.13 * sin(w + 0.7) * near;
		vec4 spot = grain_at(uv + broad.b * 0.4, vec2(1.9), G_DIRT);   // 小块的锈，几处才有
		float rust = smoothstep(0.80 - grime * 0.10, 0.88 - grime * 0.10, spot.r * 0.7 + spot.g * 0.2 + broad.g * 0.14);
		rust = max(rust, 0.8 * smoothstep(0.80, 0.95, spot.a) * step(0.55, broad.g));
		col = mix(col, mix(vec3(0.46, 0.24, 0.15), vec3(0.30, 0.15, 0.11), dirt.b), rust * (wnrm.y < -0.5 ? 0.28 : 0.85));   // 棚顶底下的锈淡些：那儿该是一片安静的
		nn = (g.rg * 2.0 - 1.0) * 0.5;
		nn.x += cos(w) * 0.55 * near;
	} else if (pattern == 6) {
		// 抹灰墙：抹痕、细裂纹；大片深浅不匀，掉了皮的露出底下那层，边上一道阴影
		g = grain_at(uv, vec2(2.4), G_PLASTER);
		float shabby = smoothstep(0.1, 0.6, grime) * (1.0 - 0.8 * sill);   // 屋里的墙（grime 小）只留抹痕
		col *= 1.0 + (g.b - 0.5) * mix(0.8, 1.8, shabby);
		col *= mix(mix(0.965, 0.91, shabby), 1.045, broad.r) * mix(mix(0.985, 0.955, shabby), 1.03, dirt.g);
		float bite = 1.0 - 0.055 * step(0.4, grime) - 0.10 * grime * grime;
		float peel = dirt.r * 0.82 + dirt.g * 0.18 + (broad.g - 0.62) * 0.24;   // 大图那层压一压：同一块印子不会隔几米又来一次
#ifdef BOOK
		float off = smoothstep(bite, bite + 0.012, peel) * step(0.35, grime) * (floor_face ? 0.35 : 0.0);      // 四面走的街，墙皮掉了真露砖（下头）
#else
		float off = smoothstep(bite, bite + 0.012, peel) * step(0.35, grime) * (floor_face ? 0.35 : 1.0);  // 地上的不算掉皮，只是一块印子
#endif
		float lip = smoothstep(bite - 0.02, bite, peel) * (1.0 - off) * step(0.35, grime);
#ifdef BOOK
		if (!floor_face) lip = 0.0;
#endif
		col = mix(col, col * vec3(0.84, 0.79, 0.76), off);   // 看得出是老墙就行，别比人抢眼
		col *= 1.0 + 0.10 * lip;
		nn = (g.rg * 2.0 - 1.0) * mix(0.4, 0.8, shabby);
#ifdef BOOK
		// 掉皮露砖。哪儿先掉看贴图的 A（真墙上扒下来的豁口），哪一片才掉看大团的脏；墙根、墙角掉得多
		if (grime >= 0.35 && !floor_face) {
			float low = 1.0 - smoothstep(0.2, 1.7, wpos.y - ground_y + 0.5 * dirt.r);
			float soft = smoothstep(0.58, 0.88, broad.g * 0.62 + dirt.r * 0.38) + 0.34 * low;      // 一片墙多半是整的，几处才破
			float at = g.a + 0.06 * (dirt.b - 0.5);
			float from = 1.16 - 0.64 * min(soft, 1.0) * smoothstep(0.30, 0.60, grime);
			float k = clamp(aa * 6.0, 0.012, 0.2);
			float bare = smoothstep(from, from + k, at);
			float edge = smoothstep(from - 0.05, from, at) * (1.0 - bare);      // 翘起来的那一圈边，接着光
			float shade = bare * (1.0 - smoothstep(from + k, from + k + 0.045, at));      // 豁口里头贴着边的一道影
			vec4 bk = grain_at(uv, vec2(1.92, 1.04), G_BRICK);
			vec2 cellb = vec2(0.24, 0.065);
			float rowb = floor(uv.y / cellb.y);
			float rb = hash(vec2(floor(uv.x / cellb.x - mod(rowb + 1.0, 2.0) * 0.5), rowb) + 5.0);
			vec3 under = col_b * (0.92 + 0.34 * rb) * (1.0 + (bk.b - 0.5) * 1.6);
			float brick_k = step(0.01, dot(col_b, vec3(1.0)));      // 料单第二色空着的（水泥）底下没有砖，只是一块深印子
			bk = mix(vec4(g.rg, 0.5, 1.0), bk, brick_k);
			under = mix(col_a * 0.80, under, brick_k);
			under = mix(col_a * 0.78, under, bk.a);
			under = mix(under, col_a * 0.80, 0.45 * step(0.70, dirt.g) * step(0.35, dirt.b));      // 砖上还粘着几片底灰
			under *= 1.0 - 0.38 * shade;
			col = mix(mix(col, col_a * 1.10, 0.55 * edge), under, bare);
			cut = (1.0 - bk.a) * 0.14 * bare;
			nn = mix(nn, (bk.rg * 2.0 - 1.0) * 1.3, bare);
		}
		worn = floor_face ? 0.0 : 0.6;
#endif
	} else if (pattern == 7) {
		// 条纹帆布（雨棚）：布纹、褶子，太阳晒掉的颜色
		float x = fract(uv.x / cell.x);
		col = mix(col_a, col_b, smoothstep(0.5 - aa / cell.x, 0.5 + aa / cell.x, x) * (1.0 - smoothstep(1.0 - 2.0 * aa / cell.x, 1.0, x)));
		g = grain_at(uv, vec2(0.8), G_CANVAS);
		col *= 1.0 + (g.b - 0.5) * 1.8;
		col = mix(col, col * 0.88 + 0.07, dirt.r * 0.6);
		col *= mix(0.92, 1.0, step(dirt.a, 0.80));
		nn = (g.rg * 2.0 - 1.0) * 0.9;
	} else if (pattern == 8) {
		// 玻璃：白天映着对面的天和楼，底下看得进屋里一点；夜里有的窗亮灯，窗帘是剪影
		// 一扇窗一个随机数：搭的时候写在顶点色里（COLOR.r 亮不亮、COLOR.g 窗帘），没写就按格子算
		vec2 id = floor(uv / cell) + COLOR.gb * 37.0;
		float rnd = COLOR.r < 0.999 ? COLOR.r : hash(id + vec2(7.0, 3.0));
		float on = step(1.0 - lit_chance * mix(1.0, 0.68, smoothstep(8.0, 30.0, -stage_of(wpos).z)), rnd);   // 远处的楼少亮几扇：满天都是小方块，就没有夜了
		vec2 f = UV.x > 3.5 && COLOR.r < 0.999 ? UV - 4.0 : fract(uv / cell);
		// 整面的玻璃幕墙（没写顶点色）：天光是一大片斜的，跨着格子走；一格一格各斜各的，远了就是一片花
		float sheet = step(0.999, COLOR.r);
		float ray = fract(mix(uv.x * 0.42 - uv.y * 0.55 + rnd * 0.6, uv.x * 0.060 - uv.y * 0.046, sheet));
		float k = aa * mix(0.8, 0.12, sheet);
		float sheen = smoothstep(0.52 - k, 0.52 + k, ray) - smoothstep(0.72 - k, 0.72 + k, ray)
					+ smoothstep(0.78 - k, 0.78 + k, ray) - smoothstep(0.82 - k, 0.82 + k, ray);
		vec3 pane = mix(INK, col_a, 0.75);
		vec3 sky_in = mix(sky_tint, vec3(dot(sky_tint, vec3(0.3, 0.55, 0.15))), 0.30); // 玻璃里的天比真的天灰
		// 映着的天：上头亮、往下暗；对面楼的影子从底下冒上来，高高低低
		float roofs = 0.30 + 0.34 * hash(vec2(floor(uv.x * 1.1 + rnd * 9.0), 2.0)) + 0.10 * (rnd - 0.5);
		float up = mix(f.y, fract(uv.y * 0.31), sheet);
		vec3 mirror = mix(pane * 1.25, sky_in * 0.62, smoothstep(0.05, 1.05, up) * smoothstep(roofs - 0.015, roofs + 0.015, up));
		mirror = mix(mirror, sky_in * 0.95, sheen * mix(0.42, 0.75, up));
		mirror *= 0.90 + 0.16 * dirt.g;                                            // 擦不干净的水渍
		mirror = mix(mirror, vec3(0.42, 0.40, 0.40), 0.16 * (1.0 - smoothstep(0.0, 0.30, f.y)) * dirt.r * (1.0 - sheet));
		float drape = max(step(f.x, 0.16 + 0.2 * hash(id + 2.0)), step(1.0 - 0.3 * hash(id + 5.0), f.x)) * step(0.35, hash(id + 9.0));
		float fold = 0.86 + 0.14 * sin(uv.x * 62.0 + sin(uv.y * 2.0) * 1.5);
		vec3 linen = mix(vec3(0.62, 0.58, 0.50), vec3(0.46, 0.52, 0.50), step(0.5, hash(id + 13.0)));
		mirror = mix(mirror, linen * fold * mix(0.50, 0.34, f.y), drape * 0.55 * (1.0 - sheet) * clamp(0.02 / aa, 0.0, 1.0));
#ifdef BOOK
		if (COLOR.r < 0.999) {
			// 走近了看得进去：窗台上摆着瓶、罐、一盆花，只有个影子；贴着框的一圈压暗，玻璃像是嵌在里头
			float close_w = clamp(0.012 / aa, 0.0, 1.0) * step(3.5, UV.x);
			vec2 m = vec2(f.x * 1.1, f.y * 1.4);      // 大致的米数
			float pick = hash(id + 21.0);
			float ax = 0.18 + 0.25 * hash(id + 22.0);
			float jar = step(abs(m.x - ax), 0.055) * step(m.y, 0.20) + step(abs(m.x - ax), 0.030) * step(m.y, 0.27);
			float px = 0.66 + 0.22 * hash(id + 23.0);
			float pot = step(abs(m.x - px), 0.060 + 0.15 * m.y) * step(m.y, 0.13);
			vec2 lf = (m - vec2(px, 0.24)) / mix(vec2(0.10, 0.19), vec2(0.17, 0.13), hash(id + 24.0));
			float leafy = step(length(lf) + 0.13 * sin(atan(lf.y, lf.x) * (6.0 + floor(5.0 * hash(id + 25.0))) + pick * 9.0), 0.86);
			vec3 stuff = mix(mix(INK, vec3(0.30, 0.44, 0.50), 0.55), mix(INK, vec3(0.34, 0.50, 0.30), 0.62), leafy);
			float have = clamp(jar * step(0.45, pick) * step(pick, 0.85) + (pot + leafy) * step(pick, 0.55), 0.0, 1.0);
			mirror = mix(mirror, mix(stuff * 0.72, sky_in, 0.08 + 0.22 * sheen), have * 0.72 * close_w);
			vec2 fe = min(f, 1.0 - f) * vec2(1.1, 1.4);
			mirror *= 1.0 - 0.45 * (1.0 - smoothstep(0.010, 0.050, min(fe.x, fe.y))) * close_w;
		}
#endif
		emission = mirror;
		vec3 glow = lit_col * mix(1.0, 0.62 * fold, drape);
		glow *= mix(vec3(1.0), vec3(0.80, 0.70, 0.86), step(0.7, hash(id + vec2(1.0, 9.0))));
		glow *= mix(0.78, 1.10, smoothstep(0.0, 0.9, f.y)) * (0.92 + 0.10 * dirt.g);
		emission = mix(emission, glow, on * smoothstep(0.35, 0.6, g_night));
		col = vec3(0.0);
	} else if (pattern == 9) {
		// 油毡屋顶：一卷卷搭着，面上是砂，搭头一道深线
		g = grain_at(uv, vec2(1.2), G_ASPHALT);
		float row = fract(uv.y / cell.y);
		col *= 1.0 + (g.b - 0.5) * 1.6;
		col *= 1.0 - 0.14 * step(0.6, hash(vec2(floor(uv.y / cell.y), floor(uv.x / 2.7))));
		col = mix(col, INK, 0.7 * stroke(min(row, 1.0 - row) * cell.y, 0.03, aa));
		nn = (g.rg * 2.0 - 1.0) * 0.6;
	} else if (pattern == 11) {
		// 瓦：一道道圆的瓦垄，一片压一片；几片颜色不一样，檐上长青苔
		float w = uv.x / cell.x;
		float row = fract(uv.y / cell.y);
		float near = clamp(cell.x / (aa * 5.0), 0.0, 1.0);
		g = grain_at(uv, vec2(1.1), G_STONE);
		float rnd = hash(floor(vec2(w, uv.y / cell.y)));
		float show = mix(0.35, 1.0, smoothstep(0.50, 0.72, broad.b * 0.6 + dirt.r * 0.4));   // 屋顶也一样：大片只见瓦垄，几处才看得出一片片
		col *= 1.0 + (g.b - 0.5) * 2.0 * show;
		col *= 1.0 + (rnd - 0.5) * 0.26 * near * show;
		col *= 1.0 - 0.30 * smoothstep(0.35, 0.85, abs(fract(w) - 0.42) * 2.0) * near * mix(0.6, 1.0, show);
		col = mix(col, INK, 0.60 * stroke(min(row, 1.0 - row) * cell.y, 0.03, aa) * show);
		col = mix(col, vec3(0.33, 0.38, 0.24), 0.5 * step(0.84, dirt.r) * step(0.4, dirt.b));
		nn = (g.rg * 2.0 - 1.0) * 0.6;
		nn.x += (fract(w) - 0.42) * 0.9 * near;
#ifdef BOOK
		if (UV.x < -0.5) {
			// 檐口的瓦头（town_house.gd 的 _tile_edge）：圆瓦当一圈凸边、心里一颗钉，两个当中垂一片尖的滴水，空处是檐底下的黑
			float t = -UV.x - 1.0;
			float f = fract(t + 0.5) - 0.5;
			vec2 q = vec2(f * 0.27, (UV.y - 0.62) * 0.16);
			float d = length(q);
			vec2 z = vec2((0.5 - abs(f)) * 0.27, UV.y * 0.16);
			float ae = max(fwidth(d), 0.0004);
			float disc = 1.0 - smoothstep(0.058 - ae, 0.058 + ae, d);
			float drop = (1.0 - smoothstep(0.074 - ae, 0.074 + ae, z.x)) * smoothstep(-ae, ae, z.y - 0.012 - z.x * 0.62) * (1.0 - smoothstep(0.094, 0.098, z.y));
			float ring = smoothstep(0.040, 0.044, d) * disc;
			float boss = 1.0 - smoothstep(0.012, 0.016, d);
			vec3 head = col_a * (1.16 + 0.30 * (hash(vec2(floor(t + 0.5), 4.0)) - 0.5));
			col = mix(col_a * 0.44, head * mix(0.84, 1.06, smoothstep(0.0, 0.09, z.y)), drop);
			col = mix(col, head * (0.84 + 0.34 * max(ring, boss)), disc);
			nn = (disc > 0.5 ? q / 0.058 * (ring * 1.1 + boss * 1.5) : vec2(0.0)) * clamp(0.004 / ae, 0.0, 1.0);
			relief = 1.0;
		}
#endif
	} else if (pattern == 12) {
		// 书包帆布：磨白的几块
		g = grain_at(uv, vec2(0.35), G_CANVAS);
		col *= 0.92 + (g.b - 0.5) * 1.6;
		col += vec3(0.09, 0.08, 0.06) * step(0.70, dirt.g);
		nn = (g.rg * 2.0 - 1.0) * 0.8;
	} else {
		col *= COLOR.rgb;
		float hard = 1.0 - step(0.6, rough);   // 漆面、搪瓷、铁；别的是纸、布、菜、果子
		if (hard > 0.5) {
			g = grain_at(uv, vec2(0.9), G_ENAMEL);
			col *= 1.0 + (g.b - 0.5) * 1.1;
			col *= mix(0.955, 1.025, dirt.g);
			col = mix(col, col * 0.45 + vec3(0.05, 0.03, 0.02), g.a * 0.7);
			nn = (g.rg * 2.0 - 1.0) * 0.7;
			// 镀铬、不锈钢、漆面：斜着一刀亮，边是虚的
			float gloss = step(rough, 0.36);
			float ray2 = fract((uv.x + uv.y * 0.6) * 0.9 + wpos.z * 0.3);
			float slash = smoothstep(0.58, 0.64, ray2) - smoothstep(0.76, 0.80, ray2);
			col = mix(col, mix(col, PAPER, 0.42), gloss * slash * (0.55 + 0.45 * dirt.r));
		} else {
			g = grain_at(uv, vec2(1.1), G_STONE);
			col *= 1.0 + (g.b - 0.5) * 0.9;
			col *= mix(0.95, 1.03, dirt.g);
			nn = (g.rg * 2.0 - 1.0) * 0.35;
		}
		worn = 1.0;
	}
	float still = pattern == 8 ? 0.0 : hush(wpos);
	vec3 plain = (pattern == 7 ? mix(col_a, col_b, 0.45) : mix(col_a, col_b, pattern == 1 || pattern == 4 || pattern == 10 ? 0.16 : 0.0)) * mix(0.92, 1.04, broad.r);
	if (pattern == 0) plain *= COLOR.rgb;
	col = mix(col, plain, still * (pattern == 7 ? 0.45 : 1.0));
	nn *= 1.0 - still;
	float out_k = dry_n > 0 ? outdoor(wpos + wnrm * 0.06) : 1.0;   // 往面外挪一点再问：天花板、后墙正好贴着盒子的面，原地问是一条一条忽里忽外的横纹
	in_room = 1.0 - out_k;
	vec3 bn = wnrm;
	// 盒子的边角：倒了一点圆角，朝着光的那条边亮；常碰的地方磨出一道浅的
	if (worn > 0.0 && UV.x > 3.5) {
		vec2 sz;
		vec3 ds;
		vec3 dt;
		vec2 e = rim_dist(UV, wpos, sz, ds, dt);
		float small = min(sz.x, sz.y);
		float w = clamp(small * 0.10, 0.004, 0.012);
		float mild = pattern == 0 || pattern == 4 || pattern == 10 ? 1.0 : 0.0;
#ifdef BOOK
		if (mild < 0.5) {
			w = clamp(small * 0.10, 0.006, 0.020);      // 砖石抹灰的角磨得更圆，还磕掉几处
			e += (dirt.b - 0.55) * 0.022 * step(0.10, small);
			if (floor_face && small > 0.75) worn = 0.0;      // 铺地的大板子不描边
		}
#endif
		vec2 k = (1.0 - smoothstep(vec2(w * 0.4), vec2(w * 1.6), e)) * clamp(w * 1.5 / aa, 0.0, 1.0) * step(0.03, small) * step(0.01, worn);
		bn += (ds * k.x + dt * k.y) * 0.75;
		rim = max(k.x, k.y) * worn;
		col = mix(col, col * 1.18 + 0.045, rim * smoothstep(0.35, 0.75, dirt.b) * 0.8);
		// 面里头也不是一块死色：越靠底下越沉
		if (mild > 0.5 && !floor_face && small > 0.12) {
			col *= mix(0.86, 1.03, smoothstep(0.0, 0.7, UV.y - 4.0));
		}
	}
	// 墙根：潮气往上返，边是洇开的；窗台、檐口底下淌下来的水印
	if (!floor_face && grime > 0.05 && pattern != 8) {
		float h = wpos.y - ground_y;
		float damp = (1.0 - smoothstep(0.0, 0.30 + 0.55 * dirt.r, h)) * step(-0.05, h);
		col *= 1.0 - (0.16 + 0.26 * grime) * damp;
		col *= 1.0 - 0.34 * (1.0 - smoothstep(0.0, 0.10, h)) * step(-0.05, h);
		col *= 1.0 - 0.17 * grime * (1.0 - still) * smoothstep(0.76, 0.96, dirt.a) * (1.0 - in_room);
	}
	bn = normalize(bn + (tu * nn.x + tv * nn.y) * mix(0.55, 1.0, clamp(relief, 0.0, 1.0)));
	// 背光的那一块也有高低：朝上的接着天光亮一点，缝里暗
	col *= 1.0 + 0.40 * clamp(bn.y - wnrm.y, -0.6, 0.6);
	col *= 1.0 - cut;
	// 屋里不淋雨也不积雪
	float up = step(0.7, wnrm.y);
	// 下雨：地面压到墨，水洼一块块映着天
	float wet = g_wet * out_k;
	col *= 1.0 - wet * (0.10 + 0.18 * up);
	float level = step(0.97, wnrm.y) * (roam() ? 1.0 : step(-20.0, wpos.z));  // 远山、斜坡上不积水
	float pool_n = wet * level > 0.0 ? grain_at(wpos.xz + 3.0, vec2(9.0, 3.1), G_DIRT).r : 0.0;
	float pool = step(0.60, pool_n);
	float drip = 0.0;          // 雨点打出来的圈
	vec3 sheet = sky_tint * mix(0.86, 0.60, g_night);
	puddle = wet * step(0.97, wnrm.y) * mix(0.35, 1.0, pool);  // 只有平地映得出灯，斜的瓦顶不映
	if (wet * pool > 0.0) {
		// 水洼：剪出来的一片天，边上一道亮，里头横着几条淡的水光，雨点打出一圈圈
		vec2 rp = wpos.xz * vec2(2.2, 2.6);
		vec2 rc = floor(rp);
		float life = fract(TIME * 1.1 + hash(rc) * 7.0);
		float rd = length(fract(rp) - 0.5 - (vec2(hash(rc + 3.0), hash(rc + 5.0)) - 0.5) * 0.3);
		float ring = step(abs(rd - life * 0.32), 0.02) * step(life, 0.8);
		float band = step(0.62, noise(vec2(wpos.x * 0.7, wpos.z * 9.0)));
		vec3 sky_c = sky_tint * mix(0.86, 0.60, g_night);
		sky_c = mix(sky_c, sky_tint, band * 0.45);
		drip = ring;
		sheet = sky_c;
	}
	if (wet * level > 0.0) {
		// 湿透的地是一面暗镜子：水洼里照得清楚，别处只有一层影子
		float deep = smoothstep(0.52, 0.64, pool_n);
		float shine = wet * mix(roam() ? 0.30 + 0.16 * g_night : 0.30, 0.74, deep);
		vec3 seen = sheet;
		if (mirror_on > 0.5 && stage_of(wpos).z > (roam() ? -30.0 : -6.0)) {
			float wob = (noise(vec2(wpos.x * 1.3, wpos.z * 11.0 + TIME * 0.35)) - 0.5) * 0.10;
			seen = wet_mirror(wpos, CAMERA_POSITION_WORLD, PROJECTION_MATRIX * VIEW_MATRIX, wob) * mix(0.92, 0.82, g_night);
			seen = mix(seen, sky_tint, 0.16 * (1.0 - g_night));
			if (roam()) seen = min(seen + (seen * smoothstep(0.16, 0.5, max(seen.r, max(seen.g, seen.b))) * 0.8 + sky_tint * (0.10 + 0.55 * pow(1.0 - clamp(normalize(CAMERA_POSITION_WORLD - wpos).y, 0.0, 1.0), 4.0))) * g_night, mix(vec3(1.0), vec3(0.62, 0.58, 0.52), g_night));      // 四面走的雨夜：灯和招牌在地上拖得更亮，黑的地方也有一层天色
		}
		seen = mix(seen, PAPER, drip * 0.34 * (1.0 - g_night * 0.6));
		col *= 1.0 - shine;
		emission = mix(emission, seen, shine);
	}
	// 积雪：朝上的面盖成纸白，边缘是剪出来的；雪面有起伏，低处发蓝
	if (g_snow > 0.0) {
		float snow = g_snow * out_k * step(0.6, wnrm.y) * step(0.62 - g_snow * 0.55, dirt.g);
		vec3 snow_col = mix(vec3(0.86, 0.90, 0.97), vec3(0.97, 0.975, 0.98), smoothstep(0.1, 0.8, dirt.r * 0.7 + broad.g * 0.3));
		snow_col *= mix(vec3(1.0), vec3(0.74, 0.78, 0.90), g_night);   // 灯底下的雪不能是一块死白：亮的地方留给脸
		if (wpos.z < -29.0 && !roam()) {
			// 远山的雪：碎斑放到远处像脏点子，改成山脚一道道露出来的山色，雪也灰蓝一档，和地面、和天都分得开
			float bare = noise(vec2(wpos.x * 0.22 + wpos.z * 0.05, wpos.y * 1.5)) + 0.30 * (1.0 - smoothstep(0.0, 5.0, wpos.y));
			snow = g_snow * out_k * step(0.35, wnrm.y) * step(bare, 0.74);
			snow_col = vec3(0.74, 0.80, 0.88);
		}
		else if (wnrm.y > 0.6) {
			// 雪薄的地方不是露个黑窟窿：踩实了、化了一半，灰蓝的一层，底下的料子隐约看得见
			float thin = g_snow * out_k * (1.0 - snow);
			col = mix(col, vec3(0.79, 0.84, 0.92) * mix(vec3(1.0), vec3(0.80, 0.84, 0.92), g_night) * (0.93 + 0.10 * dirt.b), thin * 0.88);
		}
		col = mix(col, snow_col, snow);
		emission *= 1.0 - snow;
		bn = normalize(mix(bn, wnrm, snow * 0.8));
	}
#ifdef BOOK
	// 「现在」的夜里（town_year.gd）：发光写成负数的料，光从自己的颜色里来。素色的是灯箱，整块透亮；
	// 抹灰的墙是墙脚一排埋地灯往上打，一瓣一瓣（一块多大那两格写隔几米一盏、打多高）。
	// 小于 -2 的是从前的院墙：墙头隔九米一只灯泡往下照（灯泡在 town_year.gd 的 _wall_bulbs）
	if (emit < 0.0) {
		float k = -emit * smoothstep(0.35, 0.75, g_night);
		if (emit < -2.0) {
			float down = 2.02 - (wpos.y - ground_y);
			float a = abs(fract(uv.x / 9.0) - 0.5) * 9.0;
			float w = 0.16 + 0.95 * max(down, 0.0);
			k = (-emit - 2.0) * smoothstep(0.35, 0.75, g_night) * step(0.0, down) * (1.0 - smoothstep(0.1, 2.3, down));
			k *= floor_face ? 0.0 : 0.6 * (1.0 - smoothstep(w * 0.70, w, a)) + 0.4 * (1.0 - smoothstep(w * 0.38, w * 0.50, a));
		} else if (pattern == 6 || pattern == 2) {
			if (pattern == 2) cell = vec2(3.6, 7.0);      // 石头墙的格子是石头多大，灯的远近写死
			float h = max(wpos.y - ground_y - 0.30, 0.0);
			float a = abs(fract(uv.x / cell.x) - 0.5) * cell.x;
			float w = 0.34 + 0.74 * h / max(cell.y / 2.5, 1.0);      // 打得高的，光束也收得窄
			float fall = 1.0 - smoothstep(0.0, cell.y, h);
			k *= floor_face ? 0.0 : (0.58 * (1.0 - smoothstep(w * 0.72, w, a)) + 0.42 * (1.0 - smoothstep(w * 0.34, w * 0.52, a))) * fall * fall;
		}
		emission += col * emit_col * k;
	}
#endif
	bump = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	float air = haze_at(wpos) * (1.0 - 0.6 * in_room);  // 玻璃的底色是黑的，靠 emission 上色
	col = mix(col, HAZE, air * (pattern == 8 ? 0.0 : 1.0));
	emission = mix(emission, HAZE * step(0.001, dot(emission, emission)), air * (1.0 - g_night) * 0.8);
	ALBEDO = mix(grouped(col, wpos), col, keep) * (1.0 - step(0.5, emit) * step(0.4, g_night));
	ROUGHNESS = 1.0;
	EMISSION = emission + emit_col * clamp(emit, 0.0, 1.0) * smoothstep(0.25, 0.55, g_night);
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}
