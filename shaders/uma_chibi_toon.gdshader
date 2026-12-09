shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool has_texture = true;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.35;
uniform vec3 shadow_tint : source_color = vec3(0.86, 0.84, 0.90);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.10;
uniform vec3 rim_color : source_color = vec3(1.0, 0.96, 0.92);

void fragment() {
	vec4 tex = has_texture ? texture(albedo_tex, UV) : vec4(1.0);
	vec4 final_col = tex * albedo_color;
	if (final_col.a < alpha_scissor) {
		discard;
	}
	ALBEDO = final_col.rgb;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float toon = smoothstep(-0.20, 0.25, ndl);
	vec3 light_factor = mix(shadow_tint, vec3(1.0), toon);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * light_factor * ATTENUATION * 0.16;

	// Rim light sutil para separar el chibi del fondo sin quemar los colores claros
	float rim_dot = 1.0 - max(dot(VIEW, NORMAL), 0.0);
	float rim = smoothstep(0.72, 0.98, rim_dot) * max(0.0, ndl + 0.35);
	SPECULAR_LIGHT += rim_color * rim * rim_amount * LIGHT_COLOR * ATTENUATION * 0.18;
}
