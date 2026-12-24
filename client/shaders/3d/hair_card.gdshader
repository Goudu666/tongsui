shader_type spatial;
// 发片第一遍：过半的 alpha 当实的画，写深度，投影子。说明见 hair_card.gdshaderinc。
render_mode cull_disabled, diffuse_lambert;
stencil_mode write, compare_always, 7;  // 挡在最前头的是头发：眼睛从这儿透出来，见 anime_over.gdshaderinc
#include "res://shaders/3d/hair_card.gdshaderinc"
