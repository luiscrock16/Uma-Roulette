shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear, repeat_disable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform vec2 cell_size = vec2(0.25, 0.125);
uniform vec2 cell_inset = vec2(0.003, 0.003);

void fragment() {
	vec2 local_uv = clamp(UV, cell_inset, cell_size - cell_inset);
	vec4 tex = texture(albedo_tex, local_uv + uv_offset) * albedo_color;
	if (tex.a < 0.03) {
		discard;
	}
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	// Coincide con uma_chibi_face.gdshader para iluminación uniforme y balanceada
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * 0.14;
}
