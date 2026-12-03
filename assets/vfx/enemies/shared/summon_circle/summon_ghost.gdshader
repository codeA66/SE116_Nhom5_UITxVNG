shader_type spatial;
// Bóng ma của quái lúc đang được triệu hồi: khối xanh trong mờ dựng từ chân lên đầu theo reveal_y (toạ độ thế giới).
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.15, 0.95, 0.45, 1.0);
// Độ cao thế giới đang dựng tới: phần cao hơn chưa hiện
uniform float reveal_y = 0.0;
// Bề dày dải sáng ở mép đang dựng (m)
uniform float edge_band = 0.18;
uniform float body_alpha : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float below = reveal_y - world_pos.y;
	if (below < 0.0) {
		discard;
	}
	float edge = 1.0 - smoothstep(0.0, edge_band, below);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Vạch ngang chạy lên: cảm giác năng lượng đang đổ vào khuôn
	float lines = 0.5 + 0.5 * sin(world_pos.y * 38.0 - TIME * 9.0);
	ALBEDO = mix(glow_color.rgb, vec3(1.0), edge * 0.75);
	ALPHA = clamp(body_alpha + rim * 0.5 + edge * 0.65 + lines * 0.08, 0.0, 1.0);
}
