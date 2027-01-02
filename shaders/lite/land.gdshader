shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D grass_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform bool far = false;
uniform int kind = 0;
uniform vec4 cerca = vec4(0.0);
varying vec2 wp;
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
void vertex() {
	if (far) {
		vec2 a = min(VERTEX.xz - cerca.xy, cerca.zw - VERTEX.xz);
		VERTEX.y -= 60.0 * step(kind == 0 ? 90.0 : 24.0, min(a.x, a.y));
	}
	wp = VERTEX.xz;
}
void fragment() {
	vec3 c;
	float b = texture(noise, wp * 0.004).r;
	if (kind == 1) c = mix(vec3(0.12), s_snow(b, 0.5), 0.85 * snow_road);
	else if (kind == 2) c = mix(vec3(0.24, 0.235, 0.22), s_snow(b, 0.5), 0.45 * season.w);
	else {
		c = texture(grass_a, wp * 0.16).rgb * mix(vec3(0.95, 0.98, 0.8), vec3(1.5, 1.2, 0.8), COLOR.b * step(0.5, b));
		float l = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c, l * vec3(0.72, 1.24, 0.34), 0.45 * season.x);
		c = mix(c, l * vec3(1.8, 1.45, 0.75), 0.45 * season.y);
		c = mix(c, l * vec3(1.45, 1.12, 0.60), 0.45 * season.z);
		vec3 can = mix(vec3(0.05, 0.075, 0.03), vec3(0.17, 0.075, 0.018), season.z * smoothstep(0.35, 0.6, texture(noise, wp * 0.013).b));
		c = mix(c, mix(can, vec3(0.24, 0.25, 0.27), season.w * 0.8), COLOR.r * 0.8);
		c = mix(c, vec3(0.24, 0.22, 0.20), COLOR.a * 0.8);
		c = mix(c, vec3(0.48, 0.42, 0.31), COLOR.g);
		c *= 0.72 + 0.6 * b;
		c = mix(c, s_snow(b, 0.5), 0.92 * season.w * (1.0 - 0.75 * COLOR.a) * (1.0 - 0.5 * COLOR.g) * (1.0 - (far ? 0.5 : 0.15) * COLOR.r));
	}
	ALBEDO = c;
	if (!far) EMISSION = c * lamp_of(wp);
}
