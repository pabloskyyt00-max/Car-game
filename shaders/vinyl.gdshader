shader_type canvas_item;
// Una capa del editor de vinilos. La textura guarda la distancia al borde de cada forma: así el corte sale limpio a cualquier tamaño.
uniform int mode = 0;      // 0 forma, 1 fundido recto, 2 fundido redondo
uniform float edge = 0.0;      // borde en píxeles, hacia fuera
uniform vec4 edge_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
varying vec4 tint;
varying vec2 unit;
void vertex() {
	tint = COLOR;
	unit = UV;
}
void fragment() {
	if (mode == 1) COLOR = vec4(tint.rgb, tint.a * (1.0 - smoothstep(0.0, 1.0, unit.x)));
	else if (mode == 2) COLOR = vec4(tint.rgb, tint.a * (1.0 - smoothstep(0.0, 1.0, length(unit - 0.5) * 2.0)));
	else {
		float d = texture(TEXTURE, UV).r - 0.5;
		vec2 e = 2.0 * TEXTURE_PIXEL_SIZE;      // la pendiente, tomada con dos texeles de paso: con la de un píxel a otro se vería el escalón de los 8 bits
		vec2 s = vec2(texture(TEXTURE, UV + vec2(e.x, 0.0)).r - texture(TEXTURE, UV - vec2(e.x, 0.0)).r, texture(TEXTURE, UV + vec2(0.0, e.y)).r - texture(TEXTURE, UV - vec2(0.0, e.y)).r) / (2.0 * e);
		float g = max(length(vec2(dot(s, dFdx(UV)), dot(s, dFdy(UV)))), 0.0002);
		float px = d / g;      // píxeles hasta el borde; negativo por fuera
		float fill = clamp(px + 0.5, 0.0, 1.0);
		float all = d < -0.485 ? 0.0 : clamp(px + edge + 0.5, 0.0, 1.0);
		COLOR = edge > 0.0 ? vec4(mix(edge_color.rgb, tint.rgb, fill), tint.a * all) : vec4(tint.rgb, tint.a * fill);
	}
}
