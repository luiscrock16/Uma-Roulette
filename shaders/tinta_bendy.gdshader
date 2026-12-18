shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Shader de Tinta + Agua sin grietas en mallas Box/Plane y con vetas/partículas más claras para distinguir las olas
uniform vec4 color_tinta : source_color = vec4(0.014, 0.011, 0.013, 1.0);
uniform vec4 color_espuma_tinta : source_color = vec4(0.28, 0.19, 0.08, 1.0);
uniform vec4 color_brillo_borde : source_color = vec4(0.42, 0.28, 0.10, 1.0);
uniform float rugosidad : hint_range(0.0, 0.6) = 0.03;
uniform float especular : hint_range(0.0, 1.0) = 0.95;
uniform float metalico : hint_range(0.0, 1.0) = 0.16;

// Ondas duales estilo Water Shader 2.0
uniform float escala_ruido : hint_range(0.2, 12.0) = 2.0;
uniform float fuerza_bump : hint_range(0.0, 1.5) = 0.65;
uniform vec3 direccion_ola_1 = vec3(0.24, -0.18, 0.16);
uniform vec3 direccion_ola_2 = vec3(-0.18, -0.12, 0.26);
uniform float velocidad_flujo_agua : hint_range(0.0, 3.0) = 1.1;

// Olas 3D solo en Y superior para no abrir grietas en las esquinas de los cubos
uniform float desplazamiento_vertice : hint_range(0.0, 0.6) = 0.06;
uniform float frecuencia_ola : hint_range(0.2, 8.0) = 1.9;
uniform float intensidad_rim : hint_range(0.0, 1.5) = 0.55;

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
		float wave_sin = sin(wp.x * frecuencia_ola + TIME * 2.6) * cos(wp.z * frecuencia_ola * 0.85 - TIME * 2.1);
		float h = altura_dual(wp, TIME);
		// Desplazar únicamente en +Y (y solo en la mitad superior si es un BoxMesh) para no abrir huecos en las caras laterales
		float peso_top = smoothstep(-0.15, 0.25, VERTEX.y);
		VERTEX.y += (((h - 0.45) * 1.4 + wave_sin * 0.55) * desplazamiento_vertice) * peso_top;
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	v_world_pos = wp;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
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

	// Trozos/partículas y vetas sepia más claras entre medio de la tinta para distinguir las olas
	float motas = musgrave_fbm(v_world_pos * (escala_ruido * 2.6) + direccion_ola_1 * TIME * 1.5);
	float vetas = smoothstep(0.56, 0.78, h0 * 0.6 + motas * 0.5);
	float particulas = smoothstep(0.74, 0.88, motas);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	vec3 base_col = mix(color_tinta.rgb, color_espuma_tinta.rgb, vetas * 0.55 + particulas * 0.45);
	ALBEDO = mix(base_col, color_brillo_borde.rgb * 0.6, fresnel * intensidad_rim * 0.55);

	ROUGHNESS = clamp(rugosidad + (1.0 - h0) * 0.03, 0.01, 1.0);
	SPECULAR = especular;
	METALLIC = metalico;
	CLEARCOAT = 0.85;
	CLEARCOAT_ROUGHNESS = 0.03;
	EMISSION = color_brillo_borde.rgb * (fresnel * intensidad_rim * 0.22 + particulas * 0.10);
}
