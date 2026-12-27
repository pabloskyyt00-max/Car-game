shader_type sky;
uniform vec3 zenith : source_color = vec3(0.09, 0.22, 0.52);
uniform vec3 horizon : source_color = vec3(0.55, 0.68, 0.82);
uniform vec3 ground : source_color = vec3(0.20, 0.20, 0.18);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.8);
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform float cover = 0.35;
void sky() {
	vec3 d = EYEDIR;
	vec3 c = d.y > 0.0 ? mix(horizon, zenith, sqrt(d.y)) : mix(horizon, ground, clamp(-d.y * 5.0, 0.0, 1.0));
	float m = max(dot(d, sun_dir), 0.0);
	COLOR = c + sun_color * (0.25 * pow(m, 24.0) + 12.0 * smoothstep(0.9994, 0.9998, m)) * (1.0 - 0.9 * cover);
}
