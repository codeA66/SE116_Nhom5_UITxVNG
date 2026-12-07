shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader After-Slash 2 tầng cách điệu cho Phase 2 (70% Sapphire-Cyan Phase 1 + 30% Lam Cobalt & lỗ cắt giọt stylized).
// Khống chế HDR chính xác: chỉ rìa lưỡi cắt ngoài cùng phát sáng trắng sắc, toàn bộ thân vòng cung giữ sâu sắc độ Lam Cobalt -> Xanh Băng Điện.
// UV.x = tiến độ dọc cung chém từ Trái -> Phải [0..1].
// UV.y = bán kính từ mép trong (gần tay = 0.0) ra rìa lưỡi cắt ngoài cùng (1.0).
uniform int layer_mode = 0;
uniform vec4 deep_indigo : source_color = vec4(0.015, 0.07, 0.38, 1.0);
uniform vec4 cobalt_color : source_color = vec4(0.04, 0.22, 0.82, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.10, 0.76, 1.0, 1.0);
uniform vec4 edge_white : source_color = vec4(0.95, 0.995, 1.0, 1.0);
uniform float arc_head : hint_range(0.0, 1.2) = 1.0;
uniform float arc_tail : hint_range(-0.4, 1.2) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 4.0) = 1.35;
uniform float freeze_flash : hint_range(0.0, 1.5) = 0.0;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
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

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.56 * vnoise(p);
	v += 0.29 * vnoise(p * 2.15 + vec2(9.1, 4.3));
	v += 0.15 * vnoise(p * 4.35 - vec2(3.7, 13.5));
	return v;
}

float voronoi_droplet(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md = 4.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			md = min(md, d);
		}
	}
	return sqrt(md);
}

void fragment() {
	float span = max(arc_head - arc_tail, 0.02);
	float trail_u = (UV.x - arc_tail) / span; // 1.0 ngay sát lưỡi dao đang chém, 0.0 ở đuôi tan.
	if (trail_u <= -0.02 || trail_u >= 1.03 || fade <= 0.005) {
		discard;
	}

	float head_cut = 1.0 - smoothstep(0.955, 1.015, trail_u);
	float tail_cut = smoothstep(0.0, 0.26, trail_u);
	float arc_ends = smoothstep(0.0, 0.035, UV.x) * (1.0 - smoothstep(0.965, 1.0, UV.x));
	float head_power = smoothstep(0.45, 0.98, trail_u);

	float flow_t = TIME * 3.8 + seed;
	float wave_n = fbm(vec2(UV.x * 7.5 - flow_t * 0.55, UV.y * 3.2 + seed));
	// Mép trong vuốt mảnh dần về đuôi cho dáng lưỡi liềm sắc gọn như hình mẫu.
	float inner_start = mix(0.72, 0.14, pow(clamp(trail_u, 0.0, 1.0), 0.74)) + (wave_n - 0.5) * 0.12;
	float outer_end = 0.988 - (1.0 - trail_u) * 0.07;

	if (layer_mode == 0) {
		// === TẦNG 1: AFTER-SLASH CÁCH ĐIỆU SẮC NÉT ===
		float band = smoothstep(inner_start - 0.035, inner_start + 0.045, UV.y)
			* (1.0 - smoothstep(outer_end - 0.028, outer_end + 0.012, UV.y));

		// Lỗ khoét giọt oval sắc cạnh (chỉ chừa lại rìa cắt ngoài & mũi lưỡi để tạo nét vẽ tay cực rõ).
		vec2 drop_uv = vec2(UV.x * 10.5 - seed * 0.7, UV.y * 4.6 + sin(UV.x * 8.5) * 0.28);
		float cells = voronoi_droplet(drop_uv);
		float hole_zone = (1.0 - smoothstep(0.72, 0.87, UV.y)) * (1.0 - smoothstep(0.78, 0.95, trail_u));
		float hole_thresh = mix(0.37, 0.16, clamp(trail_u * 0.72 + UV.y * 0.32, 0.0, 1.0));
		float cel_cutout = mix(1.0, smoothstep(hole_thresh - 0.035, hole_thresh + 0.035, cells), hole_zone);

		// Dải sọc tốc độ sắc gọn tách lớp màu Lam Cobalt thẫm / Xanh Băng Điện.
		float speed_streaks = smoothstep(0.42, 0.70, sin(UV.y * 24.0 + wave_n * 4.8 - UV.x * 14.0) * 0.5 + 0.5);
		float rim_razor = smoothstep(0.84, 0.945, UV.y) * (1.0 - smoothstep(0.96, 0.996, UV.y));
		float blade_front = smoothstep(0.90, 0.985, trail_u) * smoothstep(inner_start + 0.08, 0.95, UV.y);
		float inner_rim = (1.0 - smoothstep(0.0, 0.042, abs(UV.y - (inner_start + 0.03)))) * smoothstep(0.18, 0.72, trail_u);

		float shape = band * cel_cutout * head_cut * tail_cut * arc_ends;
		float alpha = clamp(max(shape * 0.94, max(rim_razor * head_cut * tail_cut * 0.98, inner_rim * 0.76)) * fade, 0.0, 0.96);
		if (alpha < 0.02) {
			discard;
		}

		// Giữ phân tầng màu sâu sắc: Indigo-Cobalt (trong/đuôi) -> Cobalt tươi (giữa) -> Cyan sáng -> Trắng tinh thể CHỈ ở rìa cắt ngoài!
		vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, smoothstep(0.10, 0.58, UV.y + trail_u * 0.22));
		col = mix(col, cyan_color.rgb, smoothstep(0.46, 0.84, UV.y + speed_streaks * 0.22 + head_power * 0.14));
		float white_mask = clamp(rim_razor * 0.95 + blade_front * 0.75 + inner_rim * 0.35 + freeze_flash * 0.25, 0.0, 1.0);
		col = mix(col, edge_white.rgb, white_mask);

		// Chỉ đẩy HDR > 1.3 trên mép cắt ngoài & đầu mũi dao; phần thân giữ ~0.90..1.18 để không bao giờ cháy trắng bệt!
		float hdr = intensity * mix(0.76, 1.48, clamp(rim_razor * 0.92 + blade_front * 0.70, 0.0, 1.0)) * (1.0 + freeze_flash * 0.25);
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else {
		// === TẦNG 2: DẢI TRONG SUỐT ĐUỔI SAU (Secondary translucent wispy frost ribbon + sao lóe) ===
		float wisp_n = fbm(vec2(UV.x * 9.5 - flow_t * 0.9, UV.y * 5.2 - seed));
		float band2 = smoothstep(max(inner_start - 0.16, 0.02), inner_start + 0.10, UV.y)
			* (1.0 - smoothstep(0.88, 1.0, UV.y));
		float wisps = smoothstep(0.32, 0.76, wisp_n + (UV.y - 0.5) * 0.28);
		float sparkles = smoothstep(0.81, 0.94, vnoise(vec2(UV.x * 34.0 - seed, UV.y * 16.0 + TIME * 4.0))) * band2;

		float alpha2 = (band2 * wisps * 0.48 + sparkles * 0.72) * head_cut * smoothstep(0.0, 0.22, trail_u) * arc_ends * fade;
		if (alpha2 < 0.015) {
			discard;
		}
		vec3 col2 = mix(deep_indigo.rgb * 1.35, cyan_color.rgb, smoothstep(0.22, 0.86, UV.y + wisp_n * 0.24));
		col2 = mix(col2, edge_white.rgb, clamp(sparkles * 0.95 + smoothstep(0.82, 0.96, UV.y) * 0.35, 0.0, 1.0));
		ALBEDO = col2 * (intensity * 0.85 * (1.0 + freeze_flash * 0.22));
		ALPHA = clamp(alpha2, 0.0, 0.74);
	}
}
