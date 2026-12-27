shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float rain;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform float start_s = 330.0;
uniform float track_len = 4688.0;
uniform float grid_side = -1.0;
uniform bool is_pit = false;     // zona de boxes: sin trazada ni líneas de borde
uniform bool is_runoff = false;  // escapatoria pintada
uniform float detail = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float band(float x, float a, float b, float aa) { return smoothstep(a - aa, a + aa, x) * (1.0 - smoothstep(b - aa, b + aa, x)); }
void fragment() {
	float u = UV.x;
	float s = UV.y;
	float hw = UV2.y;
	vec2 p = wp.xz;
	vec4 t1 = texture(tex_a, p * 0.42);
	vec4 t2 = texture(tex_a, p.yx * 0.093 + 0.37);
	vec4 big = texture(noise, p * 0.006);
	vec4 mid = texture(noise, p * 0.041);
	vec3 col = mix(t1.rgb, t2.rgb, 0.35) * mix(0.82, 1.16, big.r) * mix(0.93, 1.07, mid.g);
	float rough = 0.86 + 0.08 * (t1.r - 0.3);
	float nstr = 0.9;
	float paint = 0.0;
	vec3 pcol = vec3(0.86);
	float aa_u = fwidth(u) * 0.75 + 0.004;
	float aa_s = fwidth(s) * 0.75 + 0.004;
	if (is_runoff) {
		float k = fract((s + abs(u) * 1.0) / 14.0);
		paint = 0.88 * band(k, 0.0, 0.36, fwidth(s) * 0.08 + 0.002);
		pcol = vec3(0.55, 0.13, 0.045);
	} else if (is_pit) {
		col *= 1.16;
		float d = UV2.x;
		paint = max(band(d, 8.75, 8.9, aa_u), band(d, 13.0, 13.12, aa_u));
		paint *= step(110.0, s) * step(s, 510.0);
		float boxl = step(150.0, s) * step(s, 440.0) * band(d, 13.12, 19.5, aa_u) * band(fract((s - 150.0) / 25.0) * 25.0, 0.0, 0.14, aa_s);
		paint = max(paint, boxl);
		float stain = smoothstep(0.55, 0.75, mid.a) * band(d, 13.5, 19.0, 0.6);
		col *= 1.0 - 0.35 * stain;
	} else {
		float x = u - UV2.x;
		float braking = COLOR.g;
		float curv = COLOR.b;
		float groove = exp(-x * x / 2.6) * (0.30 + 0.34 * braking + 0.22 * curv);
		float tt = abs(x) - 0.82;
		float marks = exp(-tt * tt / 0.035) * braking * (0.25 + 0.55 * smoothstep(0.35, 0.75, texture(noise, vec2(u * 0.9, s * 0.011)).g));
		float rub = clamp((groove + marks) * mix(0.75, 1.15, mid.r), 0.0, 0.85);
		col = mix(col, vec3(0.026, 0.026, 0.028), rub);
		rough -= 0.16 * rub;
		nstr *= 1.0 - 0.45 * rub;
		float dust = smoothstep(2.6, 5.0, abs(x)) * curv * 0.16;
		col = mix(col, vec3(0.30, 0.275, 0.235), dust * mid.g);
		// juntas de extendido y parches
		float joint = 1.0 - smoothstep(0.0, 0.03 + aa_u, abs(abs(u) - hw * 0.5));
		col *= 1.0 - 0.28 * joint * step(0.35, mid.r);
		float patch_ = step(0.985, fract(sin(floor(s / 37.0) * 91.7) * 437.5)) * band(fract(s / 37.0), 0.1, 0.7, 0.002) * band(u, -hw * 0.5, hw * 0.45, 0.02);
		col *= 1.0 - 0.22 * patch_;
		// líneas de borde
		paint = band(abs(u), hw - 0.34, hw - 0.17, aa_u);
		// meta a cuadros y parrilla
		float ds = s - start_s;
		if (ds > -1.0 && ds < 1.6) {
			float q = band(ds, 0.0, 1.2, aa_s) * step(abs(u), hw - 0.34);
			float chk = mod(floor(u / 0.4) + floor(ds / 0.4), 2.0);
			paint = max(paint, q);
			pcol = mix(pcol, vec3(chk > 0.5 ? 0.86 : 0.03), q);
		}
		if (ds < -5.0 && ds > -200.0) {
			float k = floor((-ds - 6.0) / 8.0);
			float loc = (-ds - 6.0) - k * 8.0;   // 0 en el frente del hueco
			float side = mod(k, 2.0) < 0.5 ? grid_side : -grid_side;
			float lat = u - side * hw * 0.42;
			float br = band(loc, 0.0, 0.14, aa_s) * band(abs(lat), -1.0, 1.25, aa_u);
			br = max(br, band(loc, 0.0, 1.1, aa_s) * band(abs(lat), 1.11, 1.25, aa_u));
			paint = max(paint, br * step(0.0, k) * step(k, 21.0));
		}
	}
	float wear = smoothstep(0.25, 0.6, t1.r * 1.6 + mid.g * 0.55);
	paint *= mix(0.72, 1.0, wear);
	col = mix(col, pcol * mix(0.82, 1.0, big.g), paint);
	rough = mix(rough, 0.55, paint);
	nstr *= 1.0 - 0.5 * paint;
	// agua: primero oscurece, luego película, luego charcos en las zonas bajas
	float pud = smoothstep(0.50, 0.66, big.a * 0.55 + mid.r * 0.55 + 0.05 * abs(u) / max(hw, 1.0));
	pud *= smoothstep(0.45, 0.95, wetness);
	float film = smoothstep(0.05, 0.75, wetness);
	col *= mix(1.0, 0.46, film);
	col = mix(col, col * 0.72, pud);
	rough = mix(rough, mix(0.30, 0.05, pud), film);
	nstr *= mix(1.0, mix(0.42, 0.03, pud), film);
	vec3 n = texture(tex_n, p * 0.42).xyz;
	n.xy = (n.xy - 0.5) * nstr * detail + 0.5;
	if (rain > 0.02 && film > 0.2) {
		vec4 rp = texture(ripples, p * 0.55);
		vec4 rp2 = texture(ripples, p * 0.55 + 0.5);
		vec4 ph = fract(TIME * vec4(1.1, 1.3, 0.9, 1.2) + vec4(0.0, 0.25, 0.5, 0.75));
		float w = dot((rp - 0.5) * (1.0 - ph) + (rp2 - 0.5) * ph, vec4(1.0));
		n.xy += vec2(dFdx(w), dFdy(w)) * 0.0 + vec2(w, -w) * 0.10 * rain * mix(0.35, 1.0, pud) * clamp(1.0 + VERTEX.z / 45.0, 0.0, 1.0);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = mix(0.17, 0.5, film);
	NORMAL_MAP = vec3(n.xy, 1.0);
	AO = mix(1.0, 0.9, 1.0 - t1.r);
}
