shader_type spatial;
render_mode cull_disabled;
// 眼睛睁开、没被眼皮挡住的地方记个号（脸先画，头发后画，见 figure3d.gd 的 render_priority）：透过刘海只透这一块，闭着眼不会透出眼珠
stencil_mode write, compare_always, 7;
#include "anime_white.gdshaderinc"
