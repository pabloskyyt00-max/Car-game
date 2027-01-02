shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/person.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.92;
	EMISSION = tone * lamp_of((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz) * 0.55;
}
