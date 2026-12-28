shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, depth_prepass_alpha;
global uniform vec2 wind;
global uniform float wetness;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bare : source_color, filter_linear_mipmap, repeat_disable;      // el mismo árbol sin hojas, para el invierno de lejos
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 1.0;
uniform float bloom = 0.0;      // en flor: el color de la hoja lo pone el tinte
uniform float snow = 0.0;
uniform float cut = 0.42;
uniform bool billboard = false;
uniform bool grass = false;
uniform float height = 10.0;
uniform float leafy = 0.0;      // de hoja caduca: 1; pinos y hierba: 0
#include "res://shaders/season.gdshaderinc"
varying float vary;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vary = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	if (billboard) {   // impostor: gira en Y hacia la cámara
		vec3 d = CAMERA_POSITION_WORLD - o;
		vec3 r = normalize(vec3(d.z, 0.0, -d.x));
		float sc = length(MODEL_MATRIX[1].xyz);
		vec3 w = o + r * VERTEX.x * sc * (vary > 0.5 ? 1.0 : -1.0) + vec3(0.0, VERTEX.y * sc, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
		NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * normalize(normalize(d) * 0.45 + vec3(r.x * UV.x - 0.5 * r.x, 0.85, r.z * UV.x - 0.5 * r.z)));
	}
	if (grass) VERTEX.y *= 1.0 - 0.55 * season.w;      // medio enterrada en la nieve
	float h = clamp(VERTEX.y / height, 0.0, 1.0);
	float ph = TIME * (grass ? 2.4 : 1.1) + o.x * 0.13 + o.z * 0.17;
	float a = (sin(ph) + 0.5 * sin(ph * 2.3 + VERTEX.x)) * h * h * sway;
	VERTEX.xz += wind * a * (grass ? 0.09 : 0.14);
	if (grass) NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	bool naked = billboard && leafy > 0.5 && season.w > 0.5;
	vec4 t = naked ? texture(bare, UV) : texture(tex, UV);
	vec2 px = UV * vec2(textureSize(tex, 0));      // a mano: WebGL no tiene textureQueryLod
	vec2 gx = dFdx(px), gy = dFdy(px);
	float lod = max(0.0, 0.5 * log2(max(max(dot(gx, gx), dot(gy, gy)), 1e-6)));
	ALPHA = min(1.0, t.a * (1.0 + lod * 0.28)) * COLOR.a;      // los mipmaps promedian el alfa: se compensa para no perder hojas a lo lejos
	ALPHA_SCISSOR_THRESHOLD = cut;
	float l = dot(t.rgb, vec3(0.3, 0.6, 0.1));
	vec3 c = mix(mix(vec3(l), t.rgb, 0.82), vec3(0.12 + l * 2.4), bloom) * tint * mix(vec3(0.78, 0.84, 0.74), vec3(1.18, 1.10, 0.98), vary);
	float r2 = fract(vary * 7.31);
	if (leafy > 0.5) {
		vec3 fall = mix(mix(vec3(1.05, 0.62, 0.10), vec3(1.0, 0.34, 0.05), smoothstep(0.15, 0.45, r2)), vec3(0.70, 0.13, 0.04), smoothstep(0.55, 0.9, r2));
		c = mix(c, fall * (0.025 + l * 1.15), season.z * mix(0.94, 0.35, step(0.88, vary)));
		c = mix(c, (0.06 + l * 1.45) * mix(vec3(1.0, 0.72, 0.80), vec3(0.98, 0.95, 0.92), step(0.5, r2)), season.x * step(0.76, vary) * smoothstep(0.10, 0.45, l * 2.2 + r2 * 0.2));
		// en invierno quedan las ramas y la escarcha
		if (!naked) ALPHA *= 1.0 - season.w * step(0.30, s_hash(floor(UV * 13.0) + floor(vary * 50.0)));
		else ALPHA = min(1.0, ALPHA * 1.7);
		c = naked ? mix(vec3(l), t.rgb, 0.7) * mix(0.8, 1.25, vary) : mix(c, vec3(0.115, 0.095, 0.078) * (0.6 + l * 2.0), season.w * 0.9);
	}
	c *= mix(vec3(1.0), vec3(1.04, 1.16, 0.86), season.x * (1.0 - bloom));
	if (grass) c = mix(c, l * vec3(1.9, 1.5, 0.75), 0.55 * season.y + 0.35 * season.z);
	c = mix(c, vec3(0.44, 0.48, 0.55), season.w * (naked ? 0.35 : 1.0) * (grass ? 0.75 : smoothstep(0.30, 0.85, vary * 0.25 + (1.0 - UV.y) * 0.45 + l * 1.5) * mix(0.85, 0.5, leafy)));
	c = mix(c, vec3(0.40, 0.44, 0.50), snow * smoothstep(0.25, 0.75, vary * 0.3 + (1.0 - UV.y) * 0.35 + l * 1.6));      // nieve encima de las ramas
	float occ = COLOR.r;
	if (grass) occ = mix(0.62, 1.0, 1.0 - UV.y);
	ALBEDO = c * mix(0.45, 1.0, occ) * mix(1.0, 0.78, wetness);
	AO = occ;
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.55;
	if (!FRONT_FACING) NORMAL = -NORMAL;      // el motor la invierte en las caras traseras; aquí se quiere la original
}
