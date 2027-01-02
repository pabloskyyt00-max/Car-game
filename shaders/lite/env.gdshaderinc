// Lo que reflejaría una superficie lisa: cielo arriba, una franja de horizonte y suelo oscuro debajo. Sin texturas: unas pocas sumas.
global uniform vec3 sky_h;
global uniform vec3 sky_z;
vec3 env_sky(vec3 r) { return mix(sky_h, sky_z, sqrt(max(r.y, 0.0))); }
// «low» es lo que hay al nivel de la calle: fachadas, árboles y asfalto
vec3 env_of(vec3 r, float low) { return mix(sky_h * low * mix(0.45, 1.0, smoothstep(-0.5, 0.0, r.y)), env_sky(r), smoothstep(0.03, 0.22, r.y)); }
