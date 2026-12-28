// Lo que cambia con la estación en el mundo abierto. season = (primavera, verano, otoño, invierno); en los circuitos, cero.
global uniform vec4 season;
global uniform float snow_road;      // nieve sobre la calzada
float s_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 s_snow(float big, float mid) { return vec3(0.50, 0.545, 0.62) * mix(0.90, 1.08, big) * mix(0.93, 1.05, mid); }
// Hojas caídas: una por celda, girada y con su color. Devuelve el color y cuánto tapa.
vec4 s_leaves(vec2 p, float many, float dist) {
	vec2 q = p / 0.26, c = floor(q), f = fract(q) - 0.5;
	float r = s_hash(c), a = r * 6.283;
	f += (vec2(s_hash(c + 3.7), s_hash(c + 9.1)) - 0.5) * 0.5;
	f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
	float leaf = 1.0 - smoothstep(0.17, 0.21, length(f * vec2(1.0, 1.9)));
	float on = step(s_hash(c + 5.3), many), away = clamp(dist * 0.028 - 0.35, 0.0, 1.0);
	vec3 col = mix(mix(vec3(0.30, 0.165, 0.022), vec3(0.25, 0.065, 0.012), smoothstep(0.35, 0.65, r)), vec3(0.10, 0.045, 0.018), smoothstep(0.75, 0.95, r));
	return vec4(mix(col, vec3(0.20, 0.09, 0.022), away), mix(leaf * on, many * 0.30, away));
}
// Flores del prado
vec4 s_flowers(vec2 p, float many, float dist) {
	vec2 q = p / 0.34, c = floor(q), f = fract(q) - 0.5;
	float r = s_hash(c + 1.9);
	f += (vec2(s_hash(c + 2.7), s_hash(c + 8.1)) - 0.5) * 0.6;
	float dot_ = 1.0 - smoothstep(0.10, 0.16, length(f));
	float on = step(s_hash(c + 6.1), many), away = clamp(dist * 0.03 - 0.3, 0.0, 1.0);
	vec3 col = r < 0.45 ? vec3(0.62, 0.46, 0.03) : (r < 0.8 ? vec3(0.58, 0.57, 0.54) : vec3(0.34, 0.15, 0.46));
	return vec4(mix(col, vec3(0.62, 0.54, 0.26), away), mix(dot_ * on, many * 0.09, away));
}
