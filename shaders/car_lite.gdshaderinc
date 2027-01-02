// Coche en una sola malla. El alfa del vértice dice qué es: 1 pintura, .8 cristal, .6 faro, .4 luz de freno, .2 resto.
#include "res://shaders/livery.gdshaderinc"
uniform vec3 color : source_color = vec3(0.6, 0.02, 0.02);
uniform vec3 color_edge : source_color = vec3(0.2, 0.0, 0.02);
uniform float metallic = 0.4;
uniform float head = 0.0;
uniform float brake = 0.0;
varying vec3 lp;
varying vec3 ln;
varying vec3 lmp;
#include "res://shaders/lamp.gdshaderinc"
void vertex() { lp = VERTEX; ln = NORMAL; lmp = lamp_of((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz) * (0.30 + 0.70 * max((MODEL_MATRIX * vec4(NORMAL, 0.0)).y, 0.0)); }
void fragment() {
	float k = COLOR.a;
	float paint = step(0.9, k), glass = step(0.7, k) * (1.0 - paint);
	float wear = clamp((COLOR.r - COLOR.g) * 1.15, 0.0, 1.0) * paint, bare = 0.0;      // chapa arañada
	vec3 c = COLOR.rgb * COLOR.rgb;
	if (paint > 0.5) c = vec3(COLOR.r * COLOR.r);
	float hd = step(0.5, k) * step(k, 0.7), br = step(0.3, k) * step(k, 0.5);
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 pc = mix(color_edge, color, ndv);
	if (paint > 0.5) {
		if (pattern > 0) pc = livery(pc, lp, ln);
		vec4 ar = livery_art(lp, ln);
		pc = mix(pc, ar.rgb, ar.a);
		vec4 ad = livery_ads(lp, ln);
		pc = mix(pc, ad.rgb, ad.a);
		vec4 nb = livery_number(lp, ln);
		pc = mix(pc, nb.rgb, nb.a);
		if (wear > 0.02) {
			vec2 wq = abs(ln.x) > 0.6 ? lp.zy : (abs(ln.y) > 0.6 ? lp.zx : lp.xy);
			bare = smoothstep(0.80 - wear * 0.62, 0.86 - wear * 0.58, lv_n(wq * vec2(9.0, 70.0)) * 0.6 + lv_n(wq * vec2(37.0, 26.0)) * 0.4);
			pc = mix(pc, vec3(0.22), bare);
		}
	}
	ALBEDO = c * mix(vec3(1.0), pc, paint);
	METALLIC = metallic * 0.6 * paint * (1.0 - bare);
	ROUGHNESS = mix(mix(0.75, mix(0.24, 0.8, bare), paint), 0.08, glass);
	EMISSION = vec3(0.75, 0.86, 1.0) * hd * head + vec3(1.0, 0.02, 0.006) * br * brake + ALBEDO * lmp;
#ifdef LITE
	float kf = 1.0 - ndv; kf *= kf; kf *= kf;
	EMISSION += env_of((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz, 0.30) * (0.055 + 0.70 * kf) * max(paint * (1.0 - bare), glass * 1.3) * (0.4 + 0.6 * COLOR.r);
#endif
}
