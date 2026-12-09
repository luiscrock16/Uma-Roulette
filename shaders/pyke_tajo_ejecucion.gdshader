shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform bool is_dark_ink = false;
uniform float head_progress : hint_range(0.0, 1.2) = 1.0;
uniform float tail_progress : hint_range(0.0, 1.2) = 0.0;
uniform float ink_erode : hint_range(0.0, 1.0) = 0.0;

uniform vec3 slash_core : source_color = vec3(1.0, 0.46, 0.86);
uniform vec3 slash_cyan : source_color = vec3(0.16, 0.95, 1.0);
uniform vec3 ink_color : source_color = vec3(0.055, 0.038, 0.155);

float hash21(vec2 p) {
	p = fract(p * vec2(317.1, 179.3));
	p += dot(p, p + 29.4);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	if (is_dark_ink) {
		float n = vnoise(vec2(UV.x * 4.5, UV.y * 8.0 - TIME * 3.5));
		float mask = (1.0 - ink_erode) * 1.25 - UV.y * 0.35 + (n - 0.5) * 0.55;
		if (mask < 0.25) {
			discard;
		}
		float rim = 1.0 - smoothstep(0.25, 0.42, mask);
		ALBEDO = mix(ink_color, vec3(0.18, 0.10, 0.36), rim * 0.6);
		ALPHA = smoothstep(0.25, 0.35, mask);
	} else {
		// Tajo curvo vertical: UV.x va de 0 (arriba) a 1 (impacto abajo)
		float n = vnoise(vec2(UV.x * 9.0 - TIME * 10.0, UV.y * 6.0));
		float jagged_t = UV.x + (n - 0.5) * 0.08;
		if (jagged_t > head_progress || jagged_t < tail_progress) {
			discard;
		}

		// Núcleo rosa-magenta intenso envuelto en borde cian eléctrico dentado (como ref 4!)
		float edge_dist = abs(UV.y - 0.55) * 2.0;
		if (edge_dist > 0.96 - (n * 0.18)) {
			discard;
		}
		vec3 col = mix(slash_core * 1.25, slash_cyan * 1.35, smoothstep(0.38, 0.76, edge_dist));
		float hot_tip = smoothstep(0.78, 1.0, UV.x);
		col = mix(col, vec3(0.92, 1.0, 1.0) * 1.5, hot_tip * 0.55);

		ALBEDO = col;
		ALPHA = smoothstep(tail_progress, tail_progress + 0.12, jagged_t);
	}
}
