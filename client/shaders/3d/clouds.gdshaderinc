// 天上的云：先画好的一张贴图（tools/art/build_clouds.py），天（ink_sky）直接铺，水（river_water）倒过来再铺一回。
// 三排：近处的大积云、天边的一溜小云、高处的鱼鳞云和卷云。贴图里存的是鼓起来的朝向，太阳走到哪儿就从哪儿照，颜色跟着时段走。
// 一排只查一回贴图。要用的着色器自己先写：cloud_tex、cloud_col、cloud_shadow、disc_col 这几个 uniform。

// 一排云。at 是天上的位置（x 往右，y 离地平线多高，正前方一米远处的米数），slip 往左挪了多少，span 一张贴图铺多宽，lift 云底多高，
// row 这一排在贴图里从哪到哪。返回颜色和盖住几成。sun 是日月在天上的位置，low 太阳多低（1 贴着天边：云是背光的，只亮一圈边）
vec4 cloud_row(sampler2D tex, vec2 at, float slip, float span, float lift, vec2 row, vec2 sun, float low, vec3 lit, vec3 shade, vec3 disc) {
	float tall = span * (row.y - row.x) * 0.375;           // 贴图宽是高的 2.667 倍
	float v = 1.0 - (at.y - lift) / tall;                  // 0 是这一排的顶
	float in_row = step(0.0, v) * step(v, 1.0);
	vec2 uv = vec2((at.x + slip) / span, mix(row.x, row.y, clamp(v, 0.0, 1.0)));
	// 四面的天转满一圈，横坐标从头跳到尾，正好跳整数张：把这一跳抹掉，不然那一列点查到最糊的一级，正南竖着一条细线
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	gx.x -= round(gx.x);
	gy.x -= round(gy.x);
	vec4 t = textureGrad(tex, uv, gx, gy);
	vec2 n = t.rg * 2.0 - 1.0;
	vec2 to = sun - at;
	float d = length(to * vec2(1.0, 1.3));
	vec2 l = normalize(mix(vec2(0.35 * clamp(to.x * 2.5, -1.0, 1.0), 0.85), to, low * 0.8) + vec2(0.0001));
	float k = (dot(n, l) * 0.85 + mix(0.42, 0.16, low)) * mix(0.35, 1.0, t.b);
	// 云是陪着的，不抢人：亮部和暗部之间慢慢过，差得也不大，只有顶上那一条是利落的（docs/SCENE_CRAFT.md「云」）
	vec3 c = mix(mix(lit, shade, 0.72), lit, smoothstep(-0.04, 0.62, k));
	// 顶上最亮的那一下：白天发白，夜里只比云亮一点（以前夜里也往白里提，满天白花花的，把星星和灯都比下去了）
	float day = smoothstep(0.25, 0.65, dot(lit, vec3(0.30, 0.56, 0.14)));
	c = mix(c, mix(lit, vec3(1.0), mix(0.10, 0.55, day) * (1.0 - low)), smoothstep(0.50, 0.95, k));
	// 挨着落日的云：薄的边上透亮一圈，越近越金
	float thin = 1.0 - smoothstep(0.25, 1.0, t.a * t.b);
	c = mix(c, disc, (0.30 + 0.70 * thin) * low * 0.85 * exp(-d * 3.4));
	return vec4(c, t.a * in_row);
}

const vec2 ROW_NEAR = vec2(0.0, 0.5);
const vec2 ROW_FAR = vec2(0.5, 0.75);
const vec2 ROW_HIGH = vec2(0.75, 1.0);
