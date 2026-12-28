shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/person.gdshaderinc"
void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.92;
}
