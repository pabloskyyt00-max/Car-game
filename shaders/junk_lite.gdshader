shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Coche de desguace de lejos: la malla ligera, aplastada, oxidada y con polvo. El alfa del vértice dice qué es (como en car_lite).
uniform vec3 color : source_color = vec3(0.5);
uniform float squash = 0.0;
uniform float rust = 0.4;
uniform float dust = 0.5;
uniform float sd = 0.0;
uniform float high = 1.4;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
void vertex() {
	lp = VERTEX; ln = NORMAL;
	if (squash > 0.0) {
		float w = sin(VERTEX.x * 7.0 + sd * 9.0) * cos(VERTEX.z * 5.0 + sd * 4.0);
		VERTEX.y = VERTEX.y * (1.0 - squash) + w * 0.05 * squash * smoothstep(0.2, high, VERTEX.y);
		VERTEX.x *= 1.0 + 0.07 * squash * sin(VERTEX.z * 3.0 + sd);
	}
}
void fragment() {
	float k = COLOR.a;
	vec3 a = abs(ln);
	vec2 uv = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec3 n = texture(noise, uv * 0.6 + sd).rgb, f = texture(noise, uv * 2.3 + sd).rgb;
	float paint = step(0.9, k), glass = step(0.7, k) * (1.0 - paint);
	vec3 c = COLOR.rgb * COLOR.rgb * mix(vec3(1.0), color, paint);
	if (glass > 0.5) c = mix(vec3(0.02), vec3(0.35), step(0.62, f.b) * 0.5);
	float ru = smoothstep(0.62 - rust * 0.5, 0.74 - rust * 0.45, n.g * 0.6 + n.r * 0.2 + f.r * 0.2) * (1.0 - glass);
	c = mix(c, mix(vec3(0.115, 0.036, 0.012), vec3(0.33, 0.12, 0.035), f.g), ru);
	float du = dust * clamp(0.35 + 0.5 * n.r + 0.4 * ln.y, 0.0, 0.9);
	c = mix(c, vec3(0.15, 0.115, 0.075), du);
	ALBEDO = c; METALLIC = 0.0; ROUGHNESS = mix(mix(0.45, 0.95, max(ru, du)), 0.2, glass * (1.0 - du)); SPECULAR = 0.4;
}
