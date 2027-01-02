shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Espejo de la edición Baja: refleja el cielo y el horizonte en vez de quedarse blanco
#include "res://shaders/lite/env.gdshaderinc"
void fragment() {
	ALBEDO = vec3(0.01);
	EMISSION = env_of((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz, 0.32) * 0.75;
}
