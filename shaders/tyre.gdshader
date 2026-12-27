shader_type spatial;
global uniform float wetness;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_off = vec3(0.0);
uniform float dirt = 0.0;
uniform float worn = 0.0;
uniform float tread = 0.0;
void fragment() {
	vec3 c = mix(vec3(0.016), vec3(0.030, 0.029, 0.028), worn * tread);
	ALBEDO = mix(c, vec3(0.15, 0.12, 0.08), dirt * 0.65);
	ROUGHNESS = mix(mix(0.78, 0.92, tread), 0.32, wetness * 0.7);
	SPECULAR = 0.35;
	NORMAL_MAP = texture(nrm, UV * uv_scale.xy + uv_off.xy).xyz;
	NORMAL_MAP_DEPTH = mix(1.0, 0.45, worn * tread);
	AO = texture(ao_tex, UV2).r;
}
