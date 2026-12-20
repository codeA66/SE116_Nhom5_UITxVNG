shader_type spatial;
// Lớp phủ lúc lăn né có i-frame: thân ánh xanh trong mờ, viền sáng (fresnel). Dùng làm material_overlay nên không
// đụng material gốc của Foxy. unshaded + blend_add: bản web biên dịch nhanh, không cần đèn.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 ghost_color : source_color = vec4(0.45, 0.85, 1.0, 1.0);
// Độ sáng phủ đều cả thân (phần "mờ")
uniform float body_strength : hint_range(0.0, 1.0) = 0.35;
// Viền sáng quanh dáng
uniform float rim_strength : hint_range(0.0, 4.0) = 1.4;
uniform float rim_power : hint_range(0.5, 8.0) = 2.0;
// 0 = tắt, 1 = đủ (tween từ script)
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = ghost_color.rgb;
	ALPHA = clamp((body_strength + rim * rim_strength) * intensity, 0.0, 1.0);
}
