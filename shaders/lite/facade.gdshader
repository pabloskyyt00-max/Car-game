shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
global uniform float night;
varying flat vec2 info;
varying float up;
#include "res://shaders/season.gdshaderinc"
void vertex() { info = UV2; up = NORMAL.y; }
void fragment() {
	vec3 col = COLOR.rgb;
	if (info.x > 0.0) {
		vec2 g = vec2(UV.x / 3.2, UV.y / 3.45);
		vec2 f = fract(g);
		float st = floor(info.y);
		float m = step(st > 0.5 ? 0.06 : 0.27, f.x) * step(f.x, st > 0.5 ? 0.94 : 0.73) * step(0.25, f.y) * step(f.y, 0.85) * step(UV.y, info.x - 0.9);
		col = mix(col, vec3(0.05, 0.07, 0.085), m);
		EMISSION = vec3(1.0, 0.75, 0.45) * m * night * 0.6 * step(0.6, fract(sin(dot(floor(g), vec2(12.99, 78.23)) + info.y * 40.0) * 43758.5));
	}
	else col = mix(col, s_snow(0.5, 0.5), 0.92 * season.w * step(0.6, up));
	ALBEDO = col;
}
