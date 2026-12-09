shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Vệt khe băng cong ôm đúng quỹ đạo vòng cung của đòn Phase 2 1H Đại Đao Chém Ngang.
// Giữ 70% ngôn ngữ rãnh băng sắc gọn Phase 1 (jarl_ice_rift) + 30% gân Lam Cobalt và sóng mở/đóng tuần tự Trái -> Phải.
// UV.x = bề ngang khe cắt theo bán kính [0..1], UV.y = tiến độ góc dọc vòng cung Trái -> Phải [0..1].
uniform vec4 abyss_color : source_color = vec4(0.006, 0.018, 0.088, 1.0);
uniform vec4 cobalt_vein_color : source_color = vec4(0.05, 0.28, 0.94, 1.0);
uniform vec4 glow_color : source_color = vec4(0.16, 0.82, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.94, 0.995, 1.0, 1.0);
uniform float arc_length : hint_range(2.0, 48.0) = 16.0;
uniform float reveal_progress : hint_range(0.0, 1.15) = 0.0; // Quét mở khe từ Trái (0) -> Phải (1) theo lưỡi dao
uniform float erupt_wave : hint_range(-0.2, 1.25) = -0.2;    // Sóng sáng tích lực chạy trước mũi gai băng Trái -> Phải
uniform float close_wave : hint_range(-0.2, 1.35) = -0.2;    // Sóng đóng khe tuần tự Trái -> Phải sau khi gai vỡ
uniform float fade : hint_range(0.0, 1.0) = 1.0;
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
	float reveal_mask = 1.0 - smoothstep(reveal_progress - 0.045, reveal_progress + 0.015, UV.y);
	if (reveal_mask <= 0.01 || fade <= 0.01) {
		discard;
	}

	// Độ khép cục bộ tại điểm UV.y dọc cung (đóng dần từ Trái -> Phải).
	float local_close = smoothstep(close_wave - 0.26, close_wave + 0.04, UV.y);
	local_close = 1.0 - local_close; // 1.0 = đã đóng ở bên trái sau sóng close_wave, 0.0 = đang mở
	if (local_close >= 0.98) {
		discard;
	}

	float world_s = UV.y * max(arc_length, 2.0);
	float edge_x = abs(UV.x - 0.5) * 2.0;
	float edge_y = abs(UV.y - 0.5) * 2.0;
	float end_taper = smoothstep(0.0, 1.15, world_s) * smoothstep(0.0, 1.15, max(arc_length - world_s, 0.0));

	float facet_cut = (value_noise(vec2(world_s * 0.78 + seed, sign(UV.x - 0.5) * 3.1)) - 0.5) * 0.18
		+ (value_noise(vec2(world_s * 2.25 - seed, sign(UV.x - 0.5) * 7.3)) - 0.5) * 0.065;
	float half_w = max(0.02, (0.82 - local_close * 0.90) * mix(0.22, 1.0, end_taper));
	float d_edge = edge_x + facet_cut;

	float end_cap = 1.0 - smoothstep(0.955, 1.0, edge_y);
	float outer_ground = (1.0 - smoothstep(half_w + 0.01, half_w + 0.17, d_edge)) * end_cap;
	float chasm = (1.0 - smoothstep(half_w - 0.035, half_w + 0.015, d_edge)) * end_cap;

	// Chiều sâu Parallax băng & luồng năng lượng Lam Cobalt chảy dọc vòng cung.
	vec2 view_tan = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
	vec2 p_uv = vec2((UV.x - 0.5) * 2.6 - view_tan.x * 0.30, world_s * 0.32 - view_tan.y * 0.30 - TIME * 0.55);
	float streak_a = smoothstep(0.44, 0.82, fbm(vec2(p_uv.x * 2.6, p_uv.y * 0.65 + seed)));
	float streak_b = smoothstep(0.56, 0.88, fbm(vec2(p_uv.x * 5.0 + 3.1, p_uv.y * 1.15 - TIME * 1.05)));

	float spine_wobble = (value_noise(vec2(world_s * 0.95 + seed, 2.5)) - 0.5) * 0.14;
	// Sóng sáng tích lực chạy ngay trước mũi gai băng đang trồi Trái -> Phải.
	float wave_boost = exp(-pow((UV.y - erupt_wave) / 0.10, 2.0)) * step(-0.15, erupt_wave);
	float cut_tip_glow = exp(-pow((UV.y - reveal_progress) / 0.07, 2.0)) * step(reveal_progress, 1.04);
	float charge = clamp(wave_boost * 1.15 + cut_tip_glow * 0.95, 0.0, 1.4);

	float center_spine = line_mask((UV.x - 0.5) * 2.0 + spine_wobble, 0.018 + charge * 0.016) * chasm;
	float sharp_rim = line_mask(d_edge - half_w + 0.02, 0.026) * end_cap;
	float inner_bevel = smoothstep(half_w - 0.25, half_w - 0.02, d_edge) * chasm;

	vec3 interior = abyss_color.rgb;
	interior += cobalt_vein_color.rgb * (streak_a * (0.62 + charge * 0.58) + inner_bevel * 0.54);
	interior += glow_color.rgb * (streak_b * (0.48 + charge * 0.85) + center_spine * (0.65 + charge * 1.05));
	interior = mix(interior, rim_color.rgb * (1.18 + charge * 0.72), clamp(center_spine * (0.24 + charge * 0.42), 0.0, 0.78));
	interior += glow_color.rgb * (1.0 - smoothstep(0.0, max(half_w, 0.05), d_edge)) * charge * 0.62;

	vec3 ground_col = vec3(0.008, 0.032, 0.12);
	vec3 final_col = mix(ground_col, interior, chasm);
	final_col += mix(glow_color.rgb, rim_color.rgb, 0.70) * sharp_rim * (1.15 + charge * 1.35);

	float close_fade = 1.0 - smoothstep(0.62, 1.0, local_close);
	float alpha = max(chasm * 0.95, max(outer_ground * 0.55, sharp_rim * 0.96)) * reveal_mask * close_fade * fade;
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = final_col;
	ALPHA = clamp(alpha, 0.0, 0.96);
}
