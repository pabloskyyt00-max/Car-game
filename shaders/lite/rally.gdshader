shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Tramos de rally en la edición Baja: dos texturas y el dibujo de las roderas.
global uniform float wetness;
uniform sampler2D gravel_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;
uniform vec3 dirt : source_color = vec3(0.5, 0.38, 0.25);
uniform vec3 tint = vec3(1.0);
uniform vec3 rock_tint = vec3(1.0);
uniform float sand = 0.0;
uniform float white = 0.0;
varying vec2 wp;
varying float steep;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; steep = 1.0 - NORMAL.y; }
void fragment() {
	float g = dot(texture(gravel_a, wp * 0.31).rgb, vec3(0.34, 0.50, 0.16)) / 0.092;
	float m = texture(noise, wp * 0.013).r;
	vec3 c;
	if (kind <= 2) {
		float x = abs(UV.x - UV2.x) - 0.79;
		float rut = exp(-x * x / 0.07);
		if (kind == 0) c = dirt * mix(1.0, g, 0.6) * (1.0 - 0.30 * rut);
		else if (kind == 1) c = mix(texture(tex_a, wp * 0.16).rgb * 1.25, dirt * g * 0.85, smoothstep(UV2.y - 0.8, UV2.y, abs(UV.x)) * 0.8);
		else c = mix(vec3(0.36, 0.40, 0.46), vec3(0.25, 0.30, 0.37), rut * 0.6);
	} else {
		c = mix(texture(grass_a, wp * 0.16).rgb * tint, dirt * g * 0.85, clamp(sand * 0.7 + (kind == 3 ? 1.0 - smoothstep(0.3, 1.8, UV2.x) : 0.0), 0.0, 1.0));
		c = mix(c, vec3(0.075, 0.070, 0.064) * g * rock_tint, smoothstep(0.14, 0.36, steep));
		c = mix(c, vec3(0.36, 0.40, 0.46), white * (1.0 - smoothstep(0.32, 0.5, steep)));
	}
	c *= 0.78 + 0.42 * m;
	ALBEDO = c * mix(1.0, kind == 2 ? 1.0 : 0.58, wetness);
}
