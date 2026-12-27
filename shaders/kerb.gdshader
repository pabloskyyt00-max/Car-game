shader_type spatial;
global uniform float wetness;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float k = fract(UV.y / 3.2);
	float aa = fwidth(UV.y / 3.2) + 0.002;
	float red = smoothstep(0.5 - aa, 0.5 + aa, k) * (1.0 - smoothstep(1.0 - aa, 1.0, k));
	vec3 c = texture(concrete, wp.xz * 0.5).rgb;
	vec4 m = texture(noise, wp.xz * 0.09);
	vec3 col = mix(vec3(0.80), vec3(0.52, 0.022, 0.014), red) * (0.62 + 0.55 * c.r);
	float rub = smoothstep(0.38, 0.72, texture(noise, vec2(UV.x * 0.35, UV.y * 0.02)).g + 0.12) * 0.62;
	col = mix(col, vec3(0.035), rub * smoothstep(0.0, 0.25, UV.x + 0.05));
	col *= mix(0.86, 1.06, m.r);
	float ridge = sin(UV.y * TAU / 0.40);            // estriado transversal
	float w = smoothstep(0.1, 0.9, wetness);
	ALBEDO = col * mix(1.0, 0.7, w);
	ROUGHNESS = mix(0.62, 0.16, w);
	vec3 n = texture(concrete_n, wp.xz * 0.5).xyz;
	n.y += ridge * 0.10 * smoothstep(60.0, 15.0, -VERTEX.z);
	NORMAL_MAP = n;
}
