// Vinilos y dorsales calculados sobre la forma del coche: x a la derecha, y hacia arriba, z hacia atrás (metros).
uniform int pattern = 0;
uniform vec3 color2 : source_color = vec3(0.8);
uniform vec3 color3 : source_color = vec3(0.02);
uniform vec4 box = vec4(0.9, 1.3, -2.1, 2.1);      // medio ancho, alto, frente, cola
uniform float belt = 0.85;
uniform int number = -1;
uniform float number_z = 0.1;
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;

float lv_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float lv_n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(lv_h(i), lv_h(i + vec2(1.0, 0.0)), f.x), mix(lv_h(i + vec2(0.0, 1.0)), lv_h(i + vec2(1.0, 1.0)), f.x), f.y);
}
float lv_b(float d, float aa) { return 1.0 - smoothstep(-aa, aa, d); }      // 1 si d < 0

vec4 livery_number(vec3 p, vec3 n) {
	if (number < 0) return vec4(0.0);
	vec2 q; float side = step(0.55, abs(n.x));
	if (side < 0.5) return vec4(0.0);
	q = vec2((p.z - number_z) * -sign(p.x), p.y - (belt * 0.62)) / 0.235;
	float r = length(q);
	float aa = fwidth(r) + 0.004;
	float disc = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
	float ring = disc * smoothstep(0.90 - aa, 0.90 + aa, r);
	float two = step(10.0, float(number));
	vec2 t = q / vec2(mix(0.62, 1.05, two), 0.72) * 0.5 + 0.5;
	float ink = 0.0;
	if (t.x > 0.0 && t.x < 1.0 && t.y > 0.0 && t.y < 1.0) {
		float d = float(number);
		float c = t.x;
		if (two > 0.5) { d = t.x < 0.5 ? floor(float(number) / 10.0) : mod(float(number), 10.0); c = fract(t.x * 2.0); }
		ink = texture(digits, vec2((d + clamp(c, 0.02, 0.98)) / 10.0, 1.0 - t.y)).r;
	}
	return vec4(mix(vec3(0.82), vec3(0.015), max(ink, ring)), disc);
}

uniform bool ads_on = false;
uniform sampler2D ads : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 ad_n = vec4(-1.0);      // pegatina de capó, techo, costado delantero y costado trasero (-1: ninguna)
uniform vec4 ad_z = vec4(0.0);       // dónde va el centro de cada una
uniform vec4 ad_w = vec4(0.0);       // ancho en metros

vec4 livery_ads(vec3 p, vec3 n) {
	if (!ads_on) return vec4(0.0);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 512.0;
	int i; vec2 q;
	if (abs(n.x) > 0.55) {
		i = p.z < number_z ? 2 : 3;
		q = vec2((p.z - ad_z[i]) * -sign(p.x), belt * 0.62 - p.y);
	} else {
		if (n.y < 0.30) return vec4(0.0);
		i = p.z < (ad_z.x + ad_z.y) * 0.5 ? 0 : 1;
		q = i == 0 ? vec2(-p.x, ad_z.x - p.z) : vec2(p.x, p.z - ad_z.y);      // el capó se lee de frente y el techo, desde atrás
	}
	float id = ad_n[i], w = ad_w[i];
	if (id < -0.5 || w < 0.05) return vec4(0.0);
	q = q / vec2(w, w * 0.375) + 0.5;
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec4(0.0);
	return textureLod(ads, (vec2(mod(id, 4.0), floor(id / 4.0 + 0.01)) + q) * 0.25, log2(max(px / w, 1.0)));
}

uniform bool art_on = false;
uniform sampler2D art : filter_linear_mipmap_anisotropic, repeat_disable;      // lámina del editor de vinilos, con el color ya multiplicado por el alfa

// Cada lado del coche lee su trozo de la lámina (vehicle/vinyl_sheet.gd). La derivada se toma sobre el coche: entre un lado y otro la lectura salta.
vec4 livery_art(vec3 p, vec3 n) {
	if (!art_on) return vec4(0.0);
	vec3 dx = dFdx(p), dy = dFdy(p);
	float il = 1.0 / (box.w - box.z), iw = 0.5 / box.x, ih = 1.0 / box.y;
	vec2 q, gx, gy; vec4 r;
	if (abs(n.x) > 0.55) {
		float s = p.x < 0.0 ? 1.0 : -1.0;
		q = vec2(s > 0.0 ? (p.z - box.z) * il : (box.w - p.z) * il, 1.0 - p.y * ih);
		gx = vec2(dx.z * il, dx.y * ih); gy = vec2(dy.z * il, dy.y * ih);
		r = vec4(0.0, s > 0.0 ? 0.0 : 0.23, 1.0, 0.23);
	} else if (n.y > 0.30) {
		q = vec2((p.z - box.z) * il, 0.5 - p.x * iw);
		gx = vec2(dx.z * il, dx.x * iw); gy = vec2(dy.z * il, dy.x * iw);
		r = vec4(0.0, 0.46, 1.0, 0.32);
	} else {
		float s = n.z < 0.0 ? -1.0 : 1.0;
		q = vec2(0.5 + s * p.x * iw, 1.0 - p.y * ih);
		gx = vec2(dx.x * iw, dx.y * ih); gy = vec2(dy.x * iw, dy.y * ih);
		r = vec4(s < 0.0 ? 0.0 : 0.5, 0.78, 0.5, 0.22);
	}
	if (q.x < 0.002 || q.x > 0.998 || q.y < 0.004 || q.y > 0.996) return vec4(0.0);
	vec4 t = textureGrad(art, r.xy + r.zw * q, r.zw * gx, r.zw * gy);
	if (t.a < 0.004) return vec4(0.0);
	vec3 k = min(t.rgb / t.a, vec3(1.0));
	return vec4(k * (k * (k * 0.305306011 + 0.682171111) + 0.012522878), t.a);
}

vec3 livery(vec3 c, vec3 p, vec3 n) {
	float hw = box.x, len = box.w - box.z;
	float u = (p.z - box.z) / len;      // 0 en el morro, 1 en la cola
	float ax = abs(p.x);
	float aa = fwidth(ax) + 0.0015, ay = fwidth(p.y) + 0.0015, az = fwidth(p.z) + 0.002;
	float up = smoothstep(0.0, 0.25, n.y + 0.45 * step(0.6, abs(n.z)));
	if (pattern == 1) c = mix(c, color2, lv_b(abs(ax - 0.19) - 0.115, aa) * up);
	else if (pattern == 2) {
		c = mix(c, color2, lv_b(ax - 0.27, aa) * up);
		c = mix(c, color3, lv_b(abs(ax - 0.325) - 0.018, aa) * up);
	} else if (pattern == 3) {
		float b = p.y - (0.30 + 0.05 * u);
		c = mix(c, color2, lv_b(abs(b) - 0.055, ay) * step(0.35, abs(n.x)));
		c = mix(c, color3, lv_b(abs(b - 0.085) - 0.012, ay) * step(0.35, abs(n.x)));
	} else if (pattern == 4) c = mix(c, color2, lv_b(belt + 0.07 - p.y, ay));
	else if (pattern == 5) {
		float l = p.y - (belt * 0.60 + 0.03 * sin(u * 3.1416));
		c = mix(c, color2, lv_b(l, ay));
		c = mix(c, color3, lv_b(abs(l) - 0.010, ay));
	} else if (pattern == 6) {
		float l = (p.z - (box.z + len * 0.52)) + (p.y - 0.5) * 0.9;
		c = mix(c, color2, 1.0 - lv_b(l, az));
		c = mix(c, color3, lv_b(abs(l + 0.09) - 0.030, az));
	} else if (pattern == 7) c = mix(c, color2, lv_b(-p.x, aa));
	else if (pattern == 8) {
		vec2 g = floor(vec2(abs(n.x) > 0.6 ? p.y : p.x, p.z) / 0.105);
		float chk = mod(g.x + g.y, 2.0);
		float f = smoothstep(0.52, 0.80, u + 0.10 * (lv_h(g) - 0.5));
		c = mix(c, color2, chk * step(0.5, f));
	} else if (pattern == 9) {
		vec2 q = abs(n.x) > 0.6 ? p.zy : (abs(n.y) > 0.5 ? p.zx : p.xy + 7.0);
		float a = lv_n(q * 4.2 + 3.1) * 0.65 + lv_n(q * 9.5) * 0.35, b = lv_n(q * 3.7 + 19.0) * 0.65 + lv_n(q * 8.1 + 5.0) * 0.35;
		c = mix(c, color2, smoothstep(0.52, 0.545, a));
		c = mix(c, color3, smoothstep(0.58, 0.605, b));
	} else if (pattern == 10) c = mix(c, color2, smoothstep(0.18, 0.88, u));
	else if (pattern == 11) {
		float zg = abs(fract(p.z * 1.55) - 0.5) * 0.34;
		float l = p.y - (belt * 0.40 + 0.22 * u + zg);
		float s = step(0.35, abs(n.x));
		c = mix(c, color2, lv_b(abs(l) - 0.045, ay * 2.0) * s);
		c = mix(c, color3, lv_b(abs(l + 0.075) - 0.014, ay * 2.0) * s);
	} else if (pattern == 12) {
		float l = ax - hw * mix(0.16, 0.92, pow(clamp(u, 0.0, 1.0), 1.4));
		c = mix(c, color2, lv_b(l, aa) * up);
		c = mix(c, color3, lv_b(abs(l) - 0.012, aa) * up);
	} else if (pattern == 20) {      // coche patrulla: banda ancha a los lados con un filete reflectante
		float b = p.y - belt * 0.62, s = step(0.35, abs(n.x));
		c = mix(c, color2, lv_b(abs(b) - 0.165, ay) * s);
		c = mix(c, color3, lv_b(abs(b + 0.19) - 0.014, ay) * s);
	}
	return c;
}
