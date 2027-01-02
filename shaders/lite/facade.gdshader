shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Fachadas de la edición Baja: ventanas y escaparates calculados, que reflejan el cielo, y zócalo más oscuro.
global uniform float night;
global uniform float wetness;
varying flat vec2 info;
varying float up;
varying vec3 wn;
varying vec3 wp;
#include "res://shaders/room.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lite/env.gdshaderinc"
void vertex() { info = UV2; up = NORMAL.y; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float band(float x, float a, float b, float w) { return clamp((x - a) / w + 0.5, 0.0, 1.0) * clamp((b - x) / w + 0.5, 0.0, 1.0); }
void fragment() {
	vec3 col = COLOR.rgb, side = room_side(wn, wp, UV.x);
	float px = fwidth(UV.x) + fwidth(UV.y);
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
		vec3 in_ = vec3(0.62);
		if (shop > 0.5 && m > 0.01) in_ = room_of(vec2(f.x * 6.4, UV.y), vec3(6.4, 3.5, 4.2 + 3.5 * h), vec3(dot(v, side), v.y, -dot(v, wn)), h, 1.0, smoothstep(0.10, 0.36, px));
		EMISSION = m * (env_of(r, 0.34) * (0.16 + 0.60 * k) + in_ * (mix(vec3(1.0, 0.72, 0.42), vec3(0.80, 0.90, 1.0), step(0.80, fract(h * 9.0))) * lit * mix(0.9, 1.9, shop) + (1.0 - night) * 0.10 * shop));
		float sign_ = shop * step(0.0, UV.y) * band(f.x, 0.05, 0.95, aa.x) * band(f.y, 0.79, 0.93, aa.y) * step(0.3, fract(h * 5.0));
		vec3 hue = rm_c(fract(h * 23.0), 0.65);
		col = mix(col, hue * 0.30 + 0.02, sign_);
		EMISSION += sign_ * night * mix(hue, vec3(1.0, 0.92, 0.8), 0.25) * 0.75;
	}
	else col = mix(col, s_snow(0.5, 0.5), 0.92 * season.w * step(0.6, up));
	ALBEDO = col;
	if (info.x > 0.0 && UV.y < 12.0) EMISSION += col * lamp_of(wp.xz) * 0.8 * (1.0 - smoothstep(3.0, 12.0, UV.y));
}
