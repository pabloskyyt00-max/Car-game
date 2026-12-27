shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Peatones: una malla por tipo, instanciada. UV = (miembro, prenda). INSTANCE_CUSTOM = (fase del paso, marcha 0-2, colores, postura).
// Miembros: 0 tronco, 1-2 pierna izquierda (muslo, pantorrilla), 3-4 derecha, 5-6 brazo izquierdo, 7-8 derecho, 9 paraguas, 10 cabeza.
// Posturas: 0 normal, 1 paraguas, 2 mirando el móvil, 3 animando, 4 sentado, 5 sentado con el brazo en alto, 6 sentado aplaudiendo, 7 de pie al teléfono, 8 de pie con el brazo en alto.
// Prendas: 0 piel, 1 arriba, 2 pantalón, 3 pelo, 4 zapatos, 5 oscuro, 6 tela del paraguas.
global uniform float wetness;
uniform float shoulder = 0.2;      // media anchura de hombros de esta malla
uniform float alive = 0.0;          // público de los tramos: se mueve solo y anima cuando pasa el coche
uniform vec3 star = vec3(1e6);
varying flat vec3 tone;
vec3 pants(float k) {
	return k < 0.5 ? vec3(0.030, 0.045, 0.095) : (k < 1.5 ? vec3(0.018, 0.019, 0.022) : (k < 2.5 ? vec3(0.21, 0.165, 0.11) : (k < 3.5 ? vec3(0.10, 0.14, 0.21) : (k < 4.5 ? vec3(0.085, 0.085, 0.09) : vec3(0.36, 0.34, 0.31)))));
}
vec3 hair(float k) {
	return k < 0.5 ? vec3(0.012, 0.009, 0.008) : (k < 1.5 ? vec3(0.040, 0.020, 0.010) : (k < 2.5 ? vec3(0.12, 0.060, 0.025) : (k < 3.5 ? vec3(0.32, 0.20, 0.085) : vec3(0.30, 0.29, 0.28))));
}
void turn(inout vec3 v, inout vec3 n, vec3 o, float a) {      // hacia delante si es positivo
	float c = cos(a), s = sin(a);
	v -= o;
	v = vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c) + o;
	n = vec3(n.x, n.y * c - n.z * s, n.y * s + n.z * c);
}
void vertex() {
	float limb = floor(UV.x + 0.5), part = floor(UV.y + 0.5);
	float ph = INSTANCE_CUSTOM.x, gait = INSTANCE_CUSTOM.y, look = INSTANCE_CUSTOM.z, pose = floor(INSTANCE_CUSTOM.w + 0.5);
	if (alive > 0.5) {
		vec3 me = MODEL_MATRIX[3].xyz;
		float near = 1.0 - smoothstep(38.0, 60.0, distance(me, star));
		pose = near > fract(ph * 3.7) * 0.8 + 0.1 ? 3.0 : 0.0;
		ph += TIME * (pose > 2.5 ? 5.0 : 1.1);
	}
	float hk = floor(look / 8.0 + 0.01), pk = look - hk * 8.0;
	vec3 skin = mix(vec3(0.60, 0.37, 0.26), vec3(0.12, 0.060, 0.038), COLOR.a * COLOR.a);
	vec3 top = pow(COLOR.rgb, vec3(2.2));
	tone = part < 0.5 ? skin : (part < 1.5 ? top : (part < 2.5 ? pants(pk) : (part < 3.5 ? hair(hk) : (part < 4.5 ? mix(vec3(0.02), vec3(0.45), step(3.5, pk)) : (part < 5.5 ? vec3(0.022, 0.024, 0.030) : top.brg * 0.8 + 0.01)))));
	tone *= 1.0 - 0.35 * wetness * step(0.5, part);
	float walk = min(gait, 1.0), run = max(gait - 1.0, 0.0), still = 1.0 - walk;
	float amp = 0.40 * walk + 0.32 * run;
	vec3 v = VERTEX, n = NORMAL;
	float sit = step(3.5, pose) * step(pose, 6.5);
	if (limb > 0.5 && limb < 4.5) {
		float side = limb < 2.5 ? -1.0 : 1.0, p = limb < 2.5 ? ph : ph + PI;
		float knee = 0.06 * walk + (0.85 * walk + 0.75 * run) * max(cos(p), 0.0);
		if (limb == 2.0 || limb == 4.0) turn(v, n, vec3(0.084 * side, 0.46, 0.0), -knee - 1.42 * sit);
		turn(v, n, vec3(0.084 * side, 0.90, 0.0), amp * sin(p) + 0.10 * run + 0.35 * knee * run + 1.46 * sit);
	} else if (limb > 4.5 && limb < 8.5) {
		float side = limb < 6.5 ? -1.0 : 1.0, p = limb < 6.5 ? ph + PI : ph;
		float up = amp * 0.75 * sin(p), fl = 0.16 + 0.18 * walk + 1.15 * run;
		up += still * 0.03 * sin(ph);
		if (pose == 0.0 && side > 0.0 && pk > 2.5) {      // gesticula al hablar
			up += still * (0.16 + 0.14 * sin(ph * 1.0));
			fl += still * (0.85 + 0.35 * sin(ph * 2.0 + 1.0));
		}
		if (pose == 1.0 && side > 0.0) { up = -0.20; fl = 1.85; }
		if (pose == 2.0 && side > 0.0) { up = 0.30; fl = 1.75; }
		if (pose == 3.0) { up = mix(up, 2.55 + 0.28 * sin(ph + side), 1.0 - run); fl = 0.35 + 0.25 * sin(ph * 2.0 + side); }
		if (pose == 4.0 || pose == 5.0) { up = 0.42 + 0.03 * sin(ph + side); fl = 0.95; }
		if ((pose == 5.0 || pose == 8.0) && side > 0.0) { up = 2.92 + 0.04 * sin(ph * 3.0); fl = 0.10; }
		if (pose == 6.0) { up = 0.75; fl = 1.25; }
		if (pose == 7.0 && side > 0.0) { up = 0.62; fl = 2.35; }
		if (limb == 6.0 || limb == 8.0) turn(v, n, vec3(side * shoulder, 1.14, 0.0), fl);
		turn(v, n, vec3(side * shoulder, 1.435, 0.0), up);
		if (pose == 6.0) v.x -= side * (0.10 + 0.07 * sin(ph * 4.0)) * smoothstep(0.10, 0.45, -v.z);
	} else if (limb == 9.0) {
		if (pose != 1.0) { v = vec3(0.0, 1.2, 0.0); }
	} else if (limb == 10.0) {
		float y = still * 0.35 * sin(ph * 1.0 + look) * (step(pose, 0.5) + 0.5 * sit), c = cos(y), s = sin(y);
		v.xz = vec2(v.x * c + v.z * s, -v.x * s + v.z * c);
		n.xz = vec2(n.x * c + n.z * s, -n.x * s + n.z * c);
		if (pose == 2.0) turn(v, n, vec3(0.0, 1.52, 0.02), -0.42);
	}
	if (limb > 4.5 || limb < 0.5) {      // el tronco se inclina al correr y gira un poco con el paso
		turn(v, n, vec3(0.0, 0.92, 0.0), -0.02 * walk - 0.20 * run);
		float tw = 0.07 * walk * sin(ph) * smoothstep(0.95, 1.4, v.y);
		v.xz += vec2(v.z, -v.x) * tw;
	}
	v.y -= 0.86 * (1.0 - cos(amp * sin(ph)));
	if (pose == 3.0) v.y += 0.10 * max(sin(ph * 2.0), 0.0) * still;
	v.y -= 0.43 * sit;
	VERTEX = v;
	NORMAL = n;
}
void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.92;
}
