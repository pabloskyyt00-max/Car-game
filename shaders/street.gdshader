shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Calles y carreteras del mundo abierto. UV = (lateral, avance) en metros; UV2 = (tipo de marcas, semianchura).
// 0 liso · 1 calle · 2 avenida · 3 autovía · 4 comarcal · 5 puerto · 6 paso de peatones · 7 y 9 detención · 8 pista · 10 glorieta
global uniform float wetness;
global uniform float rain;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float band(float x, float a, float b, float aa) { return smoothstep(a - aa, a + aa, x) * (1.0 - smoothstep(b - aa, b + aa, x)); }
float dash(float s, float on, float every, float aa) { return mix(band(mod(s, every), 0.0, on, aa), on / every, clamp(aa / every * 2.0, 0.0, 1.0)); }
void fragment() {
	float u = UV.x, s = UV.y, hw = UV2.y, t = UV2.x, a = abs(u);
	vec2 p = wp.xz;
	vec4 t1 = texture(tex_a, p * 0.42);
	vec4 t2 = texture(tex_a, p.yx * 0.093 + 0.37);
	vec4 big = texture(noise, p * 0.006);
	vec4 mid = texture(noise, p * 0.041);
	vec3 col = mix(t1.rgb, t2.rgb, 0.35) * mix(0.86, 1.22, big.r) * mix(0.90, 1.08, mid.g) * (t > 0.5 && t < 2.5 ? 1.05 : 1.12);
	float rough = 0.86 + 0.08 * (t1.r - 0.3), nstr = 0.8, paint = 0.0;
	float ua = fwidth(u) * 0.75 + 0.004, sa = fwidth(s) * 0.75 + 0.004, lane = 2.4;
	if (t > 9.5) { paint = band(a, hw - 0.42, hw - 0.24, ua) + band(a, 0.0, 0.07, ua) * dash(s, 2.0, 5.0, sa); lane = 4.0; }
	else if (t > 8.5) paint = band(u, 0.25, hw - 0.3, ua);
	else if (t > 7.5) {
		float e = min(s, 1360.0 - s);
		paint = band(a, hw - 1.3, hw - 0.9, ua) + band(a, 0.0, 0.3, ua) * dash(s, 30.0, 50.0, sa) * step(60.0, e);
		paint += band(e, 6.0, 36.0, sa) * band(fract(a / 3.2), 0.18, 0.72, ua / 3.2) * step(a, 16.0) * step(0.55, a);
		float rub = exp(-a * a / 18.0) * band(e, 60.0, 420.0, 40.0);
		col *= 1.0 - 0.45 * rub * mix(0.6, 1.1, mid.r);
		lane = -99.0;
	} else if (t > 6.5) paint = band(-u, 0.25, hw - 0.3, ua);
	else if (t > 5.5) paint = band(fract(u), 0.25, 0.75, ua) * step(a, hw - 0.4);
	else if (t > 4.5) { paint = band(a, hw - 0.36, hw - 0.24, ua) + band(a, 0.0, 0.055, ua) * dash(s, 2.0, 5.5, sa); lane = 1.9; }
	else if (t > 3.5) { paint = band(a, hw - 0.42, hw - 0.28, ua) + band(a, 0.0, 0.06, ua) * dash(s, 3.5, 9.0, sa); lane = 2.05; }
	else if (t > 2.5) { paint = band(a, 1.16, 1.32, ua) + band(a, 8.56, 8.76, ua) + band(a, 4.9, 5.02, ua) * dash(s, 5.5, 13.0, sa); lane = a < 4.95 ? 3.1 : 6.8; }
	else if (t > 1.5) { paint = band(a, 0.10, 0.22, ua) + band(a, 3.64, 3.76, ua) * dash(s, 3.0, 7.0, sa); lane = a < 3.7 ? 2.0 : 5.4; }
	else if (t > 0.5) paint = band(a, 0.0, 0.06, ua) * dash(s, 3.0, 7.0, sa);
	float w = abs(a - lane) - 0.80;
	float wheel = exp(-w * w / 0.09) * step(0.5, t);
	col *= 1.0 - 0.13 * wheel * mix(0.6, 1.2, mid.r);
	col *= 1.0 - 0.10 * exp(-(a - lane) * (a - lane) / 0.12) * mid.b * step(0.5, t);       // goteo de aceite
	// parches de asfalto y grietas
	vec2 pc = floor(vec2(s / 23.0, u / 3.5));
	float ph = fract(sin(dot(pc, vec2(91.7, 41.3))) * 437.5);
	col *= 1.0 - 0.20 * step(0.94, ph) * band(fract(s / 23.0), 0.1, 0.55 + 0.4 * ph, 0.004);
	float wear = smoothstep(0.25, 0.6, t1.r * 1.6 + mid.g * 0.55);
	paint = clamp(paint, 0.0, 1.0) * mix(0.55, 0.95, wear);
	col = mix(col, vec3(0.80) * mix(0.82, 1.0, big.g), paint);
	rough = mix(rough, 0.55, paint);
	float dry = 1.0 - step(abs(t - 3.25), 0.1);      // bajo el túnel no se moja
	float pud = dry * smoothstep(0.52, 0.68, big.a * 0.55 + mid.r * 0.55 + 0.05 * a / max(hw, 1.0)) * smoothstep(0.45, 0.95, wetness);
	float film = dry * smoothstep(0.05, 0.75, wetness);
	col *= mix(1.0, 0.46, film) * mix(1.0, 0.72, pud);
	rough = mix(rough, mix(0.30, 0.05, pud), film);
	nstr *= mix(1.0, mix(0.42, 0.03, pud), film) * (1.0 - 0.5 * paint);
	if (season.z > 0.5 && dry > 0.5) {      // hojas arrinconadas por el paso de los coches
		vec4 lv = s_leaves(p, 0.55 * smoothstep(hw - 2.6, hw + 0.2, a + (mid.r - 0.5) * 1.8) * step(0.5, t), -VERTEX.z);
		col = mix(col, lv.rgb * mix(1.0, 0.6, film), lv.a);
	}
	if (season.w > 0.5 && dry > 0.5 && (t < 7.5 || t > 8.5)) {
		float side = smoothstep(hw - 0.95, hw - 0.05, a + (mid.r - 0.5) * 1.5) * 0.9 * step(hw, 19.9);      // cruces y explanadas (hw = 20) no tienen arcén
		float lid = smoothstep(0.30, 0.62, snow_road * 1.15 + (mid.r - 0.5) * 0.45 + (big.g - 0.5) * 0.25 - wheel * 0.42 * (1.25 - snow_road)) * step(0.02, snow_road);
		float sn = max(side, lid);
		vec3 sc = s_snow(big.r, mid.g) * mix(vec3(0.72, 0.70, 0.68), vec3(1.0), max(snow_road, 0.25)) * (1.0 - 0.22 * wheel * lid);
		col = mix(col, sc, sn);
		rough = mix(rough, 0.80, sn);
		nstr *= 1.0 - 0.5 * sn;
	}
	vec3 n = texture(tex_n, p * 0.42).xyz;
	n.xy = (n.xy - 0.5) * nstr + 0.5;
	if (rain > 0.02 && film > 0.2) {
		vec4 rp = texture(ripples, p * 0.55), rp2 = texture(ripples, p * 0.55 + 0.5);
		vec4 q = fract(TIME * vec4(1.1, 1.3, 0.9, 1.2) + vec4(0.0, 0.25, 0.5, 0.75));
		float r = dot((rp - 0.5) * (1.0 - q) + (rp2 - 0.5) * q, vec4(1.0));
		n.xy += vec2(r, -r) * 0.10 * rain * mix(0.35, 1.0, pud) * clamp(1.0 + VERTEX.z / 45.0, 0.0, 1.0);
	}
	ALBEDO = col;
	EMISSION = col * lamp_of(wp.xz);
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = mix(0.17, 0.5, film);
	NORMAL_MAP = vec3(n.xy, 1.0);
}
