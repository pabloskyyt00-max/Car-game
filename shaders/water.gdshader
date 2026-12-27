shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float rain;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.02, 0.11, 0.17);
uniform vec3 shallow : source_color = vec3(0.07, 0.28, 0.33);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}
vec2 wave(vec2 p) { return vec2(texture(noise, p).r, texture(noise, p + 0.37).g) - 0.5; }
void fragment() {
	float d = -VERTEX.z;
	vec2 p = wp.xz;
	vec2 n = wave(p * 0.011 + TIME * vec2(0.006, 0.004)) + wave(p.yx * 0.037 - TIME * vec2(0.013, 0.009)) * 0.8 + wave(p * 0.16 + TIME * vec2(0.03, -0.02)) * 0.5 * clamp(1.0 - d / 260.0, 0.0, 1.0);
	float crest = smoothstep(0.34, 0.5, n.x + n.y) * clamp(1.0 - d / 700.0, 0.0, 1.0);
	ALBEDO = mix(mix(deep, shallow, clamp(0.4 + n.x, 0.0, 1.0)), vec3(0.75), crest * 0.35);
	ROUGHNESS = mix(0.07, 0.30, clamp(d / 1500.0 + rain * 0.4, 0.0, 1.0));
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(0.5 + n * mix(0.34, 0.10, clamp(d / 900.0, 0.0, 1.0)), 1.0);
}
