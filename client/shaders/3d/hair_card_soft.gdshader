shader_type spatial;
// 发片第二遍：剩下的半透明边和单根细丝，盖在第一遍上头，不写深度，边就不锯齿。
render_mode cull_disabled, diffuse_lambert, blend_mix, depth_draw_never;
#define SOFT
#include "res://shaders/3d/hair_card.gdshaderinc"
