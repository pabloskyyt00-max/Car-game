// Coche de desguace: paneles que se quitan, abolladuras, golpes, óxido y las capas del taller (lavado, lijado, imprimación, pintura).
// La función zone() es la misma que tools/gen_zones.py: 1/2 parachoques, 3 capó, 4 maletero, 5/6 aletas, 7/8 puertas delanteras, 9/10 traseras, 11/12 costados, 13 techo, 14 bajos.
uniform vec2 door1[14];
uniform vec2 door2[14];
uniform vec2 hoodp[14];
uniform vec2 hatchp[14];
uniform ivec4 polyn = ivec4(0);            // vértices de puerta 1, puerta 2, capó, portón
uniform vec3 boot = vec3(-1.0, 9.0, 9.0);   // medio ancho, z y altura de la tapa trasera (sin tapa: -1)
uniform vec2 hatchq = vec2(9.0, 0.0);
uniform vec4 bump = vec4(-9.0, 0.0, 9.0, 0.0);
uniform vec3 mirr = vec3(0.0, 0.0, -1.0);
uniform vec4 geo = vec4(0.9, -2.1, 2.1, 0.5);      // medio ancho, morro, cola, altura mínima del capó
uniform vec4 geo2 = vec4(-0.8, 0.8, 0.25, -1.2);   // puertas: z inicial, z final, y inferior; base del parabrisas
uniform float beltv[9];
uniform vec4 atl = vec4(-2.2, 2.2, 1.5, 1.1);      // encuadre del atlas de capas
uniform int hide_mask = 0;
uniform int only = 0;                       // solo este panel (el que se está quitando o poniendo)
uniform vec4 dent[24];                      // centro y radio
uniform vec4 dentn[24];                     // hacia dentro (con la hondura) y semilla
uniform int dents = 0;
uniform vec4 crush = vec4(0.0);             // golpe delante, lado, golpe detrás, lado
uniform float roof_in = 0.0;                // vuelco
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float cut_z = 99.0;                  // coches sin tapa de motor: se levanta toda la parte trasera
varying vec3 lp;
varying vec3 ln;

bool in1(vec2 p) { bool r = false; for (int i = 0, j = polyn.x - 1; i < polyn.x; j = i++) { vec2 a = door1[i], b = door1[j]; if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) r = !r; } return r; }
bool in2(vec2 p) { bool r = false; for (int i = 0, j = polyn.y - 1; i < polyn.y; j = i++) { vec2 a = door2[i], b = door2[j]; if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) r = !r; } return r; }
bool in3(vec2 p) { bool r = false; for (int i = 0, j = polyn.z - 1; i < polyn.z; j = i++) { vec2 a = hoodp[i], b = hoodp[j]; if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) r = !r; } return r; }
bool in4(vec2 p) { bool r = false; for (int i = 0, j = polyn.w - 1; i < polyn.w; j = i++) { vec2 a = hatchp[i], b = hatchp[j]; if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) r = !r; } return r; }

float belt_at(float z) {
	float t = clamp((z - geo.y) / (geo.z - geo.y) * 8.0, 0.0, 7.999);
	int i = int(t);
	return mix(beltv[i], beltv[i + 1], t - float(i));
}

int zone(vec3 p, vec3 n) {
	int der = p.x > 0.0 ? 1 : 0;
	float ax = abs(p.x), bl = belt_at(p.z);
	if (p.z > bump.z && p.y < bump.w) return 2;
	if (p.z < bump.x && p.y < bump.y) return 1;
	if (polyn.w > 0) { if (p.z > hatchq.x && p.y < hatchq.y && in4(vec2(ax, p.y))) return 4; }
	else if (ax < boot.x && p.z > boot.y && p.y > boot.z && p.y < bl + 0.12) return 4;
	if (polyn.z > 0 && p.y > geo.w && n.y > 0.1 && p.z < geo2.x + 1.2 && in3(vec2(ax, p.z))) return 3;
	if (ax > geo.x * 0.5) {
		if (polyn.y > 0 && in2(p.zy)) return 9 + der;
		if (polyn.x > 0 && in1(p.zy)) return 7 + der;
	}
	if (mirr.z > 0.0 && ax > geo.x * 0.84 && distance(p.zy, mirr.xy) < 0.20) return 7 + der;
	if (p.y > bl + 0.03 && p.z > geo2.w - 0.05) return 13;
	if (p.z >= geo2.x && p.z <= geo2.y) return 14;
	return (p.z < geo2.x ? 5 : 11) + der;
}

bool gone(int z) {
	if (only > 0) return z != only;
	return ((hide_mask >> z) & 1) == 1;
}

// En las juntas la coordenada salta y la gráfica elegiría un nivel de detalle absurdo: se calcula con la posición, que es continua.
#define NZ(uv, k) textureLod(noise, (uv) * (k), max(0.0, log2(length(fwidth(lp)) * (k) * 360.0 + 0.0001)))
float wn(vec3 p) { return texture(noise, p.zy * 0.21 + p.x * 0.13).g; }

// Hundido de la chapa. Se aplica por igual a todas las piezas, así que no se abren grietas.
vec3 wreck_push(vec3 p) {
	vec3 q = p;
	for (int i = 0; i < dents; i++) {
		vec3 d = p - dent[i].xyz;
		float t = dot(d, d) / (dent[i].w * dent[i].w);
		if (t < 1.0) q += dentn[i].xyz * (1.0 - t) * (1.0 - t);
	}
	float w = geo.x;
	if (crush.x > 0.0) {
		float t = clamp((geo.y + 1.05 - p.z) / 1.05, 0.0, 1.0);
		float a = crush.x * t * t * mix(1.0, smoothstep(-w, w, p.x * sign(crush.y)), abs(crush.y));
		q.z += a * (0.42 + 0.10 * sin(p.x * 7.0 + p.y * 5.0));
		q.y += a * (0.10 * sin(p.x * 4.0 + 1.0) + 0.16 * smoothstep(0.5, 0.9, p.y) * sin(clamp((p.z - geo.y) / 1.05, 0.0, 1.0) * 3.14));
		q.x -= a * 0.10 * sin(p.z * 9.0) * sign(p.x);
	}
	if (crush.z > 0.0) {
		float t = clamp((p.z - geo.z + 0.95) / 0.95, 0.0, 1.0);
		float a = crush.z * t * t * mix(1.0, smoothstep(-w, w, p.x * sign(crush.w)), abs(crush.w));
		q.z -= a * (0.38 + 0.10 * sin(p.x * 6.0 + p.y * 6.0));
		q.y += a * (0.08 * sin(p.x * 5.0) + 0.12 * smoothstep(0.5, 0.9, p.y) * sin(clamp((geo.z - p.z) / 0.95, 0.0, 1.0) * 3.14));
	}
	if (roof_in > 0.0) {
		float t = smoothstep(belt_at(p.z), atl.z, p.y);
		q.y -= roof_in * t * (0.20 + 0.10 * sin(p.x * 5.0 + p.z * 3.0));
		q.x += roof_in * t * 0.10 * sin(p.z * 2.0 + 0.6);
	}
	return q;
}

// Inclinación de la superficie que producen los hundidos
vec3 wreck_normal(vec3 p, vec3 n) {
	vec3 g = vec3(0.0);
	for (int i = 0; i < dents; i++) {
		vec3 d = p - dent[i].xyz;
		float r2 = dent[i].w * dent[i].w, t = dot(d, d) / r2;
		if (t < 1.0) {
			float k = length(dentn[i].xyz);
			float rip = 1.0 + 0.7 * sin(dot(d, vec3(41.0, 37.0, 29.0)) + dentn[i].w * 40.0) * t;
			g -= 5.2 * k * (1.0 - t) / r2 * rip * d;
		}
	}
	float c1 = crush.x * pow(clamp((geo.y + 1.05 - p.z) / 1.05, 0.0, 1.0), 2.0) + crush.z * pow(clamp((p.z - geo.z + 0.95) / 0.95, 0.0, 1.0), 2.0) + roof_in * 0.6 * smoothstep(0.0, 0.2, p.y - belt_at(p.z));
	if (c1 > 0.01) g += c1 * 0.55 * vec3(sin(p.z * 23.0 + 3.0 * sin(p.y * 11.0)), sin(p.x * 19.0 + 4.0 * sin(p.z * 9.0)), sin(p.x * 15.0 + p.y * 21.0));
	g -= n * dot(g, n);
	return normalize(n + g);
}

vec2 atlas(vec3 p, vec3 n) {
	vec3 a = abs(n);
	float u = (p.z - atl.x) / (atl.y - atl.x), v = clamp(p.y / atl.z, 0.004, 0.996), w = p.x / atl.w * 0.5 + 0.5;
	if (a.y > max(a.x, a.z)) return vec2(u, (160.0 + 112.0 * w) / 352.0);
	if (a.x >= a.z) return vec2(u, (80.0 * v + (p.x > 0.0 ? 80.0 : 0.0)) / 352.0);
	return vec2(0.5 * w + (n.z > 0.0 ? 0.5 : 0.0), (272.0 + 80.0 * v) / 352.0);
}
