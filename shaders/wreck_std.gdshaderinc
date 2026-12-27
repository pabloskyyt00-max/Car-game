// Resto de piezas del coche de desguace: plásticos, cromados, faros, interior y mecánica, con suciedad y óxido.
uniform vec3 albedo : source_color = vec3(0.1);
uniform vec4 rmn = vec4(0.6, 0.0, 0.0, 1.0);       // rugosidad, metal, relieve, oclusión en el vértice
uniform vec2 uvs = vec2(1.0);
uniform vec3 glow = vec3(0.0);
uniform int role = 0;                      // 0 exterior, 1 faros y pilotos, 2 interior, 3 rueda y mecánica
uniform ivec4 lamps = ivec4(0);             // delantera izq., dcha., trasera izq., dcha.: 0 bien, 1 roto, 2 no está
uniform float dirty = 0.6;
uniform vec3 dirt_c : source_color = vec3(0.17, 0.14, 0.10);
uniform float rusty = 0.0;
uniform float torn = 0.0;                  // tapicería rajada y con moho
uniform float lit = 0.0;
uniform vec4 burn = vec4(0.0);
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float has_tex = 0.0;
uniform mat4 to_car = mat4(1.0);          // de la pieza al coche
uniform vec4 cab1 = vec4(0.36, 0.30, -0.3, 0.6);      // asientos: x, medio ancho, z inicial, z final
uniform vec4 cab2 = vec4(0.25, -0.4, 0.4, 9.0);       // suelo, fin del salpicadero, su parte baja, z del asiento trasero
uniform vec2 cab3 = vec2(-1.0, 0.0);                  // lado del conductor, monoplaza
uniform vec4 cabq = vec4(0.0);                        // roto de cada uno: conductor, acompañante, detrás, salpicadero
uniform ivec4 cabs = ivec4(0);                        // 1 = quitado
uniform float zwash[16];                              // panel lavado: el plástico que lleva encima también queda limpio
uniform float alpha = 1.0;
uniform float nofloor = 0.0;                          // en el elevador se quita la tapa de los bajos
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	if (role != 3) {
		lp = (to_car * vec4(VERTEX, 1.0)).xyz;
		ln = mat3(to_car) * NORMAL;
		VERTEX += transpose(mat3(to_car)) * (wreck_push(lp) - lp);
	}
}
void fragment() {
	float rip_k = torn, zw = 0.0;
	vec3 n0 = normalize(ln);
	if (role != 3 && lp.z > cut_z) discard;
	if (role < 2) {
		int zi = zone(lp, n0);
		if (gone(zi)) discard;
		zw = zwash[zi];
		if (nofloor > 0.5 && n0.y < -0.35 && lp.y < 0.40 && abs(lp.x) < geo.x * 0.88 && only == 0) discard;
	} else if (role == 2) {
		if (only > 0) { if (abs(lp.x) < geo.x * 0.70 || zone(lp, n0) != only) discard; }
		else if (abs(lp.x) > geo.x * 0.70 && gone(zone(lp, n0))) discard;
		if (only == 0 && lp.y > cab2.x) {
			int s = -1;
			if (lp.z > cab2.w) s = 2;
			else if (lp.z > cab1.z && lp.z < cab1.w && abs(abs(lp.x) - cab1.x) < cab1.y) s = (cab3.x == 0.0 || lp.x * cab3.x > 0.0) ? 0 : 1;
			else if (lp.z < cab2.y && lp.y > cab2.z) s = 3;
			if (s >= 0) { if (cabs[s] == 1) discard; rip_k = max(torn, cabq[s]); }
		}
	}
	vec3 a = abs(n0);
	vec2 duv = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec3 nz = NZ(duv, 1.1).rgb, nf = NZ(duv, 6.0).rgb;
	vec3 c = albedo * mix(vec3(1.0), texture(tex, UV).rgb, has_tex);
	float ro = rmn.x, me = rmn.y;
	vec3 em = glow * lit;
	if (role == 1) {
		int s = lamps[(lp.z > 0.0 ? 2 : 0) + (lp.x > 0.0 ? 1 : 0)];
		if (s == 2) discard;
		if (s == 1) {
			vec2 q = duv * 26.0;
			vec2 ip = floor(q), fp = fract(q);
			float d1 = 9.0, d2 = 9.0;
			for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
				vec2 g = vec2(float(x), float(y));
				vec2 h = fract(sin(vec2(dot(ip + g, vec2(127.1, 311.7)), dot(ip + g, vec2(269.5, 183.3)))) * 43758.5);
				float dd = distance(g + h, fp);
				if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) d2 = dd;
			}
			if (nz.g > 0.55) discard;
			c = mix(vec3(0.75), c * 0.35, smoothstep(0.02, 0.10, d2 - d1));
			em *= 0.0;
		}
	}
	float rk = rusty * (1.0 - 0.85 * zw);
	float ru = rk * smoothstep(0.62 - rk * 0.5, 0.78 - rk * 0.5, nz.g * 0.7 + nf.r * 0.3) * (role == 2 ? 0.0 : 1.0);
	c = mix(c, mix(vec3(0.115, 0.036, 0.012), vec3(0.34, 0.125, 0.035), nf.g), ru);
	me *= 1.0 - ru; ro = mix(ro, 0.93, ru);
	if (rip_k > 0.0) {
		float rip = smoothstep(0.03, 0.0, abs(nz.r - 0.5) - 0.02 * rip_k) * step(1.0 - rip_k, nz.b + 0.25);
		c = mix(c, vec3(0.42, 0.33, 0.17) * (0.6 + 0.6 * nf.g), rip);
		c = mix(c, vec3(0.16, 0.18, 0.13), rip_k * 0.65 * smoothstep(0.50, 0.75, nf.b * 0.4 + nz.g * 0.6));
		ro = mix(ro, 0.95, rip_k * 0.7);
	}
	float gd = dirty * (1.0 - zw) * (0.35 + 0.65 * nz.r) * (0.5 + 0.5 * smoothstep(1.1, 0.1, lp.y) + 0.35 * smoothstep(0.3, 0.9, n0.y));
	c = mix(c, dirt_c * (0.6 + 0.7 * nf.g), clamp(gd, 0.0, 0.92)); me *= 1.0 - gd; ro = mix(ro, 0.95, clamp(gd, 0.0, 1.0));
	if (burn.w > 0.0) {
		float h = 1.0 - smoothstep(burn.w * 0.45, burn.w, distance(lp, burn.xyz) + (nz.r - 0.5) * 0.6);
		c = mix(c, vec3(0.014), h * 0.95); ro = mix(ro, 0.95, h); me *= 1.0 - h; em *= 1.0 - h;
	}
	vec3 w = role == 3 ? n0 : wreck_normal(lp, n0);
	if (!FRONT_FACING) w = -w;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(w, 0.0)).xyz);
	if (rmn.z > 0.0) { NORMAL_MAP = texture(nrm, UV * uvs).xyz; NORMAL_MAP_DEPTH = rmn.z * (1.0 - gd); }
	ALBEDO = c * mix(1.0, COLOR.r, rmn.w);
	METALLIC = me; ROUGHNESS = ro; EMISSION = em;
#ifdef LENS
	ALPHA = clamp(alpha + gd * 0.6, 0.0, 1.0);
#endif
}
