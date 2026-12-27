shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Tierra pisada del desguace: roderas, charcos secos y manchas de aceite
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 w;
void vertex() { w = VERTEX; }
void fragment() {
	vec3 a = texture(noise, w.xz * 0.045).rgb, b = texture(noise, w.xz * 0.27 + 0.4).rgb, c = texture(noise, w.xz * 1.3).rgb;
	vec3 col = mix(vec3(0.175, 0.128, 0.084), vec3(0.28, 0.215, 0.145), a.r * 0.6 + b.g * 0.4) * (0.78 + 0.35 * c.g);
	float rut = smoothstep(0.10, 0.0, abs(abs(w.x + sin(w.z * 0.11) * 1.4) - 0.78) - 0.10) * smoothstep(0.3, 0.6, a.g + 0.2);
	col *= 1.0 - 0.22 * rut;
	float oil = smoothstep(0.80, 0.90, b.r * 0.6 + a.r * 0.5);
	col = mix(col, vec3(0.035, 0.030, 0.026), oil * 0.8);
	ALBEDO = col; ROUGHNESS = mix(0.97, 0.42, oil); SPECULAR = 0.3;
	NORMAL_MAP = vec3(0.5 + (c.r - 0.5) * 0.5, 0.5 + (c.g - 0.5) * 0.5, 1.0); NORMAL_MAP_DEPTH = 0.6;
}
