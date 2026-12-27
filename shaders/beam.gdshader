shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Haz de un foco de escenario: se apaga hacia abajo y en los bordes. UV.y: 0 arriba, 1 abajo.
uniform vec3 color = vec3(1.0, 0.9, 0.75);
uniform float power = 0.10;
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	ALBEDO = color * power * edge * pow(1.0 - UV.y, 1.6);
}
