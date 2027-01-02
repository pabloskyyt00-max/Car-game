// Lo que se ve por un escaparate o una ventana: una habitación calculada con su fondo, paredes, suelo y luces. Ni geometría ni texturas.
// color con poca fuerza, como el de las cosas de verdad
vec3 rm_c(float k, float much) { return mix(vec3(0.5), 0.5 + 0.5 * cos(6.283 * (k + vec3(0.0, 0.33, 0.67))), much); }
float rm_h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// hacia dónde crece UV.x en el mundo, a lo largo de una pared con normal n
vec3 room_side(vec3 n, vec3 w, float u) {
	vec3 t = normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-5, 0.0, 0.0));
	float a = dot(w, t);
	return t * (dFdx(u) * dFdx(a) + dFdy(u) * dFdy(a) < 0.0 ? -1.0 : 1.0);
}
// p: metros desde la esquina del hueco; size: ancho, alto y fondo; v: mirada (a lo ancho, arriba, adentro); r: azar del local; far: de lejos, 1
vec3 room_of(vec2 p, vec3 size, vec3 v, float r, float shop, float far) {
	vec3 wall = mix(vec3(0.66, 0.58, 0.47), vec3(0.46, 0.53, 0.58), step(0.55, r)) * mix(0.75, 1.1, fract(r * 7.0));
	if (far > 0.98) return wall * 0.62;
	v.x = abs(v.x) < 1e-3 ? 1e-3 : v.x;
	v.y = abs(v.y) < 1e-3 ? 1e-3 : v.y;
	v.z = max(v.z, 0.03);
	float tx = ((v.x > 0.0 ? size.x : 0.0) - p.x) / v.x, ty = ((v.y > 0.0 ? size.y : 0.0) - p.y) / v.y, tz = size.z / v.z;
	float d = min(tx, min(ty, tz));
	vec3 q = vec3(p, 0.0) + v * d, c;
	if (ty <= d) {
		if (v.y < 0.0) c = vec3(0.30, 0.235, 0.175) * (0.85 + 0.15 * step(0.5, fract(q.x * 1.6)));
		else c = vec3(0.62) + 2.6 * step(abs(fract(q.z / 2.1) - 0.5), 0.09) * step(abs(fract(q.x / 2.13) - 0.5), 0.32);
	} else {
		c = wall;
		float s = tz <= d ? q.x : q.z + 3.7;
		if (shop > 0.5) {      // estanterías con género
			vec2 e = vec2(s / 0.37, q.y / 0.47), i = floor(e), f = fract(e);
			float k = rm_h(i + r * 57.0), on = step(0.35, q.y) * step(q.y, 2.35);
			vec3 item = rm_c(k * 2.7 + r, 0.15 + 0.45 * fract(k * 19.0)) * (0.30 + 0.75 * fract(k * 7.0));
			c = mix(c, mix(c * 0.55, item, step(0.10, f.x) * step(f.y, 0.28 + 0.55 * k)), on);
			c *= 1.0 - 0.6 * on * step(0.93, f.y);
		} else c = mix(c, vec3(0.20, 0.16, 0.13), step(abs(q.y - 1.55), 0.34) * step(abs(fract(s / 2.4 + r) - 0.5), 0.17));      // un cuadro
	}
	float k1 = (shop > 0.5 ? 2.3 : 1.7) / v.z;      // mostrador o sofá
	if (k1 < d) {
		vec2 b = p + v.xy * k1;
		float w = fract(r * 13.0) * size.x * 0.5;
		if (b.y < (shop > 0.5 ? 1.02 : 0.80) && b.x > w && b.x < w + size.x * 0.45) { c = mix(vec3(0.22, 0.15, 0.10), vec3(0.34, 0.33, 0.32), fract(r * 29.0)) * (0.7 + 0.5 * step(0.94, b.y)); q.z = size.z * 0.3; }
	}
	float k2 = 1.5 / v.z;      // alguien dentro
	if (k2 < d && fract(r * 41.0) > 0.45) {
		vec2 b = p + v.xy * k2 - vec2(size.x * (0.2 + 0.6 * fract(r * 17.0)), 0.0);
		if (length(b - vec2(0.0, 1.58)) < 0.125 || (abs(b.x) < 0.22 - 0.10 * step(b.y, 0.85) && b.y < 1.42)) { c = b.y > 1.45 ? vec3(0.20, 0.12, 0.08) : (b.y > 0.85 ? rm_c(r * 5.0, 0.4) * 0.22 : vec3(0.05, 0.06, 0.09)); q.z = size.z * 0.35; }
	}
	c *= mix(1.1, 0.50, q.z / size.z) * (0.72 + 0.28 * clamp(q.y / size.y, 0.0, 1.0));
	return mix(c, wall * 0.62, far);
}
