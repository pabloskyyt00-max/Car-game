shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/livery.gdshaderinc"
uniform vec3 color : source_color = vec3(0.6, 0.02, 0.02);
uniform vec3 color_edge : source_color = vec3(0.2, 0.0, 0.02);
uniform float metallic = 0.6;
uniform float roughness = 0.34;
uniform float dirt = 0.0;
uniform float ao_uv2 = 1.0;
varying float low;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; low = 1.0 - smoothstep(0.12, 0.75, VERTEX.y); }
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
	ALBEDO = mix(c, vec3(0.16, 0.13, 0.10), dirt * low) * (0.4 + 0.6 * ao);
	METALLIC = metallic * 0.6 * (1.0 - 0.75 * ar.a);
	ROUGHNESS = 0.22;
}
