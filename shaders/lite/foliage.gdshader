shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 0.42;
uniform float bloom = 0.0;
uniform float snow = 0.0;
uniform bool billboard = false;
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
	vec4 t = texture(tex, UV);
	if (t.a < cut) discard;
	ALBEDO = mix(t.rgb, vec3(0.12 + 2.4 * dot(t.rgb, vec3(0.3, 0.6, 0.1))), bloom) * tint * mix(0.75, 1.1, vary);
	ALBEDO = mix(ALBEDO, vec3(0.40, 0.44, 0.50), snow * smoothstep(0.25, 0.75, vary * 0.3 + (1.0 - UV.y) * 0.4 + t.g * 0.8));
}
