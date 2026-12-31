shader_type spatial;
// 远处站着的人（place3d.bystander）：一张贴片，图是新画风的街坊拍下来的（tools/shots/crowd_atlas.gd）。
// 图里只留了衣褶的深浅，亮还是暗照这儿的太阳和灯来：站进雨棚的影子里就暗。
render_mode cull_disabled, specular_disabled;
#include "set_light.gdshaderinc"
#include "res://shaders/3d/own_depth.gdshaderinc"

uniform sampler2D sheet : filter_linear_mipmap;
uniform float lamp_k = 1.0;  // 灯照在人身上打几折：灯就在跟前、又调得很亮的地方（投胎那两扇门），脸会晒成一片
varying float dot_px;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	OWN_DEPTH
	vec4 t = texture(sheet, UV);
	if (t.a < 0.5) discard;
	// 和身后的墙归成一档：是一群人的影子，不跟前头的两个人抢
	ALBEDO = grouped(t.rgb * COLOR.rgb, at);
	ROUGHNESS = 1.0;
	dot_px = VIEWPORT_SIZE.y / 1080.0 * 5.0;
}

void light() {
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += lc * shadow_edge(ATTENUATION, FRAGCOORD.xy, dot_px);
	} else {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, lamp_lit(lc, 0.7, ATTENUATION, FRAGCOORD.xy, dot_px, 1.0) * lamp_k);
	}
}
