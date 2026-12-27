shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
uniform float inside = 0.0;
uniform vec3 film : source_color = vec3(0.012, 0.016, 0.018);
uniform float tintv = 0.0;
void fragment() { ALBEDO = film; ROUGHNESS = 0.06; ALPHA = inside > 0.5 ? 0.05 : mix(0.62, 0.97, tintv); }
