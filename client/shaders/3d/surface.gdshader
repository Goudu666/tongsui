shader_type spatial;
// 场景的料，一样料一份材质（set3d._mat）。画法全在 surface_body.gdshaderinc；四面走的街把几十样料并成一份，用的是 town_surface.gdshader。
render_mode specular_disabled;

#include "surface_body.gdshaderinc"
