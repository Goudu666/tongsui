shader_type spatial;
render_mode cull_disabled, depth_draw_never;
stencil_mode read, compare_equal, 7;
// 透过刘海的那一遍，见 anime_over.gdshaderinc
#define OVER
#define FAINT 0.7  // 眼白在黑头发上太跳，比虹膜再淡一点
#include "anime_white.gdshaderinc"
