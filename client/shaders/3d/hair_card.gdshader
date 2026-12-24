shader_type spatial;
// 发片第一遍：过半的 alpha 当实的画，写深度，投影子。说明见 hair_card.gdshaderinc。
render_mode cull_disabled, diffuse_lambert;
#include "res://shaders/3d/hair_card.gdshaderinc"
