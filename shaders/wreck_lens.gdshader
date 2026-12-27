shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_never;
#include "res://shaders/wreck.gdshaderinc"
#define LENS
#include "res://shaders/wreck_std.gdshaderinc"
