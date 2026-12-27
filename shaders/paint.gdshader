shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float rain;
#include "res://shaders/livery.gdshaderinc"
uniform vec3 color : source_color = vec3(0.6, 0.02, 0.02);
uniform vec3 color_edge : source_color = vec3(0.2, 0.0, 0.02);  // tono a contraluz (perlados)
uniform float metallic = 0.6;
uniform float roughness = 0.34;
uniform float clearcoat = 1.0;
uniform float flake = 0.6;
uniform float dirt = 0.0;
uniform float ao_uv2 = 1.0;      // 1: oclusión en textura (UV2); 0: oclusión guardada en los vértices
uniform sampler2D flakes : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap;
uniform sampler2D drops : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 fl = texture(flakes, UV * mix(9.0, 26.0, ao_uv2)).xyz;
	float near = clamp(1.0 + VERTEX.z / 9.0, 0.0, 1.0);
	vec3 c = mix(color_edge, color, pow(ndv, 0.65));
	if (pattern > 0) c = livery(c, lp, ln);
	vec4 ad = livery_ads(lp, ln);
	c = mix(c, ad.rgb, ad.a);
	vec4 nb = livery_number(lp, ln);
	c = mix(c, nb.rgb, nb.a);
	float ao = mix(COLOR.r, texture(ao_tex, UV2).r, ao_uv2);
	float grime = dirt * smoothstep(0.75, 0.12, lp.y) * (0.5 + 0.7 * texture(noise, lp.zy * 0.7).g);
	c = mix(c, vec3(0.16, 0.13, 0.10), clamp(grime, 0.0, 0.85));
	ALBEDO = c;
	METALLIC = metallic * (1.0 - grime) * (1.0 - nb.a);
	ROUGHNESS = mix(roughness, 0.85, clamp(grime, 0.0, 1.0));
	SPECULAR = 0.5;
	vec2 nn = (fl.xy - 0.5) * flake * near;
	float cc_r = 0.025;
	if (wetness > 0.05) {
		vec2 duv = abs(ln.y) > 0.5 ? lp.xz : (abs(ln.x) > 0.5 ? lp.zy : lp.xy);
		vec4 d = texture(drops, duv * 2.6 + vec2(0.0, abs(ln.y) > 0.5 ? 0.0 : TIME * 0.05 * rain));
		float m = d.a * wetness * near;
		nn += (d.xy - 0.5) * 1.6 * m;
		ROUGHNESS = mix(ROUGHNESS, 0.06, m);
	}
	NORMAL_MAP = vec3(nn + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	CLEARCOAT = clearcoat * (1.0 - grime);
	CLEARCOAT_ROUGHNESS = cc_r;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
}
