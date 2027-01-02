shader_type spatial;
render_mode diffuse_burley;
// Terreno del mundo abierto. COLOR = (bosque, arena, cultivo, roca). La vista lejana usa el mismo aspecto y se hunde
// bajo la zona ya cargada al detalle («cerca»: x mínima, z mínima, x máxima, z máxima).
global uniform float wetness;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform bool far = false;
uniform int kind = 0;        // 0 terreno · 1 calzada lejana · 2 manzana lejana
uniform vec4 cerca = vec4(0.0);
varying vec3 wp;
varying vec3 wn;
#include "res://shaders/season.gdshaderinc"
#include "res://shaders/lamp.gdshaderinc"
void vertex() {
	if (far) {
		vec2 a = min(VERTEX.xz - cerca.xy, cerca.zw - VERTEX.xz);
		VERTEX.y -= 60.0 * step(kind == 0 ? 90.0 : 24.0, min(a.x, a.y));
	}
	wp = VERTEX;
	wn = NORMAL;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = wp.xz;
	float dist = -VERTEX.z;
	vec4 big = texture(noise, p * 0.0031), mid = texture(noise, p * 0.027);
	vec3 col, n = vec3(0.5, 0.5, 1.0);
	if (kind == 1) col = mix(vec3(0.115, 0.115, 0.12) * mix(0.8, 1.2, big.r), s_snow(big.r, mid.g), 0.85 * snow_road);
	else if (kind == 2) col = mix(vec3(0.24, 0.235, 0.22) * mix(0.8, 1.2, mid.r), s_snow(big.r, mid.g), 0.45 * season.w);
	else {
		vec3 a = texture(grass_a, p * 0.38).rgb, b = texture(grass_a, p.yx * 0.071 + 0.2).rgb;
		col = mix(a, b, clamp(0.35 + dist * 0.004, 0.35, 0.75));
		float l = dot(col, vec3(0.3, 0.6, 0.1));
		col = mix(vec3(l), col, 0.72);
		float dry = smoothstep(0.36 - 0.16 * season.y, 0.70 - 0.16 * season.y, big.r * 0.6 + mid.a * 0.5) * (1.0 - 0.75 * season.x);
		col = mix(col, vec3(l * 1.75, l * 1.45, l * 0.78), dry * (0.6 + 0.25 * season.y));
		col = mix(col, l * vec3(0.72, 1.24, 0.34), 0.45 * season.x);
		col = mix(col, l * vec3(1.45, 1.12, 0.60), 0.40 * season.z);
		// cultivos: parcelas con su color y sus surcos
		vec2 q = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p / vec2(118.0, 74.0) + (mid.gb - 0.5) * 0.05;
		vec2 c = floor(q), f = abs(fract(q) - 0.5);
		float id = h1(c), hedge = smoothstep(0.462, 0.485, max(f.x, f.y));
		vec3 crop = id < 0.28 ? vec3(0.30, 0.25, 0.10) : (id < 0.52 ? vec3(0.125, 0.165, 0.045) : (id < 0.70 ? vec3(0.17, 0.115, 0.07) : (id < 0.86 ? vec3(0.21, 0.23, 0.07) : vec3(0.36, 0.31, 0.15))));
		float fur = sin((id < 0.5 ? q.x * 118.0 : q.y * 74.0) * 3.1) * clamp(1.0 - dist * 0.010, 0.0, 1.0);
		crop *= mix(0.80, 1.2, mid.r) * (1.0 + 0.16 * fur);
		col = mix(col, mix(crop, vec3(0.035, 0.055, 0.02), hedge * 0.75), COLOR.b * 0.85);
		// suelo de bosque; de lejos, las copas
		float fo = smoothstep(0.25, 0.75, COLOR.r + (mid.g - 0.5) * 0.7);
		float tuft = texture(noise, p * 0.055).g, kindof = texture(noise, p * 0.013 + 0.31).b;
		vec3 can = vec3(0.036, 0.056, 0.022) * mix(0.55, 1.5, tuft);
		can = mix(can, mix(vec3(0.17, 0.085, 0.016), vec3(0.13, 0.036, 0.010), tuft) * mix(0.7, 1.4, big.b), season.z * smoothstep(0.38, 0.52, kindof));
		can = mix(can, vec3(0.045, 0.072, 0.020) * mix(0.6, 1.5, tuft), season.x * 0.7);
		can = mix(can, mix(vec3(0.085, 0.080, 0.078), vec3(0.34, 0.36, 0.40), tuft), season.w * 0.85);
		col = mix(col, far ? can : mix(vec3(0.085, 0.075, 0.042), can, 0.35) * mix(0.8, 1.3, l * 2.0), fo * (far ? 0.92 : 0.70));
		vec3 rock = texture(gravel_a, p * 0.05).rgb * vec3(0.72, 0.66, 0.60) * mix(0.8, 1.15, big.r);
		col = mix(col, rock, smoothstep(0.25, 0.75, COLOR.a + (mid.b - 0.5) * 0.5) * 0.85);
		col = mix(col, texture(gravel_a, p * 0.23).rgb * vec3(1.35, 1.12, 0.82) * 0.6 + vec3(0.16, 0.13, 0.085), smoothstep(0.3, 0.7, COLOR.g));
		col *= mix(0.76, 1.18, big.g * 0.5 + mid.r * 0.5);
		float open = (1.0 - smoothstep(0.1, 0.4, COLOR.g)) * (1.0 - smoothstep(0.2, 0.6, COLOR.a));
		if (season.x > 0.5) { vec4 fl = s_flowers(p, 0.34 * smoothstep(0.42, 0.62, mid.g * 0.6 + big.b * 0.5) * open * (1.0 - 0.7 * COLOR.b) * (1.0 - fo), dist); col = mix(col, fl.rgb, fl.a); }
		if (season.z > 0.5) { vec4 lv = s_leaves(p, clamp(0.06 + 0.8 * fo, 0.0, 0.8) * open, dist); col = mix(col, lv.rgb * mix(0.8, 1.1, mid.r), lv.a); }
		// la nieve se queda en lo llano, asoma la hierba y no cuaja en las paredes ni del todo en la arena
		float sn = season.w * (1.0 - smoothstep(0.30, 0.55, 1.0 - clamp(wn.y, 0.0, 1.0))) * smoothstep(0.02, 0.30, 0.62 * mid.r + 0.5 * big.g) * mix(1.0, 0.45, smoothstep(0.3, 0.7, COLOR.g)) * mix(1.0, far ? 0.45 : 0.86, fo);
		col = mix(col, s_snow(big.r, mid.g), 0.94 * sn);
		n = far ? n : texture(grass_n, p * 0.38).xyz;
	}
	float w = smoothstep(0.1, 0.9, wetness);
	ALBEDO = col * mix(1.0, 0.62, w);
	if (!far) EMISSION = ALBEDO * lamp_of(wp.xz);
	ROUGHNESS = mix(0.95, 0.62, w);
	SPECULAR = mix(0.18, 0.4, w);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = clamp(1.3 - dist * 0.012, 0.0, 1.3) * (1.0 - 0.7 * season.w);
}
