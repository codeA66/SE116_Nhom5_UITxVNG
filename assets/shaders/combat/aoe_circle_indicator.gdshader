shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 border_color : source_color = vec4(1.0, 0.34, 0.12, 0.92);
uniform vec4 fill_color : source_color = vec4(1.0, 0.18, 0.08, 0.34);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform float urgent_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);

	// Viền ngoài sắc nét kèm vạch chia nhịp bộ tộc xoay chậm
	float outer_ring = smoothstep(0.915, 0.945, r) * (1.0 - smoothstep(0.980, 1.0, r));
	float runes = 0.55 + 0.45 * smoothstep(0.25, 0.65, sin(a * 12.0 + time_sec * 1.4));
	float inner_rim = smoothstep(0.865, 0.880, r) * (1.0 - smoothstep(0.892, 0.908, r)) * runes;

	// Vòng nạp tiến độ lan đều từ tâm + viền xung sáng ở mép trước
	float p_r = max(progress, 0.005);
	float inside_fill = 1.0 - smoothstep(p_r - 0.018, p_r + 0.012, r);
	float fill_front = smoothstep(p_r - 0.07, p_r - 0.012, r) * (1.0 - smoothstep(p_r - 0.004, p_r + 0.016, r));

	// Sóng cảnh báo tỏa nhẹ bên trong vòng
	float wave_r = fract(r * 1.6 - time_sec * 1.1);
	float ripple = smoothstep(0.75, 0.96, wave_r) * 0.20 * inside_fill;

	// Chớp cảnh báo dồn dập khi sắp nổ
	float urgency = mix(1.0, 1.0 + 0.55 * (0.5 + 0.5 * sin(time_sec * 24.0)), urgent_flash);

	float border_a = (outer_ring * 0.95 + inner_rim * 0.65) * border_color.a;
	float fill_a = clamp(inside_fill * fill_color.a * (0.65 + 0.35 * (r / max(p_r, 0.05))) + fill_front * 0.70 + ripple, 0.0, 0.92);

	vec3 col_border = border_color.rgb * (1.15 + fill_front * 0.35);
	vec3 col_fill = mix(fill_color.rgb, border_color.rgb * 1.25, clamp(fill_front * 0.85 + ripple, 0.0, 1.0));
	vec3 col = mix(col_fill, col_border, clamp(border_a / max(border_a + fill_a, 0.001), 0.0, 1.0));
	float alpha = clamp(max(border_a, fill_a) * urgency, 0.0, 0.96);
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
