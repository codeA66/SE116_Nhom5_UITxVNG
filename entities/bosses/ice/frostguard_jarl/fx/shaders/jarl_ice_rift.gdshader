shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Vệt lỗ không gian băng phong cách hiện đại – sắc gọn (clean glacial trench, bỏ lưới Voronoi rối & đốm tròn cũ)
// và dải cảnh báo chéo cho 2H_attack.
// UV.x = bề ngang khe [0..1], UV.y = chiều dài khe [0..1] (tự scale theo rift_length tính bằng mét).
uniform vec4 abyss_color : source_color = vec4(0.006, 0.022, 0.082, 1.0);
uniform vec4 deep_vein_color : source_color = vec4(0.04, 0.36, 0.90, 1.0);
uniform vec4 glow_color : source_color = vec4(0.18, 0.80, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform float rift_length : hint_range(0.5, 60.0) = 12.0;
uniform float warning_progress : hint_range(0.0, 1.0) = 0.0;
uniform float close_progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float is_warning_strip : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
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
	v += 0.58 * value_noise(p);
	v += 0.28 * value_noise(p * 2.09 + vec2(11.4, 6.2));
	v += 0.14 * value_noise(p * 4.21 - vec2(4.7, 17.5));
	return v;
}

float line_mask(float d, float w) {
	return 1.0 - smoothstep(w, w + max(fwidth(d), 0.002), abs(d));
}

void fragment() {
	float edge_x = abs(UV.x - 0.5) * 2.0;
	float edge_y = abs(UV.y - 0.5) * 2.0;

	if (is_warning_strip > 0.5) {
		// Dải cảnh báo chéo hiện đại dưới chân cho 2H_attack.
		float n_w = fbm(vec2(UV.x * 5.0, UV.y * 12.0 - TIME * 4.5));
		float pulse = 0.65 + 0.35 * sin(TIME * (10.0 + warning_progress * 10.0));
		float inside = (1.0 - smoothstep(0.80, 0.98, edge_x + (n_w - 0.5) * 0.08)) * (1.0 - smoothstep(0.93, 1.0, edge_y));
		float fill_zone = smoothstep(UV.y - 0.04, UV.y + 0.02, clamp(warning_progress, 0.0, 1.0));
		float border = line_mask(edge_x - 0.86, 0.032) + line_mask(edge_y - 0.94, 0.024);
		float center_glow = (1.0 - edge_x) * (0.24 + 0.52 * warning_progress);
		vec3 w_col = mix(glow_color.rgb, rim_color.rgb, clamp(border + warning_progress * 0.45, 0.0, 1.0));
		float a_w = clamp((center_glow + border * 0.88) * inside * fade, 0.0, 0.92);
		if (a_w < 0.015) {
			discard;
		}
		ALBEDO = w_col * (0.95 + 1.25 * fill_zone + 0.40 * pulse);
		ALPHA = a_w;
	} else {
		// Khe cắt không gian băng hiện đại – sạch gọn:
		// 1) Mép cắt góc cạnh sắc bén (không viền mây phồng), 2) Lõi vực sâu sạch có luồng sáng dọc hướng chém,
		// 3) Hai đường viền bevel sắc lạnh + sóng tích lực chảy mượt từ gốc tới tường (không đốm tròn).
		float world_y = UV.y * max(rift_length, 1.0);
		float y_norm = UV.y;
		float end_taper = smoothstep(0.0, 0.85, world_y) * smoothstep(0.0, 1.15, max(rift_length - world_y, 0.0));

		// Tạo đường mép cắt tinh thể góc cạnh gọn gàng (tần số thấp + độ sắc cao, tránh rối).
		float facet_cut = (value_noise(vec2(world_y * 0.72 + seed, sign(UV.x - 0.5) * 3.1)) - 0.5) * 0.17
			+ (value_noise(vec2(world_y * 2.15 - seed, sign(UV.x - 0.5) * 7.3)) - 0.5) * 0.06;
		float shrink = close_progress * 0.92;
		float half_w = max(0.02, (0.80 - shrink) * mix(0.24, 1.0, end_taper));
		float d_edge = edge_x + facet_cut;

		// Vỏ tối tiếp xúc mảnh giúp khe nổi khối cắt sâu vào nền sàn băng.
		float outer_ground = (1.0 - smoothstep(half_w + 0.01, half_w + 0.16, d_edge))
			* (1.0 - smoothstep(0.96, 1.0, edge_y));
		// Thân khe cắt sâu sắc nét.
		float chasm = (1.0 - smoothstep(half_w - 0.035, half_w + 0.015, d_edge))
			* (1.0 - smoothstep(0.95, 1.0, edge_y));

		// Chiều sâu Parallax tinh gọn: 2 lớp sọc ánh băng dọc trượt theo góc nhìn VIEW (hiện đại, không rối).
		vec2 view_tan = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
		vec2 p_uv = vec2((UV.x - 0.5) * 2.6 - view_tan.x * 0.32, world_y * 0.34 - view_tan.y * 0.32 - TIME * 0.45);
		float streak_a = smoothstep(0.46, 0.84, fbm(vec2(p_uv.x * 2.6, p_uv.y * 0.65 + seed)));
		float streak_b = smoothstep(0.58, 0.90, fbm(vec2(p_uv.x * 5.2 + 3.1, p_uv.y * 1.15 - TIME * 0.9)));

		// Đường gân cắt chính thanh mảnh chạy dọc lõi giữa khe (xanh băng trong, không bị vệt trắng dày).
		float spine_wobble = (value_noise(vec2(world_y * 0.95 + seed, 2.5)) - 0.5) * 0.14;
		float center_spine = line_mask((UV.x - 0.5) * 2.0 + spine_wobble, 0.016 + warning_progress * 0.014) * chasm;

		// Hai đường viền bevel tinh thể sắc gọn ôm sát mép cắt.
		float sharp_rim = line_mask(d_edge - half_w + 0.02, 0.024) * (1.0 - smoothstep(0.95, 1.0, edge_y));
		float inner_bevel = smoothstep(half_w - 0.24, half_w - 0.02, d_edge) * chasm;

		// Sóng tích lực mượt dâng đều dọc toàn khe trong 0.5s chờ (không dùng sin(world_y) tạo đốm tròn).
		float charge = warning_progress;
		float sweep_front = 1.0 - smoothstep(0.0, 0.26, abs(y_norm - fract(TIME * 2.2)));
		float charge_glow = charge * (0.65 + 0.45 * sweep_front);

		vec3 interior = abyss_color.rgb;
		interior += deep_vein_color.rgb * (streak_a * (0.52 + charge * 0.55) + inner_bevel * 0.48);
		interior += glow_color.rgb * (streak_b * (0.42 + charge * 0.80) + center_spine * (0.55 + charge * 0.95));
		interior = mix(interior, rim_color.rgb * (1.1 + charge * 0.65), clamp(center_spine * (0.20 + charge * 0.35), 0.0, 0.72));
		interior += glow_color.rgb * (1.0 - smoothstep(0.0, max(half_w, 0.05), d_edge)) * charge_glow * 0.52;

		vec3 ground_col = vec3(0.008, 0.035, 0.11);
		vec3 final_col = mix(ground_col, interior, chasm);
		final_col += mix(glow_color.rgb, rim_color.rgb, 0.65) * sharp_rim * (1.05 + charge * 1.25);

		float close_fade = 1.0 - smoothstep(0.65, 1.0, close_progress);
		float alpha = max(chasm * 0.94, max(outer_ground * 0.52, sharp_rim * 0.95)) * fade * close_fade;
		if (alpha < 0.015) {
			discard;
		}
		ALBEDO = final_col;
		ALPHA = clamp(alpha, 0.0, 0.96);
	}
}
