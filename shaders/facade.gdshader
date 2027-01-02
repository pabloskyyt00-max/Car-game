shader_type spatial;
render_mode diffuse_burley;
// Fachadas: ventanas por cálculo (4 estilos), escaparates en la planta baja y luces encendidas de noche.
// UV = metros a lo ancho y desde la calle; UV2 = (altura del edificio o -1 si es azotea, estilo + semilla); COLOR = color del muro.
global uniform float wetness;
global uniform float night;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying flat vec2 info;
varying vec3 wp;
#include "res://shaders/lamp.gdshaderinc"
#include "res://shaders/room.gdshaderinc"
varying vec3 wn;
varying float up;
#include "res://shaders/season.gdshaderinc"
void vertex() { info = UV2; up = NORMAL.y; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float band(float x, float a, float b, float aa) { return smoothstep(a - aa, a + aa, x) * (1.0 - smoothstep(b - aa, b + aa, x)); }
void fragment() {
	vec4 nz = texture(noise, wp.xz * 0.021 + wp.y * 0.013);
	vec3 wall = COLOR.rgb * mix(0.82, 1.08, nz.r);
	vec3 col = wall;
	float rough = 0.88, metal = 0.0, spec = 0.3;
	vec3 em = vec3(0.0), side = room_side(wn, wp, UV.x);
	float px = fwidth(UV.x) + fwidth(UV.y);
	if (info.x > 0.0) {
		float st = floor(info.y), sd = fract(info.y);
		float shop = 1.0 - step(4.4, UV.y);
		vec2 g = vec2(UV.x / 3.2, (UV.y - 4.4) / 3.45);
		if (shop > 0.5) g = vec2(UV.x / 6.4, UV.y / 4.4);
		vec2 c = floor(g), f = fract(g);
		vec2 aa = fwidth(vec2(UV.x / 3.2, UV.y / 3.45)) * 0.7 + 0.004;
		vec4 w = st < 0.5 ? vec4(0.27, 0.73, 0.24, 0.80) : (st < 1.5 ? vec4(0.03, 0.97, 0.34, 0.86) : (st < 2.5 ? vec4(0.02, 0.98, 0.05, 0.97) : vec4(0.14, 0.86, 0.10, 0.92)));
		if (shop > 0.5) w = vec4(0.05, 0.95, 0.06, 0.74);
		float m = band(f.x, w.x, w.y, aa.x) * band(f.y, w.z, w.w, aa.y);
		m = mix(m, (w.y - w.x) * (w.w - w.z), clamp(max(aa.x, aa.y) * 2.2 - 0.6, 0.0, 1.0));
		m *= step(UV.y, info.x - 0.9) * step(0.0, UV.y);
		float r = h2(c + sd * 91.0);
		vec3 glass = mix(vec3(0.020, 0.030, 0.038), vec3(0.055, 0.075, 0.085), r);
		float blind = step(0.72, h2(c + 7.3 + sd)) * step(0.45 + 0.4 * r, f.y);
		if (st < 1.5 && shop < 0.5) glass = mix(glass, vec3(0.42, 0.40, 0.36), blind);
		col = mix(wall, glass, m);
		col *= 1.0 - 0.25 * band(f.y, w.w, w.w + 0.05, aa.y) * step(st, 1.5) * (1.0 - shop);      // sombra del dintel
		rough = mix(rough, 0.09, m * (1.0 - blind * 0.8));
		spec = mix(0.3, 0.7, m);
		metal = st > 1.5 && st < 2.5 ? 0.35 * m : 0.0;
		float on = step(shop > 0.5 ? 0.25 : 0.62, h2(c * 1.7 + sd * 37.0));
		vec3 tone = mix(vec3(1.0, 0.72, 0.40), vec3(0.80, 0.90, 1.0), step(0.75, h2(c + 3.1)));
		if (m > 0.01 && (shop > 0.5 || on > 0.5)) {
			vec3 v = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
			vec3 size = shop > 0.5 ? vec3(6.4, 3.5, 4.2 + 3.5 * r) : vec3(3.2, 3.0, 3.4);
			vec3 in_ = room_of(vec2(f.x * size.x, shop > 0.5 ? UV.y : f.y * 3.45 - 0.35), size, vec3(dot(v, side), v.y, -dot(v, wn)), fract(r * 3.7 + sd), shop, smoothstep(0.10, 0.36, px));
			em = in_ * tone * m * (1.0 - blind * (1.0 - shop) * 0.55) * (night * on * (shop > 0.5 ? 1.35 : 0.85) + (1.0 - night) * 0.10 * shop);
		}
		float sign_ = shop * step(0.0, UV.y) * band(f.x, 0.05, 0.95, aa.x) * band(f.y, 0.79, 0.93, aa.y) * step(0.3, h2(c + 5.5 + sd));      // rótulo luminoso
		vec3 hue = rm_c(h2(c + 11.0 + sd), 0.65);
		col = mix(col, hue * 0.30 + 0.02, sign_);
		em += sign_ * night * mix(hue, vec3(1.0, 0.92, 0.8), 0.25) * 0.75;
	} else col = mix(col * mix(0.7, 1.0, nz.g), s_snow(nz.r, nz.b), 0.93 * season.w * smoothstep(0.5, 0.8, up));
	float wet = wetness * 0.4;
	ALBEDO = col * (1.0 - wet * (rough > 0.5 ? 0.6 : 0.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	if (info.x > 0.0 && UV.y < 12.0) em += col * lamp_of(wp.xz) * 0.8 * (1.0 - smoothstep(3.0, 12.0, UV.y));
	EMISSION = em;
}
