shader_type sky;
// Plató con cajas de luz: solo ilumina y se refleja en el coche.
float box(vec3 d, vec3 n, vec3 u, vec2 h, float soft) {
	float k = dot(d, n);
	if (k <= 0.0) return 0.0;
	vec3 p = d / k;
	vec3 r = normalize(cross(u, n));
	vec2 q = abs(vec2(dot(p, r), dot(p, normalize(cross(n, r))))) - h;
	return smoothstep(soft, 0.0, max(q.x, q.y));
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.05, 0.055, 0.065), vec3(0.16, 0.18, 0.21), smoothstep(-0.2, 0.9, d.y));
	for (int i = -2; i <= 2; i++) c += vec3(1.0, 0.97, 0.93) * 9.0 * box(d, normalize(vec3(float(i) * 0.62, 1.0, 0.0)), vec3(0.0, 0.0, 1.0), vec2(0.055, 1.7), 0.02);
	c += vec3(0.75, 0.88, 1.0) * 5.0 * box(d, normalize(vec3(1.0, 0.30, 0.35)), vec3(0.0, 1.0, 0.0), vec2(0.55, 0.16), 0.05);
	c += vec3(1.0, 0.62, 0.36) * 4.0 * box(d, normalize(vec3(-1.0, 0.22, -0.55)), vec3(0.0, 1.0, 0.0), vec2(0.40, 0.12), 0.05);
	if (!AT_CUBEMAP_PASS) c = mix(vec3(0.030, 0.034, 0.042), vec3(0.006, 0.007, 0.009), smoothstep(0.02, 0.50, d.y));
	COLOR = c;
}
