shader_type spatial;
// Vòng triệu hồi ma thuật vẽ bằng toán trên một mặt phẳng: không cần texture, nhẹ cho bản web.
// blend_mix thay vì blend_add: cộng sáng gần như biến mất trên nền tuyết trắng
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.15, 0.95, 0.45, 1.0);
// Độ sáng tổng: script tăng dần lúc tụ, loé lúc quái ra, giảm về 0 lúc tắt
uniform float intensity : hint_range(0.0, 4.0) = 1.0;
uniform float spin_speed = 0.6;
uniform float rune_count = 18.0;

float band(float r, float center, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + 0.012, abs(r - center));
}

// Một tam giác đều nội tiếp: sáng trên 3 cạnh
float triangle_lines(vec2 p, float angle, float inner) {
	float lines = 0.0;
	for (int k = 0; k < 3; k++) {
		float a = angle + float(k) * 2.0943951;
		vec2 n = vec2(cos(a), sin(a));
		lines = max(lines, 1.0 - smoothstep(0.008, 0.022, abs(dot(p, n) - inner)));
	}
	return lines;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float spin = TIME * spin_speed;

	float rings = band(r, 0.95, 0.025) + band(r, 0.72, 0.012) * 0.8;

	// Dải ký tự quay giữa hai vòng: các vạch ngắn dài xen kẽ
	float seg = fract(a / 6.2831853 * rune_count + spin * 0.5);
	float glyph = step(0.25, seg) * step(seg, 0.7);
	float tall = step(0.5, fract(floor(a / 6.2831853 * rune_count + spin * 0.5) * 0.37));
	float rune_band = 1.0 - smoothstep(0.04 + tall * 0.03, 0.06 + tall * 0.03, abs(r - 0.835));
	float runes = glyph * rune_band * 0.9;

	// Ngôi sao 6 cánh quay ngược chiều, chỉ nằm trong vòng trong
	float star = max(triangle_lines(p, -spin, 0.35), triangle_lines(p, -spin + 1.0471976, 0.35));
	star *= step(r, 0.72);

	float core = pow(max(0.0, 1.0 - r), 3.0) * 0.35;

	float shape = clamp(rings + runes + star * 0.85 + core, 0.0, 1.6);
	// Lõi nét sáng hơn màu gốc khi loé (intensity > 1) nhưng vẫn giữ sắc xanh
	ALBEDO = mix(glow_color.rgb, vec3(1.0), clamp((intensity - 1.0) * 0.25, 0.0, 0.5) * step(0.9, shape));
	ALPHA = clamp(shape * intensity, 0.0, 1.0);
}
