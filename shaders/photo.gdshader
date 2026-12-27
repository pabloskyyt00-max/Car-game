shader_type canvas_item;
// Filtros del modo foto: se aplican sobre lo que ya está dibujado, así que valen en cualquier dispositivo
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float light = 1.0;
uniform float contrast = 1.0;
uniform float sat = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 shade = vec3(0.0);      // color que se suma a las sombras
uniform float vignette = 0.0;
uniform float bars = 0.0;            // franjas de cine: parte de la altura que tapa cada una

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb * light;
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(y), c, sat) * tint;
	c = (c - 0.3) * contrast + 0.3 + shade * (1.0 - smoothstep(0.0, 0.6, y));
	vec2 q = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * smoothstep(0.12, 0.62, dot(q, q) * 1.6);
	if (abs(q.y) > 0.5 - bars) c = vec3(0.0);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
