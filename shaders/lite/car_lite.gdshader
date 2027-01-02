shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
#define LITE
#include "res://shaders/lite/env.gdshaderinc"
#include "res://shaders/car_lite.gdshaderinc"
