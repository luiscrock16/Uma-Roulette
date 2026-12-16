shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Combinación de Tinta Bendy (Musgrave + Bump) + Water Shader 2.0 (dos capas de ondas opuestas + Fresnel + olas en vértice)
uniform vec4 color_tinta : source_color = vec4(0.012, 0.010, 0.012, 1.0);
uniform vec4 color_brillo_borde : source_color = vec4(0.36, 0.24, 0.08, 1.0);
uniform float rugosidad : hint_range(0.0, 0.6) = 0.025;
uniform float especular : hint_range(0.0, 1.0) = 0.95;
uniform float metalico : hint_range(0.0, 1.0) = 0.16;

// Ondas duales estilo Water Shader 2.0
uniform float escala_ruido : hint_range(0.2, 12.0) = 2.0;
uniform float fuerza_bump : hint_range(0.0, 1.5) = 0.60;
uniform vec3 direccion_ola_1 = vec3(0.22, -0.18, 0.15);
uniform vec3 direccion_ola_2 = vec3(-0.16, -0.12, 0.24);
uniform float velocidad_flujo_agua : hint_range(0.0, 3.0) = 1.0;

// Olas 3D en vértices (para el mar de tinta y las olas de los pasillos)
uniform float desplazamiento_vertice : hint_range(0.0, 0.5) = 0.05;
uniform float frecuencia_ola : hint_range(0.2, 8.0) = 1.8;
uniform float intensidad_rim : hint_range(0.0, 1.5) = 0.48;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);

	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float musgrave_fbm(vec3 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		v += amp * noise3d(p);
		p = p * 2.07 + vec3(13.1, 7.7, 5.3);
		amp *= 0.5;
	}
	return v;
}

float altura_dual(vec3 wp, float t) {
	vec3 p1 = wp * escala_ruido + direccion_ola_1 * t * velocidad_flujo_agua;
	vec3 p2 = wp * (escala_ruido * 1.35) + direccion_ola_2 * t * velocidad_flujo_agua;
	return 0.5 * (musgrave_fbm(p1) + musgrave_fbm(p2));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (desplazamiento_vertice > 0.0001) {
		float wave_sin = sin(wp.x * frecuencia_ola + TIME * 2.4) * cos(wp.z * frecuencia_ola * 0.85 - TIME * 1.9);
		float h = altura_dual(wp, TIME);
		VERTEX += NORMAL * (((h - 0.5) * 1.4 + wave_sin * 0.55) * desplazamiento_vertice);
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	v_world_pos = wp;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Doble capa de ondas en direcciones opuestas (Water Shader 2.0) + Musgrave
	float h0 = altura_dual(v_world_pos, TIME);
	float eps = 0.035;
	float hx = altura_dual(v_world_pos + vec3(eps, 0.0, 0.0), TIME);
	float hy = altura_dual(v_world_pos + vec3(0.0, eps, 0.0), TIME);
	float hz = altura_dual(v_world_pos + vec3(0.0, 0.0, eps), TIME);
	vec3 grad = vec3(hx - h0, hy - h0, hz - h0) / eps;

	vec3 n_world = normalize(v_world_normal);
	vec3 grad_tang = grad - n_world * dot(grad, n_world);
	vec3 n_pert = normalize(n_world - grad_tang * fuerza_bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_pert, 0.0)).xyz);

	// Fresnel líquido + reflejo especular tipo agua oscura/tinta
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.4);
	ALBEDO = mix(color_tinta.rgb, color_brillo_borde.rgb * 0.42, fresnel * intensidad_rim * 0.55);
	ROUGHNESS = clamp(rugosidad + (1.0 - h0) * 0.025, 0.01, 1.0);
	SPECULAR = especular;
	METALLIC = metalico;
	CLEARCOAT = 0.85;
	CLEARCOAT_ROUGHNESS = 0.03;
	EMISSION = color_brillo_borde.rgb * fresnel * intensidad_rim * 0.22;
}
