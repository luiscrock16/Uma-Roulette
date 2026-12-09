shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform float open_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve_droplets : hint_range(0.0, 1.0) = 0.0;
uniform vec3 abyss_core : source_color = vec3(0.035, 0.024, 0.105);
uniform vec3 abyss_mid : source_color = vec3(0.095, 0.055, 0.220);
uniform vec3 rim_cyan : source_color = vec3(0.16, 0.90, 0.88);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float r = length(centered);
	float ang = atan(centered.y, centered.x);

	// Silueta ameboide orgánica con tentáculos oscuros en los bordes (como el charco de Pyke)
	vec2 polar_uv = vec2(cos(ang), sin(ang)) * 2.2 + centered * 1.8;
	float n_edge = fbm(polar_uv + vec2(TIME * 0.45, -TIME * 0.35));
	float n_islas = fbm(centered * 4.8 - vec2(0.0, TIME * 0.6));

	// Al cerrarse lentamente (dissolve_droplets > 0), se fragmenta en gotas/charcos pequeños antes de desaparecer
	float radio_efectivo = open_amount * (0.68 + n_edge * 0.42);
	float mask_radial = radio_efectivo - r;
	float breakup = mix(0.0, (0.62 - n_islas) * 1.15, dissolve_droplets);
	float sdf = mask_radial - breakup;

	if (sdf < 0.0 || r > 0.99) {
		discard;
	}

	// Interior abisal profundo con remolino sutil y filo exterior espectral
	float swirl = fbm(centered * 3.2 + vec2(sin(TIME * 0.7), cos(TIME * 0.6)) * 0.4);
	vec3 col = mix(abyss_core, abyss_mid, smoothstep(0.3, 0.85, swirl) * 0.65);

	float rim = 1.0 - smoothstep(0.0, 0.055, sdf);
	col = mix(col, rim_cyan, rim * (0.45 - 0.25 * dissolve_droplets));

	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.018, sdf);
}
