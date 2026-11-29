shader_type spatial;
render_mode unshaded, cull_disabled;

// Tăng sáng khe ngực, nan cánh, sừng, vuốt sang Gale Cyan rực và giữ nguyên mắt vàng hổ phách #FFD86B bùng cháy.
uniform vec3 chest_world_pos = vec3(0.0, 3.4, 0.8);
uniform float reveal_radius = 0.0;
uniform float wave_active : hint_range(0.0, 1.0) = 0.0;
uniform float infusion_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 cyan_glow_color : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 cyan_core_color : source_color = vec3(0.90, 1.0, 0.99);
uniform vec3 eye_amber_color : source_color = vec3(1.0, 0.847, 0.420);

varying vec3 v_col;
varying vec3 v_world_pos;

void vertex() {
	v_col = COLOR.rgb;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist = length(v_world_pos - chest_world_pos);
	float infused = (1.0 - smoothstep(reveal_radius - 1.05, reveal_radius + 0.35, dist)) * infusion_strength;
	float wave_band = exp(-pow((dist - reveal_radius) / 0.52, 2.0)) * wave_active;

	// Mắt hổ phách có kênh đỏ > lam rất rõ; các chi tiết gió/nan cánh có lam >= đỏ.
	float is_eye = smoothstep(0.10, 0.30, v_col.r - v_col.b);
	float pulse = 0.90 + 0.10 * sin(TIME * 6.5 - dist * 2.2);

	vec3 p2_cyan = mix(cyan_glow_color, cyan_core_color, clamp(v_col.r * 0.75 + 0.25, 0.0, 1.0)) * (1.28 * pulse);
	vec3 p2_eye = mix(eye_amber_color, vec3(1.0, 0.97, 0.72), clamp(v_col.g * 0.55, 0.0, 1.0)) * (1.92 * pulse);
	vec3 p2_col = mix(p2_cyan, p2_eye, is_eye);

	vec3 final_col = mix(v_col, p2_col, infused);
	final_col += mix(cyan_glow_color, cyan_core_color, 0.7) * wave_band * 1.45;
	ALBEDO = final_col;
}
