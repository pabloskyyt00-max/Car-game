shader_type spatial;
render_mode diffuse_burley;
global uniform float wetness;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;   // 0 arcén, 1 terreno, 2 grava, 3 montaña, 4 plaza, 5 acera
// Carácter de cada paraje
uniform vec3 tint = vec3(1.0);
uniform vec3 rock_tint = vec3(1.0);
uniform float sand = 0.0;
uniform float dryness = 0.0;
uniform float snow_line = 100000.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}
void fragment() {
	vec2 p = wp.xz;
	float dist = -VERTEX.z;
	vec4 big = texture(noise, p * 0.0031);
	vec4 mid = texture(noise, p * 0.027);
	vec3 col; vec3 n; float rough = 0.95;
	if (kind == 2) {
		vec3 a = texture(gravel_a, p * 0.55).rgb;
		vec3 b = texture(gravel_a, p.yx * 0.17).rgb;
		float rake = 0.92 + 0.08 * sin(UV.x * 9.0 + mid.r * 2.0);
		col = mix(a, b, 0.35) * mix(0.85, 1.12, mid.g) * rake;
		n = texture(gravel_n, p * 0.55).xyz;
		rough = 0.92;
	} else if (kind >= 4) {      // ciudad: losas y asfalto viejo (la textura de grava trae hormigón)
		vec2 q = kind == 4 ? p / 6.0 : vec2(UV.y, UV2.x) / 1.2;
		vec2 f = abs(fract(q) - 0.5);
		vec2 aa = fwidth(q) + 0.006;
		float joint = max(smoothstep(0.5 - aa.x * 1.5, 0.5, f.x), smoothstep(0.5 - aa.y * 1.5, 0.5, f.y)) * clamp(1.0 - dist * 0.012, 0.0, 1.0);
		col = texture(gravel_a, p * 0.21).rgb * (kind == 4 ? vec3(0.44, 0.44, 0.45) : vec3(0.74, 0.72, 0.69)) * mix(0.75, 1.15, mid.r) * mix(0.85, 1.1, big.g);
		col *= 1.0 - 0.4 * joint;
		if (kind == 5) col = mix(col, vec3(0.62), (1.0 - smoothstep(0.14, 0.18, UV2.x)) * 0.5);      // bordillo
		n = texture(gravel_n, p * 0.21).xyz;
		rough = 0.85;
	} else {
		vec3 a = texture(grass_a, p * 0.38).rgb;
		vec3 b = texture(grass_a, p.yx * 0.071 + 0.2).rgb;
		col = mix(a, b, clamp(0.35 + dist * 0.004, 0.35, 0.75));
		float l = dot(col, vec3(0.3, 0.6, 0.1));
		col = mix(vec3(l), col, 0.70);
		float dry = smoothstep(0.42 - 0.3 * dryness, 0.74 - 0.3 * dryness, big.r * 0.6 + mid.a * 0.5);
		col = mix(col, vec3(l * 1.75, l * 1.45, l * 0.78), dry * (0.55 + 0.35 * dryness)) * tint;
		if (sand > 0.0) {
			vec3 sd = mix(texture(gravel_a, p * 0.23).rgb, vec3(0.30), 0.6) * vec3(1.42, 1.06, 0.70) * mix(0.8, 1.2, big.b);
			col = mix(col, sd, sand * smoothstep(0.12, 0.42, 0.55 * sand + 0.4 * mid.b));
		}
		col *= mix(0.72, 1.22, big.g * 0.5 + mid.r * 0.5);
		n = texture(grass_n, p * 0.38).xyz;
		if (kind == 0) {
			float d = UV2.x;
			float mow = step(0.5, fract(UV.y / 16.0)) * 0.16 - 0.08;     // franjas de siega
			col *= 1.0 + mow * smoothstep(1.5, 4.0, d);
			float dirt = (1.0 - smoothstep(0.15, 1.5 + mid.r * 1.6, d)) * 0.8;
			vec3 soil = texture(gravel_a, p * 0.9).rgb * vec3(0.62, 0.52, 0.42);
			col = mix(col, soil, dirt * smoothstep(0.2, 0.55, mid.g + dirt * 0.25));
		} else {
			float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
			vec3 rock = texture(gravel_a, p * 0.05).rgb * vec3(0.66, 0.62, 0.58) * rock_tint;
			col = mix(col, rock, smoothstep(0.10, 0.28, slope) * (kind == 3 ? 0.8 : 0.5));
			if (kind == 3) {
				float f = smoothstep(0.36, 0.60, mid.g * 0.5 + texture(noise, p * 0.0009).r * 0.7) * (1.0 - smoothstep(0.32, 0.5, slope));
				col = mix(col * 0.85, vec3(0.045, 0.066, 0.034), f * 0.9 * (1.0 - sand));
				float sn = smoothstep(snow_line - 60.0, snow_line + 90.0, wp.y + (mid.r - 0.5) * 160.0 + (big.g - 0.5) * 120.0) * (1.0 - smoothstep(0.42, 0.62, slope));
				col = mix(col, vec3(0.80, 0.83, 0.88), sn);
				n = vec3(0.5, 0.5, 1.0);
			}
		}
	}
	float w = smoothstep(0.1, 0.9, wetness);
	col *= mix(1.0, 0.62, w);
	rough = mix(rough, 0.62, w);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.18, 0.4, w);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = clamp(1.3 - dist * 0.012, 0.0, 1.3);
}
