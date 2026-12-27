shader_type spatial;
render_mode diffuse_lambert;
// Semáforos: el color sale del reloj del mundo, el mismo que obedece el tráfico. INSTANCE_CUSTOM = (eje, desfase 0..1).
uniform float reloj = 0.0;
uniform float ciclo = 26.0;
varying flat vec2 info;
void vertex() { info = INSTANCE_CUSTOM.xy; }
void fragment() {
	vec3 col = COLOR.rgb;
	vec3 em = vec3(0.0);
	if (UV.x > 0.0) {      // la cara con las tres luces: UV.y 0 arriba .. 1 abajo
		float t = mod(reloj + info.y * ciclo + (info.x > 0.5 ? ciclo * 0.5 : 0.0), ciclo);
		int st = t < 11.0 ? 2 : (t < 13.0 ? 1 : 0);
		vec2 q = vec2((UV.x - 0.5) * 0.36, fract(UV.y * 3.0) * 0.32 - 0.16);
		int k = int(floor(UV.y * 3.0));
		float d = 1.0 - smoothstep(0.105, 0.120, length(q));
		vec3 c = k == 0 ? vec3(1.0, 0.04, 0.02) : (k == 1 ? vec3(1.0, 0.45, 0.02) : vec3(0.05, 1.0, 0.35));
		col = mix(col, c * 0.10, d);
		em = c * d * (k == st ? 4.0 : 0.0);
	}
	ALBEDO = col;
	ROUGHNESS = 0.6;
	EMISSION = em;
}
