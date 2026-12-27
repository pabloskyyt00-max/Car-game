shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
void fragment() { ALBEDO = mix(vec3(0.62), vec3(0.42, 0.02, 0.012), step(0.5, fract(UV.y / 3.2))); }
