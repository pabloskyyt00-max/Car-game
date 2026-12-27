shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Tramos de rally: camino de tierra con roderas, asfalto viejo, nieve prensada y lo que hay a los lados.
global uniform float wetness;
uniform sampler2D gravel_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;           // 0 tierra, 1 asfalto, 2 nieve, 3 cuneta, 4 monte
uniform vec3 dirt : source_color = vec3(0.5, 0.38, 0.25);
uniform vec3 tint = vec3(1.0);
uniform vec3 rock_tint = vec3(1.0);
uniform float dryness = 0.0;
uniform float sand = 0.0;
uniform float white = 0.0;      // campo nevado
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}
float gray(vec3 c) { return dot(c, vec3(0.34, 0.50, 0.16)); }
vec3 snow(vec2 p, vec4 mid, float dist) {
	float g = texture(noise, p * 0.31).g;
	return vec3(0.36, 0.40, 0.46) * mix(0.90, 1.07, mid.r) * mix(1.0, 0.94 + 0.12 * g, clamp(1.0 - dist / 60.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = wp.xz;
	float dist = -VERTEX.z;
	float near = clamp(1.0 - dist / 90.0, 0.0, 1.0);
	vec4 big = texture(noise, p * 0.0043);
	vec4 mid = texture(noise, p * 0.037);
	vec3 col; vec3 n = vec3(0.5, 0.5, 1.0); float rough = 0.95; float nstr = 1.1; float spec = 0.16;
	float w = smoothstep(0.08, 0.85, wetness);
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	if (kind <= 2) {
		float u = UV.x;
		float s = UV.y;
		float hw = UV2.y;
		float x = u - UV2.x;
		float wob = (texture(noise, vec2(s * 0.0045, 0.31)).r - 0.5) * 1.3;
		float r1 = abs(x - wob * 0.25) - 0.79;
		float r2 = abs(x + wob * 0.9 + 0.55) - 0.77;
		float rut = max(exp(-r1 * r1 / 0.055), 0.6 * exp(-r2 * r2 / 0.05)) * mix(0.55, 1.0, texture(noise, vec2(u * 0.13, s * 0.021)).g);
		float edge = smoothstep(hw - 0.9, hw + 0.1, abs(u) + (mid.g - 0.5) * 0.9);
		vec3 ga = texture(gravel_a, p * 0.62).rgb;
		vec3 gb = texture(gravel_a, p.yx * 0.19 + 0.3).rgb;
		float g = gray(mix(ga, gb, 0.35)) / 0.092;
		vec3 gn = texture(gravel_n, p * 0.62).xyz;
		if (kind == 0) {
			float loose = clamp(1.0 - rut * 1.15, 0.0, 1.0);
			col = dirt * mix(1.0, g, mix(0.32, 0.85, loose)) * mix(0.78, 1.18, big.r) * mix(0.90, 1.10, mid.g);
			col = mix(col, col * vec3(0.74, 0.72, 0.70), rut * 0.75);
			col = mix(col, dirt * 1.28 * g, loose * smoothstep(0.55, 0.8, mid.b) * 0.5);      // gravilla suelta
			col = mix(col, col * vec3(0.80, 0.86, 0.66), edge * 0.5);
			n = gn;
			nstr = mix(0.35, 1.5, loose);
			// barro y charcos en las roderas
			float pud = smoothstep(0.52, 0.66, big.a * 0.5 + mid.r * 0.42 + rut * 0.22) * smoothstep(0.35, 0.9, wetness);
			col *= mix(1.0, 0.50, w);
			col = mix(col, dirt * 0.16, pud);
			rough = mix(mix(0.95, 0.62 - 0.2 * rut, w), 0.06, pud);
			nstr *= mix(1.0, 0.06, pud);
			spec = mix(0.14, 0.5, max(pud, w * 0.6));
		} else if (kind == 1) {
			vec4 t1 = texture(tex_a, p * 0.42);
			vec4 t2 = texture(tex_a, p.yx * 0.093 + 0.37);
			col = mix(t1.rgb, t2.rgb, 0.4) * mix(0.95, 1.55, big.r) * mix(0.86, 1.16, mid.g);
			float crack = 1.0 - smoothstep(0.0, 0.022, abs(texture(noise, p * 0.11).r - 0.5));
			col *= 1.0 - 0.42 * crack * smoothstep(0.45, 0.7, mid.b) * near;
			float patch_ = step(0.80, fract(sin(floor(s / 19.0) * 91.7) * 437.5));
			patch_ *= smoothstep(0.08, 0.10, fract(s / 19.0)) * (1.0 - smoothstep(0.62, 0.64, fract(s / 19.0))) * step(0.0, u * (fract(sin(floor(s / 19.0) * 17.3) * 91.1) - 0.5));
			col *= 1.0 - 0.30 * patch_;
			col = mix(col, vec3(0.03), exp(-r1 * r1 / 0.09) * 0.35);
			float aa = fwidth(s) + 0.01;
			float dash = step(abs(u), 0.055) * smoothstep(0.0, aa, fract(s / 7.0) * 7.0 - 3.6) * smoothstep(0.30, 0.55, mid.r + 0.18);
			col = mix(col, vec3(0.62), dash * 0.75);
			float dust = smoothstep(hw - 1.1, hw - 0.1, abs(u) + (mid.a - 0.5) * 1.1) + COLOR.b * smoothstep(0.35, 0.75, mid.g) * smoothstep(1.0, 2.4, abs(x)) * 0.7;
			dust = clamp(dust, 0.0, 1.0);
			col = mix(col, dirt * g * 0.85, dust * 0.85);
			n = mix(texture(tex_n, p * 0.42).xyz, gn, dust);
			rough = mix(0.88, 0.95, dust);
			float pud = smoothstep(0.54, 0.68, big.a * 0.55 + mid.r * 0.5) * smoothstep(0.45, 0.95, wetness);
			col *= mix(1.0, 0.48, w);
			rough = mix(rough, mix(0.30, 0.05, pud), w);
			nstr *= mix(1.0, mix(0.4, 0.04, pud), w);
			spec = mix(0.16, 0.5, w);
		} else {
			col = snow(p, mid, dist);
			float ice = rut * mix(0.6, 1.0, mid.a);
			col = mix(col, vec3(0.17, 0.21, 0.27) * mix(0.8, 1.1, mid.g), ice * 0.62);
			float grit = smoothstep(0.62, 0.8, texture(noise, p * 0.53).r * 0.6 + rut * 0.35) * near;
			col = mix(col, vec3(0.14, 0.13, 0.12), grit * 0.5);
			n = gn;
			nstr = mix(0.45, 0.2, ice);
			rough = mix(0.80, 0.34, ice);
			spec = mix(0.2, 0.45, ice);
		}
	} else {
		vec3 a = texture(grass_a, p * 0.38).rgb;
		vec3 b = texture(grass_a, p.yx * 0.071 + 0.2).rgb;
		col = mix(a, b, clamp(0.35 + dist * 0.004, 0.35, 0.75));
		float l = dot(col, vec3(0.3, 0.6, 0.1));
		col = mix(vec3(l), col, 0.70);
		float dry = smoothstep(0.42 - 0.3 * dryness, 0.74 - 0.3 * dryness, big.r * 0.6 + mid.a * 0.5);
		col = mix(col, vec3(l * 1.75, l * 1.45, l * 0.78), dry * (0.55 + 0.35 * dryness)) * tint;
		float g = gray(mix(texture(gravel_a, p * 0.45).rgb, texture(gravel_a, p.yx * 0.11).rgb, 0.45)) / 0.092;
		vec3 soil = dirt * g * 0.82 * mix(0.8, 1.15, mid.b);
		col = mix(col, soil * 1.1, sand * smoothstep(0.25, 0.75, 0.5 * big.b + 0.6 * mid.g));
		col *= mix(0.72, 1.22, big.g * 0.5 + mid.r * 0.5);
		n = texture(grass_n, p * 0.38).xyz;
		float bare = smoothstep(0.13, 0.34, slope + (mid.g - 0.5) * 0.16);
		vec3 rock = mix(soil, vec3(0.075, 0.070, 0.064) * g * rock_tint, smoothstep(0.35, 0.65, mid.a * 0.6 + big.g * 0.4));
		if (kind == 3) {
			float d = UV2.x;
			float near_road = 1.0 - smoothstep(0.35, 1.5 + mid.r * 1.6, d);
			col = mix(col, soil * 1.1, max(near_road * smoothstep(0.12, 0.5, mid.g + near_road * 0.45), bare * 0.92));
		}
		col = mix(col, rock, bare * (kind == 4 ? 0.85 : 0.35));
		n = mix(n, texture(gravel_n, p * 0.45).xyz, bare);
		if (white > 0.0) {
			float cover = white * (1.0 - smoothstep(0.30, 0.48, slope + (mid.g - 0.5) * 0.12)) * mix(0.90, 1.0, mid.a);
			col = mix(col, snow(p, mid, dist), cover);
			nstr = mix(nstr, 0.35, cover);
			rough = mix(rough, 0.82, cover);
			w *= 1.0 - cover;
		}
		col *= mix(1.0, 0.62, w);
		rough = mix(rough, 0.66, w);
		spec = mix(spec, 0.35, w);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = spec;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = nstr * clamp(1.2 - dist * 0.012, 0.0, 1.2);
}
