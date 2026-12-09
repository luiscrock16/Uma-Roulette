shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 mist_color : source_color = vec4(0.18, 0.38, 0.35, 0.24);
uniform float speed = 0.04;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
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

void fragment() {
	vec2 uv = UV;
	// Desvanecimiento suave en los 4 bordes del plano para que nunca se note el rectángulo
	float edge_x = smoothstep(0.0, 0.32, uv.x) * smoothstep(1.0, 0.68, uv.x);
	float edge_y = smoothstep(0.0, 0.38, uv.y) * smoothstep(1.0, 0.55, uv.y);
	float n1 = vnoise(uv * vec2(3.5, 2.0) + vec2(TIME * speed, 0.0));
	float n2 = vnoise(uv * vec2(7.0, 3.5) - vec2(TIME * speed * 0.7, -TIME * 0.015));
	float nube = smoothstep(0.28, 0.78, n1 * 0.65 + n2 * 0.35);

	ALBEDO = mist_color.rgb;
	ALPHA = mist_color.a * edge_x * edge_y * nube;
}
