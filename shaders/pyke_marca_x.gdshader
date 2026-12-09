shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform float slash_draw : hint_range(0.0, 1.0) = 1.0;
uniform float erupt_flash : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform bool is_geyser = false;

uniform vec3 spine_color : source_color = vec3(0.82, 0.34, 0.96);
uniform vec3 cyan_body : source_color = vec3(0.16, 0.92, 0.98);
uniform vec3 hot_white : source_color = vec3(0.86, 1.0, 0.99);

float hash21(vec2 p) {
	p = fract(p * vec2(129.1, 311.7));
	p += dot(p, p + 41.2);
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
	if (is_geyser) {
		float n = vnoise(vec2(UV.x * 6.0, UV.y * 5.0 - TIME * 6.0));
		if (UV.y > slash_draw || n + (1.0 - dissolve) < 0.72) {
			discard;
		}
		vec3 g_col = mix(cyan_body, hot_white, smoothstep(0.15, 0.85, UV.y));
		ALBEDO = g_col * 1.45;
		ALPHA = (1.0 - dissolve) * smoothstep(1.0, 0.25, UV.y * 0.6);
	} else {
		// Trazado longitudinal de punta a punta como en la referencia de la Marca X
		if (UV.x > slash_draw || slash_draw <= 0.005) {
			discard;
		}
		float dist_spine = abs(UV.y - 0.5) * 2.0; // 0 en espina central -> 1 en bordes exteriores
		float n = vnoise(UV * vec2(10.0, 4.0) + vec2(TIME * 2.2, 0.0));

		// Al disolverse, se adelgaza desde los bordes hacia la espina central
		if (dist_spine > (1.02 - dissolve * 0.95 - n * dissolve * 0.35)) {
			discard;
		}

		// Veta central violeta-magenta + cuerpo cian eléctrico + borde aguamarina brillante
		vec3 col = mix(spine_color, cyan_body, smoothstep(0.12, 0.58, dist_spine));
		float outer_rim = smoothstep(0.72, 0.96, dist_spine);
		col = mix(col, hot_white, outer_rim * 0.75);

		// Destello ardiente en la punta que va dibujando el corte
		float tip_flare = 1.0 - smoothstep(0.0, 0.14, abs(UV.x - slash_draw));
		if (slash_draw < 0.98) {
			col = mix(col, hot_white * 1.5, tip_flare);
		}

		// Destello blanco-aguamarina al estallar la ejecución
		float pulse = 1.0 + 0.18 * sin(TIME * 14.0);
		col = mix(col * pulse, hot_white * 1.6, erupt_flash);

		ALBEDO = col;
		ALPHA = clamp(1.0 - dissolve * 0.85, 0.0, 1.0);
	}
}
