shader_type spatial;
render_mode specular_disabled;
uniform float excitement = 0.35;
varying flat vec3 shirt;
varying flat vec3 skin;
varying flat vec3 pants;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() {
	float id = INSTANCE_CUSTOM.x * 97.0;
	float a = h1(id), b = h1(id + 1.3), c = h1(id + 2.7);
	vec3 pal = 0.5 + 0.5 * cos(TAU * (a + vec3(0.0, 0.33, 0.67)));
	shirt = b < 0.30 ? vec3(0.72) * (0.5 + 0.5 * c) : (b < 0.5 ? vec3(0.05, 0.055, 0.07) : (b < 0.68 ? vec3(0.55, 0.09, 0.035) : pal * 0.45));
	skin = mix(vec3(0.62, 0.40, 0.28), vec3(0.16, 0.085, 0.055), c * c);
	pants = mix(vec3(0.035, 0.05, 0.10), vec3(0.22, 0.19, 0.15), step(0.6, a));
	float t = TIME * (1.6 + a) + id;
	float up = smoothstep(0.55, 0.95, sin(TIME * 0.35 + b * 6.0) * 0.5 + 0.5) * excitement;
	VERTEX.y += up * (0.34 + 0.05 * sin(t * 5.0)) * smoothstep(0.35, 0.6, VERTEX.y);
	VERTEX.x += 0.018 * sin(t) * VERTEX.y;
	if (abs(VERTEX.x) > 0.16 && VERTEX.y > 0.5) VERTEX.y += up * abs(sin(t * 4.0)) * 0.55 * smoothstep(0.0, 0.3, VERTEX.z);
}
void fragment() {
	ALBEDO = COLOR.r > 0.5 ? skin : (COLOR.g > 0.5 ? shirt : (COLOR.b > 0.5 ? pants : skin * 0.16));
	ROUGHNESS = 0.9;
}
