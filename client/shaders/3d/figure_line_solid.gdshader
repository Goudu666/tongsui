shader_type spatial;
// 人的描边，算不透明的那份：拍照、剧情镜头有景深的时候用（见 figure_line.gdshader）。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
#include "res://shaders/3d/figure_line.gdshaderinc"
