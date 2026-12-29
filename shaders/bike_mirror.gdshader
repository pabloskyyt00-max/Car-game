shader_type spatial;
render_mode specular_schlick_ggx;
// Retrovisor de moto: el cristal va orientado hacia los ojos, así que refleja lo que viene por detrás y no el suelo.
void fragment() {
	ALBEDO = vec3(0.86, 0.87, 0.88);
	METALLIC = 1.0;
	ROUGHNESS = 0.02;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, 0.36, 0.0, 0.0)).xyz);
}
