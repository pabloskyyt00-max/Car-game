// Pintura de los coches. Con LID, la variante a la que se le puede levantar una tapa (vehicle/hood_kit.gd).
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
#ifndef LID
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
#endif
#ifdef LID
#include "res://shaders/wreck.gdshaderinc"
uniform mat4 to_car = mat4(1.0);
varying vec3 cp;
varying vec3 cn;
void vertex() { lp = VERTEX; ln = NORMAL; cp = (to_car * vec4(VERTEX, 1.0)).xyz; cn = mat3(to_car) * NORMAL; }
#else
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
#endif
void fragment() {
#ifdef LID
	if (gone(zone(cp, normalize(cn)))) discard;
#endif
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 fl = texture(flakes, UV * mix(9.0, 26.0, ao_uv2)).xyz;
	float near = clamp(1.0 + VERTEX.z / 9.0, 0.0, 1.0);
	vec3 c = mix(color_edge, color, pow(ndv, 0.65));
	if (pattern > 0) c = livery(c, lp, ln);
	vec4 ar = livery_art(lp, ln);
	c = mix(c, ar.rgb, ar.a);
	vec4 ad = livery_ads(lp, ln);
	c = mix(c, ad.rgb, ad.a);
	vec4 nb = livery_number(lp, ln);
	c = mix(c, nb.rgb, nb.a);
	float ao = mix(COLOR.r, texture(ao_tex, UV2).r, ao_uv2);
	float wear = clamp((COLOR.r - COLOR.g) * 1.15, 0.0, 1.0), bare = 0.0;      // arañazos: van en el color de los vértices de la chapa golpeada
	if (wear > 0.02) {
		vec2 wq = abs(ln.x) > 0.6 ? lp.zy : (abs(ln.y) > 0.6 ? lp.zx : lp.xy);
		float wa = texture(noise, wq * vec2(0.55, 5.0)).g * 0.6 + texture(noise, wq * vec2(2.3, 1.7)).r * 0.4;
		bare = smoothstep(0.80 - wear * 0.62, 0.86 - wear * 0.58, wa);
		c = mix(c, mix(vec3(0.30, 0.30, 0.29), vec3(0.055), smoothstep(0.45, 0.9, wear) * step(0.5, wa)), bare);
	}
	float grime = dirt * smoothstep(0.75, 0.12, lp.y) * (0.5 + 0.7 * texture(noise, lp.zy * 0.7).g);
	c = mix(c, vec3(0.16, 0.13, 0.10), clamp(grime, 0.0, 0.85));
#ifdef LID
	bool under = only > 0 && !FRONT_FACING;      // la cara de abajo del capó va forrada
	if (under) c = vec3(0.028) * (0.7 + 0.6 * texture(noise, cp.xz * 5.0).g);
#endif
	ALBEDO = c;
	METALLIC = metallic * (1.0 - grime) * (1.0 - nb.a) * (1.0 - 0.75 * ar.a) * (1.0 - bare);
	ROUGHNESS = mix(roughness, 0.85, clamp(max(grime, bare * 0.8), 0.0, 1.0));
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
	CLEARCOAT = clearcoat * (1.0 - grime) * (1.0 - bare);
	CLEARCOAT_ROUGHNESS = cc_r;
#ifdef LID
	if (under) { METALLIC = 0.0; ROUGHNESS = 0.9; CLEARCOAT = 0.0; ao = 0.8; }
#endif
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
}
