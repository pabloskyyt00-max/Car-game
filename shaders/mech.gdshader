shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Piezas de mecánica y mobiliario del taller: oclusión en los vértices, óxido y aceite según lo gastada que esté cada una.
uniform vec3 albedo : source_color = vec3(0.6);
uniform float metal = 0.8;
uniform float rough = 0.4;
uniform float rusty = 0.0;
uniform float oily = 0.0;
uniform float scl = 5.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_e = 0.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 a = abs(ln);
	vec2 uv = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	float lod = max(0.0, log2(length(fwidth(lp)) * scl * 400.0 + 0.0001));
	vec3 n1 = textureLod(noise, uv * scl, lod).rgb, n2 = textureLod(noise, uv * scl * 0.27 + 0.3, max(0.0, lod - 1.9)).rgb;
	vec3 c = albedo * (0.90 + 0.13 * n1.r + 0.09 * n2.r);
	float m = metal, r = rough + (n1.r - 0.5) * 0.12;
	float oil = clamp(oily * 1.5 * smoothstep(0.30, 0.62, n2.r + 0.25 * (1.0 - COLOR.r)), 0.0, 0.92);
	c = mix(c, vec3(0.030, 0.024, 0.017), oil); m *= 1.0 - oil; r = mix(r, 0.30 + 0.35 * n1.g, oil);
	float ru = rusty > 0.0 ? smoothstep(0.62 - rusty * 0.62, 0.74 - rusty * 0.50, n2.g * 0.45 + n2.r * 0.15 + n1.g * 0.4) : 0.0;
	c = mix(c, mix(vec3(0.115, 0.036, 0.012), vec3(0.33, 0.12, 0.035), n1.r) * (0.75 + 0.5 * n1.r), ru); m = mix(m, 0.05, ru); r = mix(r, 0.93, ru);
	ALBEDO = c * COLOR.r; METALLIC = m; ROUGHNESS = clamp(r, 0.05, 1.0); SPECULAR = 0.5;
	AO = COLOR.r; AO_LIGHT_AFFECT = 0.4;
	EMISSION = glow * glow_e;
}
