shader_type spatial;
// Sombra de contacto bajo el coche: la luz del cielo que el coche tapa. No depende de SSAO, así que existe en todas las calidades.
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
uniform float strength = 0.85;
uniform vec4 neon : source_color = vec4(0.0);      // luz de color bajo el coche
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
void vertex() {      // la profundidad de WebGL es menos precisa: se acerca un poco a la cámara para que no parpadee con el asfalto
	VERTEX = mix(VERTEX, (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz, 0.004);
}
#endif
void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	vec2 q = max(p - vec2(0.56, 0.74), 0.0) / vec2(0.44, 0.26);
	float d = clamp(1.0 - length(q), 0.0, 1.0);
	float k = d * d * (3.0 - 2.0 * d);
	float ring = k * (1.0 - smoothstep(0.55, 1.0, k)) * 3.2 * neon.a;
	ALBEDO = neon.rgb * ring * 1.6;
	ALPHA = clamp(max(k * strength, ring), 0.0, 1.0);
}
