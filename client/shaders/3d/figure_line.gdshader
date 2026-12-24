shader_type spatial;
// 人的描边，平时用的这份。写了 ALPHA 就排到不透明的后头画：引擎不再把它送进影子图白画一遍（一个人身上的影子原来有一半是它），
// 壳子藏在身子背后的那些也先被挡掉。画出来的和 figure_line_solid 一模一样，深度照写。
// 拍照的景深要在它画以前就读深度，那时候换 figure_line_solid（figure3d.gd 的 solid_lines）。
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_always;
#define LATE
#include "res://shaders/3d/figure_line.gdshaderinc"
