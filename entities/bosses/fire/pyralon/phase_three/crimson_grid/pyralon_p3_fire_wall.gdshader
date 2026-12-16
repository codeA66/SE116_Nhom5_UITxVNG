shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Tường lửa bát giác thấp bên trong (0 sát thương, chỉ chặn di chuyển):
// chân tường phát sáng rực rỡ vạch biên giới, lưỡi lửa bốc cao rõ ràng từ góc nhìn chéo trên xuống
// mà vẫn giữ độ trong suốt vừa đủ để thấy lông đỏ & tia laser phía sau.
uniform float rise_t : hint_range(0.0, 1.0) = 1.0;
uniform float fade_t : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float h = 1.0 - UV.y; // 0 = sàn, 1 = đỉnh tường
	float life = rise_t * (1.0 - fade_t);
	if (life <= 0.01) {
		discard;
	}
	float n1 = vnoise(vec2(UV.x * 14.0, h * 3.4 - TIME * 5.0));
	float n2 = vnoise(vec2(UV.x * 28.0 - TIME * 1.8, h * 6.8 - TIME * 7.5));
	float tongue = 0.5 + 0.5 * sin(UV.x * 38.0 + n1 * 4.2 - TIME * 3.5);
	float flame = n1 * 0.50 + n2 * 0.30 + tongue * 0.20;

	// Dựng ngọn lửa cao rõ đến ~78%..100% chiều cao quad với đỉnh nhấp nhô tự nhiên.
	float crest = (0.76 + 0.24 * flame) * life;
	float height_mask = 1.0 - smoothstep(max(0.05, crest - 0.28), crest, h);
	if (height_mask <= 0.01) {
		discard;
	}

	float base_seam = 1.0 - smoothstep(0.0, 0.22, h);
	float body_fire = (1.0 - smoothstep(0.08, 0.92, h)) * (0.48 + 0.52 * flame);
	float mid_ribs = smoothstep(0.25, 0.85, flame) * (1.0 - smoothstep(0.35, 0.98, h));

	vec3 deep_red = vec3(0.95, 0.12, 0.03);
	vec3 ember_orange = vec3(1.0, 0.46, 0.06);
	vec3 solar_gold = vec3(1.0, 0.90, 0.34);
	vec3 col = mix(deep_red, ember_orange, clamp(flame * 0.95 + base_seam * 0.45, 0.0, 1.0));
	col = mix(col, solar_gold, clamp(base_seam * 0.88 + mid_ribs * 0.55, 0.0, 1.0));

	float alpha = (base_seam * 0.92 + body_fire * 0.68 + mid_ribs * 0.36) * height_mask * (1.0 - fade_t);
	// Xuất màu HDR trực tiếp qua ALBEDO vì render_mode unshaded bỏ qua EMISSION.
	ALBEDO = col * (1.35 + base_seam * 1.15);
	ALPHA = clamp(alpha, 0.0, 0.94);
}
