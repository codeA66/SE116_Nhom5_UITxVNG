// Vòng gợn lan trên sàn: lạnh khi người hoá quái, ấm khi linh hồn được thả. Một tấm phẳng, chạy theo progress.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform vec4 ripple_color : source_color = vec4(1.0, 0.72, 0.36, 1.0);
instance uniform float progress : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float angle = atan(p.y, p.x);
	float edge = progress * 0.92 + sin(angle * 5.0 + progress * 4.0) * 0.012 + sin(angle * 9.0) * 0.008;
	float left = 1.0 - progress;
	float ring = smoothstep(edge - 0.05 - left * 0.12, edge, d) * (1.0 - smoothstep(edge, edge + 0.025, d));
	float pool = (1.0 - smoothstep(0.0, max(edge, 0.001), d)) * left * 0.45;
	ALBEDO = ripple_color.rgb * (ring * left * 1.2 + pool);
}
