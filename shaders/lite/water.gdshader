shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.05, 0.20, 0.28);
uniform vec3 shallow : source_color = vec3(0.16, 0.42, 0.50);
varying vec2 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() { ALBEDO = mix(deep, shallow, texture(noise, wp * 0.012 + TIME * vec2(0.006, 0.004)).r); }
