shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bare : source_color, filter_linear_mipmap, repeat_disable;      // el mismo árbol sin hojas
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 0.42;
uniform float bloom = 0.0;
uniform float snow = 0.0;
uniform bool billboard = false;
uniform float leafy = 0.0;
#include "res://shaders/season.gdshaderinc"
varying float vary;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vary = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	if (billboard) {
		vec3 d = CAMERA_POSITION_WORLD - o;
		vec3 r = normalize(vec3(d.z, 0.0, -d.x));
		float sc = length(MODEL_MATRIX[1].xyz);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(o + r * VERTEX.x * sc + vec3(0.0, VERTEX.y * sc, 0.0), 1.0)).xyz;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	bool naked = billboard && leafy > 0.5 && season.w > 0.5;
	vec4 t = naked ? texture(bare, UV) : texture(tex, UV);
	if (t.a < (naked ? 0.46 : cut)) discard;
	if (!naked && leafy > 0.5 && season.w > 0.5 && s_hash(floor(UV * 46.0) + floor(vary * 50.0)) > 0.30) discard;
	ALBEDO = mix(t.rgb, vec3(0.12 + 2.4 * dot(t.rgb, vec3(0.3, 0.6, 0.1))), bloom) * tint * mix(0.75, 1.1, vary);
	float l = dot(t.rgb, vec3(0.3, 0.6, 0.1)), r2 = fract(vary * 7.31);
	if (leafy > 0.5) {
		vec3 fall = mix(mix(vec3(1.05, 0.62, 0.10), vec3(1.0, 0.34, 0.05), smoothstep(0.15, 0.45, r2)), vec3(0.70, 0.13, 0.04), smoothstep(0.55, 0.9, r2));
		ALBEDO = mix(ALBEDO, fall * (0.025 + l * 1.15), season.z * mix(0.94, 0.35, step(0.88, vary)));
		ALBEDO = mix(ALBEDO, (0.06 + l * 1.45) * mix(vec3(1.0, 0.72, 0.80), vec3(0.98, 0.95, 0.92), step(0.5, r2)), season.x * step(0.76, vary));
		ALBEDO = naked ? mix(vec3(l), t.rgb, 0.6) * mix(0.75, 1.15, vary) : mix(ALBEDO, vec3(0.115, 0.095, 0.078) * (0.6 + l * 2.0), season.w * 0.9);
	}
	ALBEDO = mix(ALBEDO, vec3(0.44, 0.48, 0.55), season.w * (naked ? 0.35 : 1.0) * smoothstep(0.30, 0.85, vary * 0.25 + (1.0 - UV.y) * 0.45 + l * 1.5) * mix(0.85, 0.5, leafy));
	ALBEDO = mix(ALBEDO, vec3(0.40, 0.44, 0.50), snow * smoothstep(0.25, 0.75, vary * 0.3 + (1.0 - UV.y) * 0.4 + t.g * 0.8));
}
