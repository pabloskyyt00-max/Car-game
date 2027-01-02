class_name Lite
extends RefCounted
## Modo para equipos flojos: sombreadores de una sola textura, sin sombras ni reflejos y coches rivales en una sola malla.
## Las normas y la física son las mismas; solo cambia lo que se dibuja.
static func on() -> bool:
	return Settings.lite


## Sombreador del modo ligero si existe; si no, el normal
static func shader(path: String) -> Shader:
	var l := "res://shaders/lite/%s.gdshader" % path
	if on() and ResourceLoader.exists(l): return load(l)
	return load("res://shaders/%s.gdshader" % path)


## Quita a un material lo que cuesta caro por píxel
static func cheapen(m: StandardMaterial3D) -> void:
	m.normal_enabled = false
	m.ao_enabled = false
	m.clearcoat_enabled = false
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.metallic_texture = null
	m.roughness_texture = null
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.albedo_color = m.albedo_color * Color(1, 1, 1).lerp(Color(0.34, 0.34, 0.36), clampf(m.metallic, 0.0, 1.0))      # un metal sin reflejos se quedaba blanco
	m.metallic = minf(m.metallic, 0.3)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
