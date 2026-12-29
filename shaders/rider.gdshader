shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Mono y casco del piloto. Color del vértice: R mono, G detalle, B negro, nada: visera. Alfa: oclusión.
uniform vec3 suit : source_color = vec3(0.10, 0.12, 0.2);
uniform vec3 trim : source_color = vec3(0.6, 0.05, 0.04);
uniform vec3 shell : source_color = vec3(0.5, 0.01, 0.01);
uniform vec3 band : source_color = vec3(0.8, 0.8, 0.78);
uniform vec4 head = vec4(0.0, 1e6, 0.0, 0.0);      // versión ligera: dónde queda el casco (centro y radio)
uniform bool inside = false;      // en primera persona del propio cuerpo solo se ven antebrazos y piernas: los hombros quedan pegados a los ojos
void vertex() { UV.y = step(distance(VERTEX, head.xyz), head.w); }
void fragment() {
	if (inside && (UV.x > 0.62 || length(VERTEX) < 0.42)) discard;
	vec3 k = COLOR.rgb;
	float s = max(k.r + k.g + k.b, 0.001), visor = 1.0 - smoothstep(0.15, 0.5, s), h = step(0.5, UV.y);
	k = smoothstep(vec3(0.42), vec3(0.58), k / s);
	vec3 c = mix(suit, shell, h) * k.r + mix(trim, band, h) * k.g + vec3(0.014) * k.b;
	float ao = COLOR.a;
	ALBEDO = mix(c, vec3(0.012, 0.014, 0.018), visor) * mix(0.55, 1.0, ao);
	if (!FRONT_FACING) {      // el corte de la manga, macizo
		ALBEDO = suit * 0.7;
		NORMAL = normalize(mix(normalize(-VERTEX), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.6));
		ao = 1.0;
	}
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(mix(0.46, 0.16, h), 0.05, visor);
	SPECULAR = mix(0.42, 0.6, max(h, visor));
}
