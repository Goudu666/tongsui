shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 1;  // 盖掉头发记的号，见 anime_over.gdshaderinc
#include "anime_white.gdshaderinc"
