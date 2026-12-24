shader_type spatial;
render_mode cull_disabled, depth_draw_never;
stencil_mode read, compare_equal, 7;
// 透过刘海的那一遍，见 anime_over.gdshaderinc
#define OVER
#include "anime_white.gdshaderinc"
