shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
global uniform float wetness;
uniform sampler2D tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec2 wp;
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lite/env.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
#define LN(q, c, w) clamp((w - abs((q) - (c))) / aa + 0.5, 0.0, 1.0)
void fragment() {
	float u = UV.x, s = UV.y, hw = UV2.y, t = UV2.x, a = abs(u), aa = fwidth(u) + 0.001;
	float paint = 0.0;
	if (t > 9.5) paint = LN(a, hw - 0.33, 0.10);
	else if (t > 8.5) paint = step(0.25, u) * step(u, hw - 0.3);
	else if (t > 7.5) paint = LN(a, hw - 1.1, 0.2) + LN(a, 0.0, 0.3) * step(fract(s / 50.0), 0.6);
	else if (t > 6.5) paint = step(0.25, -u) * step(-u, hw - 0.3);
	else if (t > 5.5) paint = step(0.5, fract(u + 0.25)) * step(a, hw - 0.4);
	else if (t > 3.5) paint = LN(a, hw - 0.33, 0.08) + LN(a, 0.0, 0.07) * step(fract(s / 7.0), 0.4);
	else if (t > 2.5) paint = LN(a, 1.24, 0.09) + LN(a, 8.66, 0.10) + LN(a, 4.96, 0.08) * step(fract(s / 13.0), 0.42);
	else if (t > 1.5) paint = LN(a, 0.16, 0.07) + LN(a, 3.7, 0.08) * step(fract(s / 7.0), 0.42);
	else if (t > 0.5) paint = LN(a, 0.0, 0.07) * step(fract(s / 7.0), 0.42);
	ALBEDO = mix(texture(tex_a, wp * 0.16).rgb * (0.85 + 0.7 * texture(noise, wp * 0.013).r), vec3(0.68), clamp(paint, 0.0, 1.0)) * mix(1.0, 0.5, wetness * (1.0 - step(abs(UV2.x - 3.25), 0.1)));
	if (season.w > 0.5 && abs(t - 3.25) > 0.1 && (t < 7.5 || t > 8.5)) ALBEDO = mix(ALBEDO, s_snow(0.5, 0.5) * 0.92, max(step(hw - 0.55, a) * step(hw, 19.9) * 0.8, 0.9 * snow_road));
	if (season.z > 0.5 && t > 0.5 && a > hw - 0.7) ALBEDO = mix(ALBEDO, vec3(0.33, 0.16, 0.04), 0.35);
	vec3 v = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float k = 1.0 - clamp(-v.y, 0.0, 1.0); k *= k; k *= k;
	EMISSION = env_of(vec3(v.x, -v.y, v.z), 0.35) * k * k * mix(0.16, 0.95, wetness) * (1.0 - 0.8 * snow_road) + ALBEDO * lamp_of(wp);
}
