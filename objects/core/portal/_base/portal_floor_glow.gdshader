shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Vũng sáng hắt xuống sàn trước cổng (dùng chung cho mọi kiểu PortalVisual): mặt phẳng cộng màu, rẻ hơn thêm đèn.

uniform vec4 glow_color : source_color = vec4(0.62, 0.91, 0.96, 1.0);
uniform float energy : hint_range(0.0, 2.0) = 0.5;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Đậm ở mép giáp cổng (UV.y = 0) rồi nhạt dần ra trước
	float d = length(vec2(p.x, (p.y + 1.0) * 0.55));
	float falloff = 1.0 - smoothstep(0.0, 1.0, d);
	falloff *= falloff;
	float shimmer = 0.88 + 0.12 * sin(TIME * 2.1 + p.x * 4.0);
	ALBEDO = glow_color.rgb * falloff * energy * shimmer;
	ALPHA = 1.0;
}
