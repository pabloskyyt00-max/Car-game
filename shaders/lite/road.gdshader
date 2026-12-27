shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Asfalto del modo ligero: una textura, la goma de la trazada y las líneas.
global uniform float wetness;
uniform sampler2D tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform float start_s = 330.0;
uniform float track_len = 4688.0;
uniform float grid_side = -1.0;
uniform bool is_pit = false;
uniform bool is_runoff = false;
uniform bool is_street = false;
varying vec2 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float u = UV.x; float s = UV.y; float hw = UV2.y;
	vec3 col = texture(tex_a, wp * 0.16).rgb;
	float paint = 0.0;
	if (is_runoff) paint = 0.8 * step(fract((s + abs(u)) / 14.0), 0.36);
	else if (is_pit) paint = step(8.75, UV2.x) * step(UV2.x, 8.95);
	else {
		float x = u - UV2.x;
		col *= 1.0 - (is_street ? 0.12 : 0.42) * exp(-x * x / 2.6);
		paint = step(hw - 0.36, abs(u)) * step(abs(u), hw - 0.16);
		float ds = s - start_s;
		if (ds > 0.0 && ds < 1.2 && !is_street) paint = mod(floor(u / 0.4) + floor(ds / 0.4), 2.0);
	}
	col = mix(col, is_runoff ? vec3(0.42, 0.11, 0.04) : vec3(0.72), paint);
	ALBEDO = col * mix(1.0, 0.5, wetness);
}
