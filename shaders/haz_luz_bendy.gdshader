shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 color_haz : source_color = vec4(1.0, 0.82, 0.45, 1.0);
uniform float opacidad : hint_range(0.0, 1.0) = 0.24;
uniform float velocidad_polvo : hint_range(0.0, 2.0) = 0.08;
uniform float parpadeo_proyector : hint_range(0.0, 0.5) = 0.08;
uniform float suavidad_borde : hint_range(0.2, 4.0) = 1.4;
uniform float desvanecer_final : hint_range(0.0, 1.0) = 0.65;
uniform bool usar_borde_u = true;

void fragment() {
	float largo = clamp(UV.y, 0.0, 1.0);
	float entrada = smoothstep(0.0, 0.07, largo);
	float salida = clamp(1.0 - largo * desvanecer_final, 0.0, 1.0);
	salida = pow(salida, 1.25);

	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), suavidad_borde);
	float borde_u = 1.0;
	if (usar_borde_u) {
		borde_u = pow(max(0.001, sin(clamp(UV.x, 0.0, 1.0) * 3.14159265)), 0.16);
	}

	float polvo = 0.84 + 0.16 * sin(UV.x * 16.0 + TIME * 0.9) * cos(UV.y * 10.0 - TIME * velocidad_polvo * 8.0);
	float parpadeo = 1.0 - parpadeo_proyector * (0.5 + 0.5 * sin(TIME * 21.0) * cos(TIME * 11.3));

	ALBEDO = color_haz.rgb;
	ALPHA = clamp(opacidad * entrada * salida * fresnel * borde_u * polvo * parpadeo, 0.0, 1.0);
}
