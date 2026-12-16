shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, specular_schlick_ggx;

// Material base del chibi (compatible con uma_chibi_toon.gdshader)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool has_texture = true;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.35;
uniform vec3 shadow_tint : source_color = vec3(0.86, 0.84, 0.90);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.10;
uniform vec3 rim_color : source_color = vec3(1.0, 0.96, 0.92);

// Parámetros de cobertura parcial de tinta Bendy
uniform float progreso_tinta : hint_range(0.0, 1.0) = 0.0;
uniform int modo_cobertura = 0; // 0: Sube (pies->cabeza), 1: Cae (cabeza->pies), 2: Manchas 3D
uniform bool es_rostro = false;
uniform float chibi_base_y = 0.0;
uniform float chibi_altura = 1.25;

uniform vec4 color_tinta : source_color = vec4(0.015, 0.012, 0.014, 1.0);
uniform vec4 color_brillo_borde : source_color = vec4(0.38, 0.25, 0.09, 1.0);
uniform float escala_ruido : hint_range(0.5, 16.0) = 4.2;
uniform float fuerza_bump : hint_range(0.0, 1.5) = 0.55;
uniform vec3 velocidad_flujo = vec3(0.06, -0.35, 0.08);
uniform float intensidad_rim : hint_range(0.0, 1.5) = 0.45;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_mask_tinta;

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = has_texture ? texture(albedo_tex, UV) : vec4(1.0);
	vec4 final_col = tex * albedo_color;
	if (final_col.a < alpha_scissor) {
		discard;
	}

	float mask_tinta = 0.0;
	if (progreso_tinta > 0.002) {
		vec3 p = v_world_pos * escala_ruido + velocidad_flujo * TIME;
		float h0 = musgrave_fbm(p);

		float eps = 0.025;
		float hx = musgrave_fbm(p + vec3(eps, 0.0, 0.0));
		float hy = musgrave_fbm(p + vec3(0.0, eps, 0.0));
		float hz = musgrave_fbm(p + vec3(0.0, 0.0, eps));
		vec3 grad = vec3(hx - h0, hy - h0, hz - h0) / eps;

		vec3 n_world = normalize(v_world_normal);
		vec3 grad_tang = grad - n_world * dot(grad, n_world);
		vec3 n_pert_world = normalize(n_world - grad_tang * fuerza_bump);
		vec3 n_pert_view = normalize((VIEW_MATRIX * vec4(n_pert_world, 0.0)).xyz);

		float prog_ef = es_rostro ? clamp((progreso_tinta - 0.58) / 0.42, 0.0, 1.0) : progreso_tinta;
		float y_norm = clamp((v_world_pos.y - chibi_base_y) / max(chibi_altura, 0.1), 0.0, 1.0);
		float campo = 0.0;
		if (modo_cobertura == 0) {
			campo = (1.0 - y_norm) * 0.78 + h0 * 0.28;
		} else if (modo_cobertura == 1) {
			campo = y_norm * 0.78 + h0 * 0.28;
		} else {
			campo = h0 - smoothstep(0.55, 0.90, y_norm) * 0.25;
		}

		float umbral = mix(1.08, -0.08, prog_ef);
		mask_tinta = smoothstep(umbral - 0.05, umbral + 0.05, campo);
		if (prog_ef <= 0.002) mask_tinta = 0.0;
		if (prog_ef >= 0.998) mask_tinta = 1.0;

		float fresnel = pow(1.0 - clamp(dot(n_pert_view, VIEW), 0.0, 1.0), 3.0);
		vec3 ink_col = mix(color_tinta.rgb, color_brillo_borde.rgb * 0.35, fresnel * intensidad_rim * 0.4);

		ALBEDO = mix(final_col.rgb, ink_col, mask_tinta);
		ROUGHNESS = mix(0.92, 0.04 + (1.0 - h0) * 0.03, mask_tinta);
		METALLIC = mix(0.0, 0.14, mask_tinta);
		SPECULAR = mix(0.0, 0.9, mask_tinta);
		CLEARCOAT = mix(0.0, 0.65, mask_tinta);
		CLEARCOAT_ROUGHNESS = 0.06;
		NORMAL = normalize(mix(NORMAL, n_pert_view, mask_tinta));
		EMISSION = color_brillo_borde.rgb * fresnel * intensidad_rim * 0.18 * mask_tinta;
	} else {
		ALBEDO = final_col.rgb;
		ROUGHNESS = 0.92;
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
	v_mask_tinta = mask_tinta;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Iluminación toon idéntica a uma_chibi_toon.gdshader para la parte sin tinta
	float toon = smoothstep(-0.20, 0.25, ndl);
	vec3 light_factor = mix(shadow_tint, vec3(1.0), toon);
	vec3 dif_toon = ALBEDO * LIGHT_COLOR * light_factor * ATTENUATION * 0.16;

	// Iluminación líquida brillante para la parte cubierta de tinta
	float ndl_ink = max(ndl, 0.0);
	vec3 half_v = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, half_v), 0.0), 48.0) * 0.85;
	vec3 dif_ink = (ALBEDO * ndl_ink + vec3(spec) * LIGHT_COLOR) * ATTENUATION;

	DIFFUSE_LIGHT += mix(dif_toon, dif_ink, v_mask_tinta);

	float rim_dot = 1.0 - max(dot(VIEW, NORMAL), 0.0);
	float rim = smoothstep(0.72, 0.98, rim_dot) * max(0.0, ndl + 0.35);
	SPECULAR_LIGHT += rim_color * rim * rim_amount * LIGHT_COLOR * ATTENUATION * 0.18 * (1.0 - v_mask_tinta);
}
