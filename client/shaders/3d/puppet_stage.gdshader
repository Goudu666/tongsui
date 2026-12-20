shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float g_night;
#include "res://shaders/puppet_stage.gdshaderinc"

void vertex() {
	paper_pos = pose(VERTEX.xy, UV, TIME);
	VERTEX.xy = paper_pos;
}

void fragment() {
	ALBEDO = print_paper(paper_pos, COLOR.rgb, UV.x, g_night, TIME);
}
