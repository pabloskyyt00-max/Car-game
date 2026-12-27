shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float excitement = 0.0;
void fragment() { ALBEDO = COLOR.rgb; }
