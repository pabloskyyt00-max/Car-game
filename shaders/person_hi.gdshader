shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define HI
#include "res://shaders/person.gdshaderinc"
// Gente de cerca: piel, tela, vaquero, pelo y ojos.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float own = 0.0;            // 1: el detalle de color es «accent»; 0: sale del color de la prenda
uniform vec4 face = vec4(0.3, 0.3, 1.0, 0.0);      // barba de dos días, color de labios, grosor de cejas, raya del ojo
vec3 paint_face(vec3 c, float n, inout float ro) {
	float x = abs(rest.x), y = rest.y, z = rest.z;
	float front = smoothstep(-0.045, -0.062, z);
	c *= mix(vec3(1.0), vec3(1.05, 0.95, 0.93), front * exp(-pow((x - 0.043) / 0.017, 2.0) - pow((y - 1.634) / 0.013, 2.0)));
	c *= mix(vec3(1.0), vec3(1.05, 0.94, 0.92), front * exp(-pow(x / 0.012, 2.0) - pow((y - 1.646) / 0.010, 2.0)));
	float ex = (x - 0.0315) / 0.0150, socket = front * exp(-ex * ex * 0.9 - pow((y - 1.6690) / 0.0110, 2.0));
	c *= 1.0 - 0.22 * socket;
	float brow = 1.6935 + 0.0035 * (1.0 - pow((x - 0.038) / 0.020, 2.0));
	float bw = 0.0036 * face.z * (1.0 - 0.55 * smoothstep(0.030, 0.052, x));
	float b = front * smoothstep(1.25, 0.55, abs(y - brow) / bw) * smoothstep(0.0125, 0.0165, x) * smoothstep(0.0550, 0.0490, x) * (0.70 + 0.5 * n);
	float lid = 1.6685 - (x - 0.0315) * (x - 0.0315) * 14.0, lash = front * smoothstep(0.0165, 0.0135, abs(x - 0.0315)) * smoothstep(0.0012 + 0.0008 * face.w, 0.0002, abs(y - lid - 0.0048));
	c = mix(c, hair_tone * 0.7 + 0.004, clamp(b, 0.0, 0.92));
	c = mix(c, vec3(0.012, 0.008, 0.007), lash * (0.55 + 0.4 * face.w));
	float dip = 0.0022 * exp(-pow(x / 0.0045, 2.0)), up = y > 1.6022 ? (y - 1.6022) / (0.0078 - dip) : (1.6022 - y) / 0.0098;
	float lip = step(z, -0.07) * smoothstep(1.05, 0.80, sqrt(pow(x / 0.0245, 2.0) + up * up));
	c = mix(c, c * mix(vec3(0.88, 0.70, 0.68), vec3(0.80, 0.42, 0.42), face.y), lip);
	ro = mix(ro, 0.34, lip);
	c *= 1.0 - 0.75 * step(z, -0.07) * smoothstep(0.0013, 0.0003, abs(y - 1.6022 - 0.04 * x * step(0.012, x) * (x - 0.012) * 8.0)) * smoothstep(0.0255, 0.0215, x);
	float st = smoothstep(1.628, 1.612, y - 0.040 * smoothstep(-0.06, 0.0, z)) * smoothstep(1.545, 1.562, y) * smoothstep(0.02, -0.01, z) * (1.0 - lip);
	c = mix(c, hair_tone * 0.6 + c * 0.35, st * face.x * (0.45 + 0.9 * n));
	return mix(c, hair_tone, smoothstep(0.35, 0.65, mask.y + (n - 0.5) * 0.5) * 0.92);
}
#include "res://shaders/lamp.gdshaderinc"
void fragment() {
	vec3 a = abs(normalize(bump));
	vec2 uv = a.x > max(a.y, a.z) ? rest.zy : (a.y > a.z ? rest.xz : rest.xy);
	vec3 nf = texture(noise, uv * 9.0).rgb, nz = texture(noise, uv * 2.1 + 0.37).rgb;
	vec3 c = tone;
	float ro = 0.92, sp = 0.30, k = 0.0;
	if (cloth < 0.5) {
		c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.86) * (0.90 + 0.20 * nz.g);
		ro = 0.50 + 0.16 * (nf.g - 0.5);
		if (rest.y > 1.5) c = paint_face(c, nf.g, ro);
		sp = 0.40;
		k = 0.05;
	} else if (cloth < 1.5) {
		c *= 0.80 + 0.34 * nf.g;
		k = 0.24;
	} else if (cloth < 2.5) {
		float worn = smoothstep(0.42, 0.60, rest.y) * smoothstep(0.92, 0.74, rest.y) * smoothstep(0.02, -0.06, rest.z);
		c *= (0.72 + 0.50 * nf.g) * (1.0 + 0.9 * worn * (0.4 + nz.r));
		k = 0.26;
	} else if (cloth < 3.5) {
		float st = texture(noise, vec2(rest.x * 26.0 + rest.z * 17.0, rest.y * 1.6)).g;
		c *= 0.45 + 1.15 * st;
		ro = 0.42 + 0.2 * st;
		sp = 0.45;
		k = 0.12;
	} else if (cloth < 4.5) { c *= 0.85 + 0.3 * nz.g; ro = 0.48; sp = 0.45; }
	else if (cloth < 5.5) { c *= 0.8 + 0.5 * nf.g; ro = 0.55; sp = 0.4; }
	else if (cloth > 6.5 && cloth < 7.5) {
		float r = length(vec2(abs(rest.x) - 0.0312, rest.y - 1.6690));
		c = r < 0.0025 ? vec3(0.005) : (r < 0.0062 ? iris * (0.8 + 260.0 * (r - 0.0025)) * smoothstep(0.0066, 0.0056, r) : vec3(0.50, 0.46, 0.43));
		c *= smoothstep(1.6740, 1.6700, rest.y) * 0.65 + 0.35;
		ro = 0.06; sp = 0.6;
	} else if (cloth > 7.5 && cloth < 8.5) {
		c = mix(tone, accent, own) * (0.82 + 0.30 * nf.g);
		ro = 0.8;
	} else if (cloth > 8.5) { c = mix(vec3(0.045), vec3(0.38, 0.37, 0.35), step(0.2, tone.r)); ro = 0.85; }
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((nf - 0.5) * k, 0.0)).xyz);
	float ao = mix(0.35, 1.0, shade);
	ALBEDO = c * mix(ao, 1.0, 0.35);
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(ro, 0.35, wetness * step(0.5, cloth) * 0.6);
	SPECULAR = sp;
	EMISSION += c * lamp_of((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz) * 0.55;
}
