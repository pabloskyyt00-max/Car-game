shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/livery.gdshaderinc"
#include "res://shaders/lite/env.gdshaderinc"
uniform vec3 color : source_color = vec3(0.6, 0.02, 0.02);
uniform vec3 color_edge : source_color = vec3(0.2, 0.0, 0.02);
uniform float metallic = 0.6;
uniform float roughness = 0.34;
uniform float dirt = 0.0;
uniform float ao_uv2 = 1.0;
varying float low;
varying vec3 lp;
varying vec3 ln;
varying vec3 lmp;
#include "res://shaders/lamp.gdshaderinc"
void vertex() { lmp = lamp_of((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz) * (0.30 + 0.70 * max((MODEL_MATRIX * vec4(NORMAL, 0.0)).y, 0.0)); lp = VERTEX; ln = NORMAL; low = 1.0 - smoothstep(0.12, 0.75, VERTEX.y); }
void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ao = mix(COLOR.r, 1.0, ao_uv2);
	vec3 c = mix(color_edge, color, ndv);
	if (pattern > 0) c = livery(c, lp, ln);
	vec4 ar = livery_art(lp, ln);
	c = mix(c, ar.rgb, ar.a);
	vec4 ad = livery_ads(lp, ln);
	c = mix(c, ad.rgb, ad.a);
	vec4 nb = livery_number(lp, ln);
	c = mix(c, nb.rgb, nb.a);
	float wear = clamp((COLOR.r - COLOR.g) * 1.15, 0.0, 1.0), bare = 0.0;
	if (wear > 0.02) {
		vec2 wq = abs(ln.x) > 0.6 ? lp.zy : (abs(ln.y) > 0.6 ? lp.zx : lp.xy);
		bare = smoothstep(0.80 - wear * 0.62, 0.86 - wear * 0.58, lv_n(wq * vec2(9.0, 70.0)) * 0.6 + lv_n(wq * vec2(37.0, 26.0)) * 0.4);
		c = mix(c, vec3(0.22), bare);
	}
	ALBEDO = mix(c, vec3(0.16, 0.13, 0.10), dirt * low) * (0.4 + 0.6 * ao);
	METALLIC = metallic * 0.35 * (1.0 - 0.75 * ar.a) * (1.0 - bare);
	ROUGHNESS = mix(0.22, 0.8, bare);
	float k = 1.0 - ndv; k *= k; k *= k;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	EMISSION = env_of(r, 0.30) * (0.055 + 0.75 * k) * (1.0 - bare) * (1.0 - 0.8 * dirt * low) * ao + ALBEDO * lmp;
}
