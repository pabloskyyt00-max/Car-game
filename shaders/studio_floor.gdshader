shader_type spatial;
// Suelo del plató que se funde con el fondo por distancia. En WebGL la niebla de profundidad no lo oculta.
uniform vec3 back = vec3(0.030, 0.034, 0.042);
void fragment() {
	float k = clamp((length(VERTEX) - 5.0) / 17.0, 0.0, 1.0);
	k = 1.0 - pow(1.0 - k, 2.2);
	ALBEDO = vec3(0.0036, 0.0039, 0.0045) * (1.0 - k);
	SPECULAR = 0.35 * (1.0 - k);
	ROUGHNESS = mix(0.38, 1.0, k);
	EMISSION = back * k;
}
