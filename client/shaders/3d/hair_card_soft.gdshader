shader_type spatial;
// 发片第二遍：剩下的半透明边和单根细丝，盖在第一遍上头，不写深度，边就不锯齿。
render_mode cull_disabled, diffuse_lambert, blend_mix, depth_draw_never;
stencil_mode write, compare_always, 7;  // 挡在最前头的是头发：眼睛从这儿透出来，见 anime_over.gdshaderinc。只能在这一遍记，写进实的那一遍会让引擎把全场多画一回
#define SOFT
#include "res://shaders/3d/hair_card.gdshaderinc"
