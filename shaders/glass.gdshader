shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
global uniform float wetness;
global uniform float rain;
uniform vec3 tint : source_color = vec3(0.02, 0.025, 0.028);
uniform float opacity = 0.24;
uniform float tintv = 0.0;        // lunas tintadas
uniform float inside = 0.0;        // 1 = la cámara está en el habitáculo
uniform float slide = 0.0;         // cuánto han resbalado ya las gotas: con TIME * velocidad saltaban al acelerar
uniform sampler2D drops : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
#include "res://shaders/crack.gdshaderinc"
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = tint;
	METALLIC = 0.0;
	ROUGHNESS = 0.03;
	SPECULAR = mix(0.6, 0.22, inside);
	float a = mix(mix(opacity, 0.90, tintv), 0.045 + 0.30 * tintv, inside) + f * mix(0.5, 0.10, inside);
	vec2 n = vec2(0.5);
	if (wetness > 0.25 && rain > 0.02) {
		vec2 duv = lp.xz * 1.9;
		duv.y -= slide;
		vec4 d = texture(drops, duv);
		vec4 d2 = texture(drops, lp.xz * 3.7 + vec2(0.3, floor(TIME * 1.5) * 0.37));
		float m = max(d.a, d2.a * 0.7) * rain;
		n += (max(d.a, 0.0) > 0.4 ? (d.xy - 0.5) : (d2.xy - 0.5)) * 1.8 * m;
		a = max(a, m * 0.30);
		ALBEDO = mix(tint, vec3(0.30, 0.33, 0.36), m * 0.4);
	}
	if (cracked) {
		float k = crack(lp, normalize(ln));
		if (k < 0.0) discard;
		ALBEDO = mix(ALBEDO, vec3(0.80, 0.86, 0.86), k);
		ROUGHNESS = mix(0.03, 0.5, k);
		a = max(a, k * 0.85);
	}
	NORMAL_MAP = vec3(n, 1.0);
	ALPHA = clamp(a, 0.0, 0.92);
}
