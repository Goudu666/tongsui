shader_type canvas_item;
uniform float night;
#include "res://shaders/puppet_stage.gdshaderinc"

void vertex() {
	paper_pos = pose(VERTEX, UV, TIME);
	VERTEX = paper_pos;
}

void fragment() {
	COLOR = vec4(print_paper(paper_pos, COLOR.rgb, UV.x, night, TIME), 1.0);
}
