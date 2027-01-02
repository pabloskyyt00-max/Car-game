shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.05, 0.20, 0.28);
uniform vec3 shallow : source_color = vec3(0.16, 0.42, 0.50);
varying vec2 wp;
#include "res://shaders/lite/env.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec4 a = texture(noise, wp * 0.012 + TIME * vec2(0.006, 0.004));
	ALBEDO = mix(deep, shallow, a.r) * 0.6;
	vec3 v = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	vec3 n = normalize(vec3((a.g - 0.5) * 0.22, 1.0, (a.b - 0.5) * 0.22));
	float k = 1.0 - clamp(-dot(v, n), 0.0, 1.0); k *= k; k *= k;
	EMISSION = env_sky(reflect(v, n)) * (0.03 + 0.85 * k);
}
