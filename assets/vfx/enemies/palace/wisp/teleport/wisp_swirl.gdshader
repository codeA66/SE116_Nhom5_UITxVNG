// Cột khói xoáy lúc pháp sư tan ra / hiện lại: mặt trụ hở, các dải khói xoắn bốc lên rồi rách dần.
// progress 0..1. UV.x quanh trụ, UV.y = 0 ở đỉnh.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 light_color : source_color = vec4(0.8, 0.58, 1.0, 1.0);
uniform vec4 dark_color : source_color = vec4(0.3, 0.1, 0.55, 1.0);
uniform float progress = 0.0;
uniform float bands = 3.0;
uniform float twist = 1.4;

void fragment() {
	float height = 1.0 - UV.y;
	float turn = fract(UV.x * bands + height * twist * bands * 0.5 - progress * 2.6);
	float ragged = sin(UV.x * 31.0 + height * 9.0) * 0.05 + sin(UV.x * 17.0 - height * 14.0) * 0.05;
	// Dải khói mọc từ chân lên trong nửa đầu, tan từ chân lên trong nửa sau
	float top = smoothstep(0.0, 0.45, progress) * 1.15;
	float bottom = smoothstep(0.4, 1.0, progress) * 1.15;
	float alive = step(height + ragged, top) * step(bottom, height + ragged + 0.02);
	float width = 0.62 * sin(PI * clamp(height * 0.9 + 0.05, 0.0, 1.0)) * (1.0 - 0.5 * progress);
	float band = step(turn, width + ragged);
	ALBEDO = mix(dark_color.rgb, light_color.rgb, step(turn, width * 0.38));
	ALPHA = band * alive * 0.88;
}
