shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D grass_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform bool far = false;
uniform int kind = 0;
uniform vec4 cerca = vec4(0.0);
varying vec2 wp;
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
	if (kind == 1) c = vec3(0.12);
	else if (kind == 2) c = vec3(0.24, 0.235, 0.22);
	else {
		c = texture(grass_a, wp * 0.16).rgb * mix(vec3(0.95, 0.98, 0.8), vec3(1.5, 1.2, 0.8), COLOR.b * step(0.5, b));
		c = mix(c, vec3(0.05, 0.075, 0.03), COLOR.r * 0.8);
		c = mix(c, vec3(0.24, 0.22, 0.20), COLOR.a * 0.8);
		c = mix(c, vec3(0.48, 0.42, 0.31), COLOR.g);
		c *= 0.72 + 0.6 * b;
	}
	ALBEDO = c;
}
