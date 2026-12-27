shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float dirt = 0.0;
void fragment() { ALBEDO = mix(vec3(0.022), vec3(0.15, 0.12, 0.08), dirt * 0.6); }
