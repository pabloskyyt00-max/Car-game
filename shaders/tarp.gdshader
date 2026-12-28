shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Lona vieja sobre un coche. slide: 0 puesta, 1 retirada hacia atrás.
uniform vec3 color : source_color = vec3(0.34, 0.33, 0.28);
uniform float slide = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
	float w = smoothstep(0.0, 1.0, slide * 1.8 - (3.0 - (VERTEX.z + 2.5)) * 0.12 - 0.05);
	float s = smoothstep(0.0, 1.0, slide);
	VERTEX.z += s * 5.2;
	VERTEX.y = mix(VERTEX.y + 0.35 * sin(3.1416 * s) * (0.4 + 0.6 * sin(VERTEX.x * 3.0 + VERTEX.z * 2.0)), 0.04 + 0.10 * abs(sin(VERTEX.x * 6.0 + VERTEX.z * 5.0)), clamp(s * 1.25 - 0.2 + w * 0.0, 0.0, 1.0));
	VERTEX.x *= 1.0 - 0.35 * s;
}
void fragment() {
	vec3 n = texture(noise, lp.xz * 0.35).rgb, f = texture(noise, lp.zy * 1.9 + lp.x).rgb;
	float weave = 0.93 + 0.07 * sin(lp.x * 900.0) * sin(lp.z * 900.0);
	vec3 c = color * mix(0.72, 1.12, n.r) * weave;
	c = mix(c, vec3(0.17, 0.13, 0.085), smoothstep(0.50, 0.78, n.g * 0.7 + f.r * 0.3) * 0.65);
	c = mix(c, vec3(0.13, 0.105, 0.07), smoothstep(0.55, 0.0, lp.y) * 0.6);
	ALBEDO = c;
	ROUGHNESS = 0.92; SPECULAR = 0.25;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
