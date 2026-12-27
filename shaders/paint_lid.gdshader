shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float rain;
#define LID
#include "res://shaders/paint.gdshaderinc"
