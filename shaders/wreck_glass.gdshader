shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
#include "res://shaders/wreck.gdshaderinc"
// Lunas y ventanillas: enteras, rajadas, rotas (quedan los picos) o quitadas.
uniform ivec4 panes = ivec4(0);             // parabrisas, luneta, ventanillas izq., dcha.: 0 bien, 1 rajada, 2 rota, 3 no está
uniform vec4 seedv = vec4(0.1, 0.3, 0.5, 0.7);
uniform float dirty = 0.6;
uniform vec3 dirt_c : source_color = vec3(0.17, 0.14, 0.10);
uniform float opacity = 0.26;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	VERTEX = wreck_push(VERTEX);
}
float cracks(vec2 p, vec2 c, float sd) {
	vec2 d = p - c;
	float r = length(d), an = atan(d.y, d.x);
	float k = 0.0;
	float s = an / 6.2832 * 17.0 + sd * 9.0 + 0.55 * sin(r * 14.0 + sd * 50.0) + 0.25 * sin(r * 41.0);
	k = max(k, smoothstep(0.045 / (r * 3.0 + 0.12), 0.0, abs(fract(s) - 0.5)) * smoothstep(0.9, 0.1, r));
	float q = r * 13.0 + 0.6 * sin(an * 9.0 + sd * 30.0);
	k = max(k, smoothstep(0.10, 0.0, abs(fract(q) - 0.5)) * smoothstep(0.34, 0.05, r) * step(0.35, fract(sin(floor(s) * 12.9 + floor(q) * 78.2) * 43758.5)));
	return max(k, smoothstep(0.05, 0.0, r));
}
void fragment() {
	if (lp.z > cut_z) discard;
	vec3 n0 = normalize(ln);
	int z = zone(lp, n0);
	if (z >= 7 && z <= 10) { if (gone(z)) discard; } else if (only > 0) { if (z != only) discard; } else if ((z == 4 || z == 3) && gone(z)) discard;
	bool side = abs(n0.x) > 0.72;
	int id = side ? (lp.x < 0.0 ? 2 : 3) : (lp.z < (geo2.x + geo2.y) * 0.5 ? 0 : 1);
	int st = panes[id];
	if (st == 3) discard;
	vec2 p = side ? lp.zy : lp.xy;
	vec3 nz = NZ(p, 1.3).rgb, nf = NZ(p, 7.0).rgb;
	float sd = seedv[id];
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 4.0);
	float al = opacity + 0.5 * f;
	vec3 c = vec3(0.02, 0.025, 0.028);
	float ro = 0.04;
	if (st == 2) {
		vec2 q = p * 9.0;
		vec2 ip = floor(q), fp = fract(q);
		float d1 = 9.0; vec2 who = vec2(0.0);
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(ip + g, vec2(127.1, 311.7)), dot(ip + g, vec2(269.5, 183.3)))) * 43758.5);
			float dd = distance(g + h, fp);
			if (dd < d1) { d1 = dd; who = ip + g; }
		}
		if (textureLod(noise, who * 0.031 + sd, 0.0).g > 0.36) discard;
		c = vec3(0.35, 0.42, 0.40); al = 0.45;
	}
	if (st == 1) {
		float bl = belt_at(lp.z);
		vec2 c0 = side ? vec2(mix(geo2.x, geo2.y, 0.3 + 0.4 * sd), bl + 0.18) : vec2((sd - 0.5) * 0.9, bl + 0.24);
		float k = cracks(p, c0, sd);
		c = mix(c, vec3(0.80, 0.86, 0.86), k);
		al = max(al, k * 0.85); ro = mix(ro, 0.5, k);
	}
	float gd = dirty * (0.35 + 0.8 * nz.r);
	c = mix(c, dirt_c * (0.7 + 0.6 * nf.g), gd); al = max(al, gd * 0.80); ro = mix(ro, 0.9, gd);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(FRONT_FACING ? n0 : -n0, 0.0)).xyz);
	ALBEDO = c; ROUGHNESS = ro; METALLIC = 0.0; SPECULAR = 0.55;
	ALPHA = clamp(al, 0.0, 0.95);
}
