shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, blend_mix;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
void vertex() {      // la profundidad de WebGL es menos precisa: se acerca un poco a la cámara para que no parpadee con el asfalto
	VERTEX = mix(VERTEX, (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz, 0.004);
}
#endif
void fragment() {
	float ar = fract(UV.y * 0.25);
	float chev = step(abs(UV.x - 0.5) * 0.6, ar) * step(ar, abs(UV.x - 0.5) * 0.6 + 0.42);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * chev * smoothstep(2.0, 9.0, -VERTEX.z) * (1.0 - smoothstep(110.0, 170.0, -VERTEX.z));
}
