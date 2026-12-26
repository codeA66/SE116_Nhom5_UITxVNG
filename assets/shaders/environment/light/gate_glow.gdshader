shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Màn sáng ấm trong khung cổng: cổng mở rộng thì sáng, khép thì chỉ còn khe. Cáo không qua được, linh hồn thì qua.

uniform vec4 light_color : source_color = vec4(1.0, 0.66, 0.3, 1.0);
uniform float intensity = 0.55;
// Bề ngang khe tối thiểu còn thấy sáng khi cổng gần khép
uniform float min_width = 0.03;
instance uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Hai cánh khép từ hai bên vào giữa: khe sáng hẹp theo, mép mềm
	float from_center = abs(UV.x - 0.5) * 2.0;
	float width = max(amount, min_width * step(0.001, amount));
	float slit = 1.0 - smoothstep(width * 0.75, width + 0.02, from_center);
	// Sáng ở chân, nhạt dần lên trên như ánh đèn hắt từ sân trong
	float rise = pow(UV.y, 1.4);
	float shimmer = 0.92 + 0.08 * sin(TIME * 2.3 + UV.x * 9.0);
	ALBEDO = light_color.rgb * intensity * slit * rise * shimmer;
	ALPHA = clamp(slit * rise, 0.0, 1.0);
}
