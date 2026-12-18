shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D tex_video : source_color, filter_linear;
uniform vec3 color_oscuro : source_color = vec3(0.09, 0.05, 0.02);
uniform vec3 color_claro : source_color = vec3(1.0, 0.85, 0.48);
uniform float brillo : hint_range(0.5, 3.0) = 1.35;
uniform float contraste : hint_range(0.5, 2.5) = 1.15;
uniform float vineta : hint_range(0.0, 1.5) = 0.55;
uniform float parpadeo : hint_range(0.0, 0.3) = 0.06;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec3 raw = texture(tex_video, uv).rgb;
	float luma = dot(raw, vec3(0.299, 0.587, 0.114));
	luma = clamp((luma - 0.5) * contraste + 0.5, 0.0, 1.0);

	// Grano y parpadeo de proyector antiguo
	float grain = (hash12(uv * 320.0 + fract(TIME * 17.3)) - 0.5) * 0.07;
	float flick = 1.0 - parpadeo * (0.5 + 0.5 * sin(TIME * 22.0) * cos(TIME * 11.7));

	// Rayas verticales sutiles
	float linea_x = floor(uv.x * 280.0);
	float scratch = step(0.996, hash12(vec2(linea_x, floor(TIME * 12.0)))) * 0.14;

	// Viñeta suave en los bordes de la pantalla
	vec2 d = (uv - 0.5) * 2.0;
	float vig = clamp(1.0 - dot(d, d) * vineta * 0.38, 0.25, 1.0);

	float tono = clamp((luma + grain - scratch) * flick * vig, 0.0, 1.0);
	vec3 sepia = mix(color_oscuro, color_claro, tono) * brillo;

	ALBEDO = sepia;
}
