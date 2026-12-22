// 场景的细纹（tools/art/build_grain.py 出的八层贴图）：surface 和 indoor 共用。
// 四个通道：RG 法线、B 深浅（0.5 是原色）、A 遮罩。脏那层（6）四个通道是四种大小的噪声，都摊匀在 0..1：门槛写 0.7 就占三成。
// 贴图在 set3d.gd 里设成着色器的默认贴图，各个材质不用自己给。
uniform sampler2DArray grain : filter_linear_mipmap_anisotropic, repeat_enable;

const float G_BRICK = 0.0;
const float G_PLASTER = 1.0;
const float G_STONE = 2.0;
const float G_ASPHALT = 3.0;
const float G_WOOD = 4.0;
const float G_ENAMEL = 5.0;
const float G_DIRT = 6.0;
const float G_CANVAS = 7.0;

// p 是面上的米数（v 往上），tile 是一格多少米
vec4 grain_at(vec2 p, vec2 tile, float layer) {
	return texture(grain, vec3(p.x / tile.x, -p.y / tile.y, layer));
}

// 盒子的面（kit3d.box_into 往 UV 里写了 4 + 面上的位置）：离最近的边多少米。sz 出这个面的长宽，dir 出往外指的世界方向
vec2 rim_dist(vec2 uv4, vec3 at, out vec2 sz, out vec3 ds, out vec3 dt) {
	vec2 st = uv4 - 4.0;
	vec3 px = dFdx(at);
	vec3 py = dFdy(at);
	vec2 sx = dFdx(uv4);
	vec2 sy = dFdy(uv4);
	float det = sx.x * sy.y - sy.x * sx.y;
	det = abs(det) < 1e-12 ? 1e-12 : det;
	ds = (px * sy.y - py * sx.y) / det;
	dt = (py * sx.x - px * sy.x) / det;
	sz = vec2(length(ds), length(dt));
	ds = ds / max(sz.x, 1e-5) * (st.x > 0.5 ? 1.0 : -1.0);
	dt = dt / max(sz.y, 1e-5) * (st.y > 0.5 ? 1.0 : -1.0);
	return min(st, 1.0 - st) * sz;
}
