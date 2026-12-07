shader_type spatial;
// Mặt cổng parabol trắng phát sáng nhẹ trong miệng hang I4.
// Vẽ trên QuadMesh: chỉ giữ phần dưới đường parabol y = 1 - x² (x -1..1 theo bề ngang, y 0..1 từ đáy lên đỉnh).
// Mép sáng hơn giữa, thân gợn chậm theo thời gian. reveal = 0 ẩn hẳn, 1 hiện đủ (tween lúc đá vỡ).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 veil_color : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
// Độ trong suốt ở giữa và ở mép
uniform float body_alpha : hint_range(0.0, 1.0) = 0.62;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.95;
// Bề dày dải sáng ở mép (theo đơn vị UV)
uniform float rim_width : hint_range(0.01, 0.4) = 0.12;
uniform float ripple_strength : hint_range(0.0, 0.5) = 0.12;
uniform float ripple_speed : hint_range(0.0, 5.0) = 1.4;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float edge = (1.0 - x * x) - y;
	if (edge < 0.0 || reveal <= 0.001) {
		discard;
	}
	// khoảng cách tới mép (cong và đáy không tính: đáy chạm sàn)
	float rim = 1.0 - smoothstep(0.0, rim_width, edge);
	float ripple = sin(TIME * ripple_speed + y * 9.0 + x * 3.0) * 0.5 + 0.5;
	float a = mix(body_alpha, rim_alpha, rim) * (1.0 - ripple_strength + ripple_strength * ripple);
	ALBEDO = mix(veil_color.rgb, vec3(1.0), rim * 0.6 + ripple * 0.15);
	ALPHA = a * reveal;
}
