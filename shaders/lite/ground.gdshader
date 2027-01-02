shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D grass_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;
uniform vec3 tint = vec3(1.0);
uniform vec3 rock_tint = vec3(1.0);
uniform float snow_line = 100000.0;
uniform float sand = 0.0;
varying vec2 wp;
varying float steep;
varying float high;
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; steep = 1.0 - NORMAL.y; high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec3 c = kind >= 4 ? texture(gravel_a, wp * 0.2).rgb * (kind == 4 ? 0.45 : 0.72) : kind == 2 ? texture(gravel_a, wp * 0.3).rgb : mix(texture(grass_a, wp * 0.16).rgb * tint, vec3(0.42, 0.31, 0.21), sand);
	c *= 0.72 + 0.6 * texture(noise, wp * 0.004).r;
	if (kind == 3) c = mix(mix(c, vec3(0.21, 0.20, 0.185) * rock_tint, smoothstep(0.10, 0.35, steep)), vec3(0.80, 0.83, 0.88), smoothstep(snow_line - 50.0, snow_line + 90.0, high) * (1.0 - smoothstep(0.42, 0.62, steep)));
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	if (kind < 4) c = mix(mix(mix(c, l * vec3(0.72, 1.24, 0.34), 0.4 * season.x), l * vec3(1.60, 1.24, 0.62), 0.55 * season.y), l * vec3(1.45, 1.12, 0.60), 0.45 * season.z);
	if (kind != 2) c = mix(c, s_snow(texture(noise, wp * 0.004).r, 0.5), season.w * (kind < 4 ? 0.90 : 0.40 + 0.4 * snow_road));
	ALBEDO = c;
	EMISSION = c * lamp_of(wp);
}
