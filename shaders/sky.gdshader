shader_type sky;
render_mode use_half_res_pass;
uniform vec3 zenith : source_color = vec3(0.09, 0.22, 0.52);
uniform vec3 horizon : source_color = vec3(0.55, 0.68, 0.82);
uniform vec3 ground : source_color = vec3(0.20, 0.20, 0.18);
uniform float golden = 0.0;
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.8);
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform vec3 moon_dir = vec3(-0.4, 0.5, -0.3);
uniform float energy = 1.0;
uniform float cover = 0.35;     // 0 despejado, 1 cubierto
uniform float dark = 0.0;       // nubes de tormenta
uniform float stars = 0.0;
uniform float t = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
float dens(vec2 p) {
	float a = texture(noise, p * 0.11 + vec2(t * 0.0021, t * 0.0012)).r;
	float b = texture(noise, p * 0.37 + vec2(-t * 0.0030, t * 0.0020)).r;
	float c = texture(noise, p * 1.15 + vec2(t * 0.004, 0.0)).g;
	return a * 0.62 + b * 0.27 + c * 0.13;
}
vec3 sky_base(vec3 d) {
	float h = max(d.y, 0.0);
	// Al atardecer solo arde la parte del horizonte donde está el sol; la opuesta queda azul malva.
	float az = clamp(dot(d.xz, sun_dir.xz) / max(length(d.xz) * length(sun_dir.xz), 1e-4) * 0.5 + 0.5, 0.0, 1.0);   // acotado: pow() de un negativo da NaN
	vec3 hz = mix(horizon, mix(zenith * 1.5 + horizon * 0.28, horizon, pow(az, 1.6)), golden);
	vec3 c = mix(hz, zenith, pow(h, 0.42));
	float m = max(dot(d, sun_dir), 0.0);
	c += sun_color * (0.16 * pow(m, 5.0) + 0.30 * pow(m, 48.0)) * smoothstep(-0.18, 0.05, sun_dir.y) * (1.0 - 0.85 * cover);
	return c;
}
vec4 clouds(vec3 d) {
	vec4 cl = vec4(0.0);
	if (d.y > 0.012) {
		vec2 p = d.xz / (d.y + 0.09) * 1.25;
		float n = dens(p);
		float th = mix(0.74, 0.22, cover);
		float a = smoothstep(th, th + mix(0.16, 0.30, cover), n);
		vec2 l = normalize(sun_dir.xz + 1e-4) * 0.22;
		float sh = clamp((dens(p + l) - n) * 3.2 + 0.32, 0.0, 1.0);
		float thick = smoothstep(th, th + 0.42, n);
		float m = max(dot(d, sun_dir), 0.0);
		vec3 lit = mix(vec3(1.0), sun_color, 0.75) * (0.95 + 0.9 * pow(m, 10.0) * (1.0 - thick));
		vec3 shade = mix(zenith, horizon, 0.72) * 0.86;
		vec3 c = mix(lit, shade, clamp(sh * 0.75 + thick * 0.42, 0.0, 1.0));
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.90, 0.95, 1.0) * mix(0.82, 0.30, dark), clamp(cover * 0.9, 0.0, 1.0) * 0.85);
		a *= smoothstep(0.012, 0.16, d.y);
		cl = vec4(c * smoothstep(-0.22, 0.10, sun_dir.y) + vec3(0.010, 0.012, 0.018), a);
	}
	return cl;
}
void sky() {
	vec3 d = EYEDIR;
	if (AT_HALF_RES_PASS || AT_CUBEMAP_PASS) {
		vec4 cl = clouds(d);
		if (AT_HALF_RES_PASS) { COLOR = cl.rgb; ALPHA = cl.a; }
		else {
			vec3 b = d.y > 0.0 ? sky_base(d) : mix(horizon * 0.55, ground, clamp(-d.y * 5.0, 0.0, 1.0));
			COLOR = mix(b, cl.rgb, cl.a) * energy;
		}
	} else {
		vec3 c = d.y > 0.0 ? sky_base(d) : mix(horizon, ground, clamp(-d.y * 5.0, 0.0, 1.0));
		float cosr = dot(d, sun_dir);
		c += sun_color * smoothstep(0.99985, 0.99995, cosr) * 26.0 * (1.0 - 0.96 * cover);
		if (stars > 0.01 && d.y > 0.0) {
			vec3 q = floor(d * 210.0);
			float r = fract(sin(dot(q, vec3(12.99, 78.23, 37.72))) * 43758.5);
			vec3 f = fract(d * 210.0) - 0.5;
			c += vec3(0.9, 0.95, 1.0) * step(0.9968, r) * smoothstep(0.42, 0.05, length(f)) * stars * (0.4 + 0.6 * fract(r * 971.0)) * smoothstep(0.0, 0.25, d.y);
			float md = dot(d, moon_dir);
			c += vec3(0.75, 0.80, 0.88) * smoothstep(0.99988, 0.99994, md) * 1.6 * stars + vec3(0.05, 0.06, 0.08) * pow(max(md, 0.0), 220.0) * stars;
		}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 cl = clouds(d);      // WebGL no tiene pasada a media resolución
#else
		vec4 cl = HALF_RES_COLOR;
#endif
		COLOR = mix(c, cl.rgb, cl.a) * energy;
	}
}
