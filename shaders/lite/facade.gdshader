shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Fachadas de la edición Baja: ventanas y escaparates calculados, que reflejan el cielo, y zócalo más oscuro.
global uniform float night;
global uniform float wetness;
varying flat vec2 info;
varying float up;
varying vec3 wn;
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lite/env.gdshaderinc"
void vertex() { info = UV2; up = NORMAL.y; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
float band(float x, float a, float b, float w) { return clamp((x - a) / w + 0.5, 0.0, 1.0) * clamp((b - x) / w + 0.5, 0.0, 1.0); }
void fragment() {
	vec3 col = COLOR.rgb;
	if (info.x > 0.0) {
		float st = floor(info.y), shop = 1.0 - step(4.4, UV.y);
		vec2 g = mix(vec2(UV.x / 3.2, (UV.y - 4.4) / 3.45), vec2(UV.x / 6.4, UV.y / 4.4), shop);
		vec2 f = fract(g), aa = fwidth(vec2(UV.x / 3.2, UV.y / 3.45)) + 0.002;
		vec4 w = st < 0.5 ? vec4(0.27, 0.73, 0.24, 0.80) : (st < 1.5 ? vec4(0.03, 0.97, 0.34, 0.86) : (st < 2.5 ? vec4(0.02, 0.98, 0.05, 0.97) : vec4(0.14, 0.86, 0.10, 0.92)));
		w = mix(w, vec4(0.05, 0.95, 0.06, 0.74), shop);
		float m = mix(band(f.x, w.x, w.y, aa.x) * band(f.y, w.z, w.w, aa.y), (w.y - w.x) * (w.w - w.z), clamp(max(aa.x, aa.y) * 1.6 - 0.6, 0.0, 1.0));
		m *= step(UV.y, info.x - 0.9) * step(0.0, UV.y);
		float h = fract(sin(dot(floor(g), vec2(12.99, 78.23)) + info.y * 40.0) * 43758.5);
		vec3 v = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz, r = reflect(v, normalize(wn + vec3(0.0, (h - 0.5) * 0.06, 0.0)));
		float k = 1.0 - clamp(abs(dot(v, wn)), 0.0, 1.0); k *= k * k;
		col *= mix(0.70, 1.0, clamp(UV.y * 0.11, 0.0, 1.0)) * (1.0 - 0.22 * band(f.y, w.w, w.w + 0.05, aa.y) * (1.0 - shop));
		col = mix(col, mix(vec3(0.020, 0.030, 0.038), vec3(0.055, 0.075, 0.085), h), m);
		float lit = night * mix(step(0.58, h), step(0.25, h), shop);
		EMISSION = m * (env_of(r, 0.34) * (0.16 + 0.60 * k) + vec3(1.0, 0.72, 0.42) * lit * mix(0.55, 1.1, shop));
	}
	else col = mix(col, s_snow(0.5, 0.5), 0.92 * season.w * step(0.6, up));
	ALBEDO = col;
}
