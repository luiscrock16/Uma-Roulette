shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Shader de tinta estilo Bendy and the Ink Machine (inspirado en material Musgrave + Bump + Roughness bajo)
uniform vec4 color_tinta : source_color = vec4(0.015, 0.012, 0.014, 1.0);
uniform vec4 color_brillo_borde : source_color = vec4(0.32, 0.22, 0.08, 1.0);
uniform float rugosidad : hint_range(0.0, 0.6) = 0.04;
uniform float especular : hint_range(0.0, 1.0) = 0.9;
uniform float metalico : hint_range(0.0, 1.0) = 0.12;
uniform float escala_ruido : hint_range(0.2, 12.0) = 2.4;
uniform float fuerza_bump : hint_range(0.0, 1.5) = 0.55;
uniform vec3 velocidad_flujo = vec3(0.08, -0.35, 0.12);
uniform float desplazamiento_vertice : hint_range(0.0, 0.25) = 0.025;
uniform float intensidad_rim : hint_range(0.0, 1.5) = 0.35;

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

// Ruido multifractal tipo Musgrave (fBM 4 octavas)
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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (desplazamiento_vertice > 0.0001) {
		float h = musgrave_fbm(wp * escala_ruido + velocidad_flujo * TIME);
		VERTEX += NORMAL * ((h - 0.5) * 2.0 * desplazamiento_vertice);
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	v_world_pos = wp;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = v_world_pos * escala_ruido + velocidad_flujo * TIME;
	float h0 = musgrave_fbm(p);

	// Gradiente en espacio mundo para generar Bump sin depender de UVs
	float eps = 0.035;
	float hx = musgrave_fbm(p + vec3(eps, 0.0, 0.0));
	float hy = musgrave_fbm(p + vec3(0.0, eps, 0.0));
	float hz = musgrave_fbm(p + vec3(0.0, 0.0, eps));
	vec3 grad = vec3(hx - h0, hy - h0, hz - h0) / eps;

	// Proyectar gradiente sobre el plano tangente de la normal del mundo
	vec3 n_world = normalize(v_world_normal);
	vec3 grad_tang = grad - n_world * dot(grad, n_world);
	vec3 n_pert = normalize(n_world - grad_tang * fuerza_bump);

	// Convertir normal perturbada de espacio mundo a espacio vista para NORMAL
	NORMAL = normalize((VIEW_MATRIX * vec4(n_pert, 0.0)).xyz);

	// Acabado líquido brillante de tinta
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color_tinta.rgb, color_brillo_borde.rgb * 0.35, fresnel * intensidad_rim * 0.4);
	ROUGHNESS = clamp(rugosidad + (1.0 - h0) * 0.04, 0.01, 1.0);
	SPECULAR = especular;
	METALLIC = metalico;
	CLEARCOAT = 0.65;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = color_brillo_borde.rgb * fresnel * intensidad_rim * 0.18;
}
