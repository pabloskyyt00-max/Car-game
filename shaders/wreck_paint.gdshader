shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/wreck.gdshaderinc"
uniform vec3 color : source_color = vec3(0.6, 0.02, 0.02);          // pintura nueva
uniform vec3 color_edge : source_color = vec3(0.2, 0.0, 0.02);
uniform float metallic = 0.6;
uniform float roughness = 0.34;
uniform float flake = 0.6;
uniform vec3 old_color : source_color = vec3(0.3, 0.3, 0.3);        // la que traía
uniform float old_metallic = 0.4;
uniform float carbon = 0.0;
uniform float zwash[16];                    // cuánto se ha lavado cada panel: vale para el carbono, que no se pinta
uniform float age = 0.6;                    // pintura comida por el sol
uniform vec4 grime : source_color = vec4(0.17, 0.14, 0.10, 0.6);   // barro, polvo o musgo
uniform float moss = 0.0;
uniform vec4 burn = vec4(0.0, 0.0, 0.0, 0.0);      // centro y radio del incendio
uniform float zrust[16];
uniform float zhole[16];                    // chapa picada
uniform vec4 zbase[16];                     // panel de otro coche: color; alfa 1 imprimado, 2 pintado, 0 el de fábrica
uniform float mark = 0.0;                   // resalta lo que falta por hacer
uniform int mark_step = 0;
uniform int mark_zone = 0;
uniform int sel_zone = 0;                   // panel elegido en la lista
uniform vec3 aim = vec3(0.0, -9.0, 0.0);
uniform float aim_r = 0.0;
uniform float ghost = 0.0;
uniform float ao_uv2 = 0.0;
uniform sampler2D ao_tex : filter_linear_mipmap;
uniform sampler2D flakes : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;             // lavado, lijado, imprimado, pintado
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	VERTEX = wreck_push(VERTEX);
}
void fragment() {
	int z = zone(lp, ln);
	if (gone(z) || lp.z > cut_z) discard;
	vec3 n0 = normalize(ln);
	vec4 m = textureLod(mask, atlas(lp, n0), 0.0);
	vec3 a = abs(n0);
	vec2 duv = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec3 nz = NZ(duv + float(z) * 0.19, 0.9).rgb, nf = NZ(duv, 5.3).rgb;
	float low = smoothstep(0.65, 0.15, lp.y);
	float jag = (nf.g - 0.5) * 0.45;
	float wash = smoothstep(0.30, 0.70, m.r + jag), sand = smoothstep(0.35, 0.62, m.g + jag), prim = smoothstep(0.35, 0.65, m.b + jag * 0.6), pnt = smoothstep(0.30, 0.72, m.a + jag * 0.5);
	if (carbon > 0.5) wash = zwash[z];
	vec4 zb = zbase[z];
	float swapped = step(0.5, zb.a);
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float near = clamp(1.0 + VERTEX.z / 9.0, 0.0, 1.0);
	// pintura original
	vec3 oc = mix(old_color, zb.rgb, swapped);
	float lum = dot(oc, vec3(0.3, 0.6, 0.1));
	float ag = age * (1.0 - swapped * 0.6);
	vec3 c = mix(oc, mix(oc, vec3(lum * 1.15 + 0.03), 0.55), ag * (0.45 + 0.55 * nz.r) * (0.4 + 0.6 * smoothstep(-0.2, 0.8, n0.y)));
	float met = old_metallic * (1.0 - 0.7 * ag), ro = mix(0.36, 0.72, ag), cc = (1.0 - ag) * (1.0 - step(1.5, zb.a) * 0.3);
	if (zb.a > 0.5 && zb.a < 1.5) { c = vec3(0.27, 0.275, 0.28); met = 0.0; ro = 0.78; cc = 0.0; }
	// óxido
	float thr = zrust[z] * (0.72 + 0.55 * low + 0.25 * smoothstep(0.25, 0.0, abs(length(vec2(lp.z - geo2.x + 0.5, 0.0))) * 0.5)) ;
	float rn = nz.g * 0.52 + nz.r * 0.18 + nz.b * 0.08 + nf.r * 0.22;
	float ru = smoothstep(rn - 0.07, rn + 0.05, thr * 0.92);
	float halo = smoothstep(rn - 0.20, rn, thr * 0.92) * (1.0 - ru);
	c = mix(c, c * vec3(0.75, 0.55, 0.40), halo * 0.75);
	vec3 rc = mix(vec3(0.115, 0.036, 0.012), vec3(0.34, 0.125, 0.035), nf.g) * (0.55 + 0.8 * nz.b);
	float hd = 0.0;
	if (burn.w > 0.0) {
		hd = 1.0 - smoothstep(burn.w * 0.45, burn.w, distance(lp, burn.xyz) + (nz.r - 0.5) * 0.6);
		c = mix(c, vec3(0.018, 0.016, 0.015) + rc * 0.35 * nz.g, hd);
		cc *= 1.0 - hd; ro = mix(ro, 0.92, hd); met *= 1.0 - hd;
	}
	c = mix(c, rc, ru); met = mix(met, 0.05, ru); ro = mix(ro, 0.93, ru); cc *= 1.0 - ru;
	vec2 bn = (nf.rb - 0.5) * (0.9 * ru + 0.25 * hd) * near;
	// picado: agujeros de verdad, con el borde comido
	float hole = 0.0;
	if (zhole[z] > 0.0 && swapped < 0.5) {
		float hh = (0.55 - lp.y) * 1.4 + (nz.b - 0.42) * 2.2 - (1.0 - zhole[z]) * 1.6;
		hole = smoothstep(0.42, 0.50, hh * step(lp.y, 0.75) + (nf.g - 0.5) * 0.5);
		if (hole > 0.5) discard;
		c = mix(c, rc * 0.5, hole * 1.6);
	}
	// lijado a chapa
	float ss = sand * (1.0 - prim) * (1.0 - pnt);
	vec3 steel = vec3(0.40, 0.405, 0.41) * (0.80 + 0.35 * nf.b);
	c = mix(c, steel, sand); met = mix(met, 0.75, sand); ro = mix(ro, 0.44 + 0.2 * nf.r, sand); cc *= 1.0 - sand;
	bn = mix(bn, vec2(sin(duv.x * 900.0 + nz.r * 30.0), sin(duv.y * 760.0 + nz.g * 30.0)) * 0.10 * near, sand);
	c = mix(c, vec3(0.27, 0.275, 0.28), prim); met = mix(met, 0.0, prim); ro = mix(ro, 0.78, prim); cc *= 1.0 - prim; bn *= 1.0 - prim;
	// pintura nueva
	vec3 nc = mix(color_edge, color, pow(ndv, 0.65));
	c = mix(c, nc, pnt); met = mix(met, metallic, pnt); ro = mix(ro, roughness, pnt); cc = mix(cc, 1.0, pnt);
	vec3 fl = texture(flakes, UV * 9.0).xyz;
	bn = mix(bn, (fl.xy - 0.5) * flake * near, pnt);
	if (carbon > 0.5) { c = mix(vec3(0.022), vec3(0.05), ag); met = 0.3; ro = 0.45; cc = 0.5 * (1.0 - ag); bn = vec2(0.0); }
	// suciedad encima de todo
	float sp = mix(nf.r, NZ(duv.yx + nz.rg * 0.22 + float(z) * 0.31, 2.3).r, 0.75);      // sin que se note la repetición
	float gd = grime.a * (1.0 - wash) * clamp((0.62 + 0.80 * nz.r) * (0.50 + 0.60 * smoothstep(1.2, 0.15, lp.y) + 0.50 * smoothstep(0.4, 0.95, n0.y)) - 0.16 * smoothstep(0.55, 0.75, sp), 0.0, 1.0);
	vec3 gc = mix(grime.rgb * (0.7 + 0.6 * nf.g), vec3(0.045, 0.075, 0.018) * (0.5 + nf.g), moss * smoothstep(0.40, 0.80, nz.r * 0.75 + nf.g * 0.35 + 0.22 * n0.y - 0.10));
	c = mix(c, gc, clamp(gd, 0.0, 0.94)); met *= 1.0 - gd; ro = mix(ro, 0.95, gd); cc *= 1.0 - gd;
	// ayuda: lo que falta en el panel elegido
	vec3 em = vec3(0.0);
	if (mark > 0.0 && carbon < 0.5 && (mark_zone == 0 || mark_zone == z)) {
		float left = mark_step == 0 ? 1.0 - wash : (mark_step == 1 ? 1.0 - sand : (mark_step == 2 ? 1.0 - prim : 1.0 - pnt));
		float st = step(0.5, fract((lp.x + lp.y + lp.z) * 14.0));
		em += vec3(0.9, 0.25, 0.02) * mark * left * st * 0.22;
	}
	if (sel_zone > 0 && sel_zone == z) em += vec3(1.0, 0.38, 0.05) * (0.05 + 0.10 * pow(1.0 - ndv, 2.0));
	if (aim_r > 0.0) {
		float ad = abs(distance(lp, aim) - aim_r);
		em += vec3(1.0, 0.55, 0.15) * smoothstep(0.008, 0.002, ad) * 0.9;
	}
	vec3 wnm = wreck_normal(lp, n0);
	if (!FRONT_FACING) wnm = -wnm;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(wnm, 0.0)).xyz);
	NORMAL_MAP = vec3(bn + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float inside = FRONT_FACING ? 1.0 : 0.35;
	ALBEDO = c * inside; METALLIC = met * inside; ROUGHNESS = FRONT_FACING ? ro : 0.9; SPECULAR = 0.5 * inside;
	CLEARCOAT = cc * inside; CLEARCOAT_ROUGHNESS = 0.03;
	AO = mix(COLOR.r, texture(ao_tex, UV2).r, ao_uv2); AO_LIGHT_AFFECT = 0.25;
	EMISSION = em;
}
