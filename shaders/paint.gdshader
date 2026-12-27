shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float rain;
#include "res://shaders/paint.gdshaderinc"
