// Luz de las farolas (world/lamp_map.gd): visto desde arriba, cuánta llega a cada punto de la calle
global uniform sampler2D lamp_map : filter_linear, repeat_disable;
global uniform vec4 lamp_at;      // esquina x,z · 1/lado · fuerza (0 de día y fuera de la ciudad)
vec3 lamp_of(vec2 p) {
	if (lamp_at.w <= 0.0) return vec3(0.0);
	vec2 q = (p - lamp_at.xy) * lamp_at.z, e = abs(q - 0.5);
	return vec3(1.0, 0.80, 0.55) * (textureLod(lamp_map, q, 0.0).a * lamp_at.w * (1.0 - smoothstep(0.40, 0.48, max(e.x, e.y))));
}
