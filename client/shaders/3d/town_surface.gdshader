shader_type spatial;
// 四面走的街用的料：砖、灰、瓦、木头、玻璃、漆面几十样并成一份，一块地一次画完（town_kit.gd 的 _page、docs/TOWN3D.md「给手机省」）。
render_mode specular_disabled;

#define BOOK
#include "surface_body.gdshaderinc"
