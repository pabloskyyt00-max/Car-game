shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
uniform float inside = 0.0;
uniform vec3 film : source_color = vec3(0.012, 0.016, 0.018);
uniform float tintv = 0.0;
varying vec3 lp;
varying vec3 ln;
#include "res://shaders/crack.gdshaderinc"
#include "res://shaders/lite/env.gdshaderinc"
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	ALBEDO = film; ROUGHNESS = 0.06; ALPHA = inside > 0.5 ? 0.05 : mix(0.62, 0.97, tintv);
	if (inside < 0.5) {
		float k = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0); k *= k; k *= k;
		EMISSION = env_of((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz, 0.30) * (0.08 + 0.70 * k);
	}
	if (cracked) {
		float k = crack(lp, normalize(ln));
		if (k < 0.0) discard;
		ALBEDO = mix(film, vec3(0.78, 0.84, 0.84), k);
		ALPHA = max(ALPHA, k * 0.85);
	}
}
