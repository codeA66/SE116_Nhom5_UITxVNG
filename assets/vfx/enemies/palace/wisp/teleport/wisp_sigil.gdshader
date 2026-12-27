// Vòng ấn dưới đất báo chỗ pháp sư sắp hiện: ba vòng, vạch chữ xoay ngược chiều nhau, tia sáng tụ vào tâm.
// gather 0..1: vòng vẽ dần từ ngoài vào, đầy đủ đúng lúc quái hiện ra.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 line_color : source_color = vec4(0.93, 0.72, 1.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.36, 0.08, 0.66, 1.0);
uniform float gather = 1.0;
uniform float turn_speed = 1.6;

float ring(float r, float at, float width) {
	float aa = max(fwidth(r), 0.002);
	return 1.0 - smoothstep(width - aa, width + aa, abs(r - at));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	float t = TIME * turn_speed / TAU;
	// Vòng ngoài khép dần theo góc
	float drawn = step(fract(a + 0.25), clamp(gather * 1.6, 0.0, 1.0));
	float line = max(ring(r, 0.93, 0.028) * drawn, ring(r, 0.66, 0.018) * step(0.25, gather));
	// Chữ ấn: các vạch dài ngắn khác nhau nằm giữa hai vòng
	float cell = (a + t) * 14.0;
	float id = floor(cell);
	float tall = 0.045 + 0.055 * fract(sin(id * 12.99) * 437.5);
	float mark = step(abs(fract(cell) - 0.5), 0.17) * step(abs(r - 0.795), tall) * step(fract(a + 0.25), clamp(gather * 1.4 - 0.1, 0.0, 1.0));
	// Ba tia cong tụ vào tâm
	float swirl = fract((a - t * 1.5) * 3.0 + r * 1.3);
	float reach = 1.0 - gather;
	float arm = step(swirl, 0.16 * smoothstep(0.0, 0.5, r)) * step(r, 0.62) * step(reach * 0.62, r);
	float heart = 1.0 - step(0.30 * gather, r);
	line = max(line, max(mark, arm));
	ALBEDO = mix(fill_color.rgb, line_color.rgb, max(line, heart));
	ALPHA = max(max(line, heart), 0.5 * step(r, 0.93) * clamp(gather * 1.5, 0.0, 1.0));
}
