// Quầng ấm quanh linh hồn khu Lửa. Khu này sương đỏ dày: quầng của khu Gió ăn sương nên lộ khung vuông, ở đây phải tắt sương.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.6, 0.24, 1.0);
uniform vec4 called_color : source_color = vec4(0.75, 0.2, 0.05, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 0.42;
instance uniform float called : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float body = max(1.0 - length(p * vec2(1.25, 1.0)), 0.0);
	float breath = 0.92 + 0.08 * sin(TIME * 2.3 + phase);
	ALBEDO = mix(glow_color.rgb, called_color.rgb, called) * body * body * strength * breath * (1.0 - fade);
}
