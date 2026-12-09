shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec3 deep_color : source_color = vec3(0.024, 0.105, 0.115);
uniform vec3 mid_color : source_color = vec3(0.068, 0.245, 0.225);
uniform vec3 shallow_color : source_color = vec3(0.145, 0.390, 0.340);
uniform vec3 foam_color : source_color = vec3(0.68, 0.86, 0.80);
uniform vec3 mist_color : source_color = vec3(0.22, 0.44, 0.40);
uniform float light_scale : hint_range(0.1, 1.5) = 1.0;

varying vec3 v_world_pos;
varying float v_wave_h;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.02;
		a *= 0.5;
	}
	return v;
}

float calc_wave(vec2 xz, float t) {
	float w1 = sin(xz.x * 0.62 + xz.y * 0.44 + t * 1.25) * 0.11;
	float w2 = cos(xz.x * 1.15 - xz.y * 0.85 + t * 1.65) * 0.065;
	float w3 = sin(xz.x * 2.10 + xz.y * 1.75 - t * 2.10) * 0.032;
	return w1 + w2 + w3;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = calc_wave(wp.xz, TIME);
	VERTEX.y += h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wave_h = h;

	// Derivada analítica aproximada para normales de olas suaves
	float eps = 0.18;
	float hx = calc_wave(wp.xz + vec2(eps, 0.0), TIME) - h;
	float hz = calc_wave(wp.xz + vec2(0.0, eps), TIME) - h;
	NORMAL = normalize(vec3(-hx / eps * 0.55, 1.0, -hz / eps * 0.55));
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float dist_cam = length(v_world_pos - INV_VIEW_MATRIX[3].xyz);
	float near_fade = 1.0 - smoothstep(14.0, 30.0, dist_cam);

	// 1. Profundidad real respecto a pilotes, rocas, escalones y barcos sumergidos
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw * 2.0 - 1.0);
	#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	#endif
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_p.xyz /= view_p.w;
	float water_depth = max(0.0, (-view_p.z) - (-VERTEX.z));

	// 2. Campo de corrientes con domain-warping estilo Ruined King (Thais del Rey)
	vec2 flow1 = xz * 0.34 + vec2(TIME * 0.055, -TIME * 0.042);
	float warp = fbm(flow1);
	vec2 flow2 = xz * 0.42 + vec2(-TIME * 0.038, TIME * 0.048) + vec2(warp * 1.35, -warp * 1.15);
	float field = fbm(flow2);

	// Color base del agua turbia según profundidad y altura de ola
	float shallow_fac = exp(-water_depth * 1.65);
	vec3 col = mix(deep_color, mid_color, clamp(field * 1.15 + v_wave_h * 1.8, 0.0, 1.0));
	col = mix(col, shallow_color, shallow_fac * 0.72);

	// 3. Líneas de contorno de espuma estilizadas (doble anillo caligráfico como en Ruined King!)
	float ring1 = 1.0 - smoothstep(0.008, 0.024, abs(field - 0.545));
	float ring2 = 1.0 - smoothstep(0.006, 0.020, abs(field - 0.605));
	float patch_foam = smoothstep(0.665, 0.705, field) * 0.65;
	float mask_islas = smoothstep(0.36, 0.56, warp);
	float contour_foam = clamp((ring1 * 0.85 + ring2 * 0.70 + patch_foam) * mask_islas, 0.0, 1.0) * near_fade;

	// 4. Espuma de orilla / intersección alrededor de pilotes, rocas y botes
	float wave_shore = water_depth + sin(xz.x * 2.6 + xz.y * 2.4 - TIME * 2.3) * 0.045 + (field - 0.5) * 0.14;
	float shore_ring1 = 1.0 - smoothstep(0.015, 0.055, abs(wave_shore - 0.12));
	float shore_ring2 = 1.0 - smoothstep(0.015, 0.050, abs(wave_shore - 0.28)) * 0.65;
	float shore_edge = (1.0 - smoothstep(0.0, 0.08, wave_shore)) * 0.90;
	float shore_foam = clamp(max(shore_edge, max(shore_ring1, shore_ring2)), 0.0, 1.0) * near_fade;

	// 5. Bruma baja deslizándose sobre la superficie del agua
	float mist_n = fbm(xz * 0.18 + vec2(TIME * 0.03, TIME * 0.02));
	float mist_fac = smoothstep(0.48, 0.78, mist_n) * 0.28;
	col = mix(col, mist_color, mist_fac);

	float total_foam = clamp(max(contour_foam * 0.78, shore_foam * 0.92), 0.0, 1.0);
	col = mix(col, foam_color, total_foam);

	ALBEDO = col * light_scale;
	// Ligera auto-iluminación estilizada para que las líneas de espuma y el jade profundo no queden planos en penumbra
	EMISSION = (col * 0.22 + foam_color * total_foam * 0.24) * light_scale;
	ROUGHNESS = mix(0.20, 0.75, total_foam);
	METALLIC = 0.08;
	SPECULAR = 0.45;
	ALPHA = 0.96;
}
