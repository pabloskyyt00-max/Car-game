// Lunas golpeadas: rajadas en telaraña desde donde ha recibido, o rotas con los picos en el marco.
uniform bool cracked = false;
uniform vec4 crack0 = vec4(0.0);      // parabrisas: dónde y cuánto (1 rajada, 2 rota)
uniform vec4 crack1 = vec4(0.0);      // luneta
uniform vec4 crack2 = vec4(0.0);      // ventanillas izquierdas
uniform vec4 crack3 = vec4(0.0);      // ventanillas derechas
uniform float mid_z = 0.0;

float ck_web(vec2 d, float sd) {
	float r = length(d), an = atan(d.y, d.x);
	float s = an / 6.2832 * 19.0 + sd * 9.0;
	s += (0.16 * abs(fract(r * 2.3 + sd * 5.0 + floor(s) * 0.37) - 0.5) + 0.06 * abs(fract(r * 9.0 + floor(s) * 0.61) - 0.5)) * 2.0;      // quebradas, no onduladas
	float k = smoothstep(0.045 / (r * 3.0 + 0.12), 0.0, abs(fract(s) - 0.5)) * smoothstep(1.05, 0.1, r);
	float q = r * 13.0 + 0.6 * sin(an * 9.0 + sd * 30.0);
	k = max(k, smoothstep(0.10, 0.0, abs(fract(q) - 0.5)) * smoothstep(0.40, 0.05, r) * step(0.35, fract(sin(floor(s) * 12.9 + floor(q) * 78.2) * 43758.5)));
	return max(k, smoothstep(0.06, 0.0, r));
}

// Devuelve cuánto blanquea (0..1), o -1 si ahí ya no hay cristal
float crack(vec3 p, vec3 n) {
	bool side = abs(n.x) > 0.62;
	vec4 c = side ? (p.x < 0.0 ? crack2 : crack3) : (p.z < mid_z ? crack0 : crack1);
	if (c.w < 0.5) return 0.0;
	vec2 q = side ? p.zy : p.xy, o = side ? c.zy : c.xy;
	float sd = fract(o.x * 3.7 + o.y * 1.9);
	if (c.w < 1.5) return ck_web(q - o, sd);
	vec2 g = q * 8.0, ip = floor(g), fp = fract(g);
	float d1 = 9.0; vec2 who = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 e = vec2(float(x), float(y));
		vec2 h = fract(sin(vec2(dot(ip + e, vec2(127.1, 311.7)), dot(ip + e, vec2(269.5, 183.3)))) * 43758.5);
		float dd = distance(e + h, fp);
		if (dd < d1) { d1 = dd; who = ip + e; }
	}
	float keep = fract(sin(dot(who, vec2(12.9898, 78.233)) + sd * 40.0) * 43758.5453);
	return keep < 0.10 + 0.16 * clamp(length(q - o) * 1.6, 0.0, 1.0) ? 0.35 : -1.0;
}
