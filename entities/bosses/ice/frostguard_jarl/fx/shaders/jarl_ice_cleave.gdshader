shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 4 tầng chuyên biệt cho đòn 2H_attack (WebGL-safe, không dùng instance uniform):
// mode 0 = Vệt cảnh báo chéo nổi bật (nền tối tương phản cao + ray laser + chevron + cặp thanh kẹp thời gian + chớp khóa);
// mode 1 = Màn ánh sáng rọi từ trên trời báo hiệu sắp giáng đòn xuống vệt chéo;
// mode 2 = Lưỡi chém băng khổng lồ giáng từ trên trời xuống (cốt trắng sắc lẹm + plasma cuộn rơi + chớp chạm đất);
// mode 3 = Rãnh xẻ đất sâu hiện đại cày theo vệt chém, nguội và khép gọn ở pha dư chấn.
uniform int mode = 0;
uniform vec4 abyss_color : source_color = vec4(0.004, 0.014, 0.052, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.28, 0.84, 1.0);
uniform vec4 body_color : source_color = vec4(0.16, 0.80, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform float span_length : hint_range(1.0, 40.0) = 18.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float lock_flash : hint_range(0.0, 1.0) = 0.0;
uniform float is_locked : hint_range(0.0, 1.0) = 0.0;
uniform float carve_u : hint_range(0.0, 1.0) = 1.0;
uniform float close_progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 6.0) = 1.9;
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
	v += 0.56 * value_noise(p);
	v += 0.29 * value_noise(p * 2.13 + vec2(13.1, 7.9));
	v += 0.15 * value_noise(p * 4.31 - vec2(6.4, 18.2));
	return v;
}

float line_mask(float d, float w) {
	return 1.0 - smoothstep(w, w + max(fwidth(d), 0.002), abs(d));
}

void fragment() {
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = intensity;

	if (mode == 0) {
		// mode 0: Vệt cảnh báo chéo nổi bật trên mọi nền (kể cả hoa tuyết giữa sân).
		float ex = abs(UV.x - 0.5) * 2.0;
		float ey = abs(UV.y - 0.5) * 2.0;
		float world_y = UV.y * max(span_length, 1.0);
		float in_x = 1.0 - smoothstep(0.95, 1.0, ex);
		float in_y = 1.0 - smoothstep(0.96, 1.0, ey);
		float mask = in_x * in_y;

		// Nền xanh-đen cực đậm tạo độ tương phản gắt tách khỏi hoa tuyết phát sáng trên sàn.
		float backing = (1.0 - smoothstep(0.84, 0.98, ex)) * in_y;

		// Hai đường ray viền sắc nét + đầu chốt giới hạn.
		float outer_rail = line_mask(ex - 0.90, 0.032) * in_y;
		float end_caps = line_mask(ey - 0.965, 0.018) * (1.0 - smoothstep(0.90, 0.98, ex));

		// Hai thanh kẹp thời gian chạy từ mép (0.86) khép dần về trục tâm (0.04) báo đúng thời điểm giáng đòn!
		float clamp_pos = mix(0.84, 0.03, pow(clamp(progress, 0.0, 1.0), 1.15));
		float scissor_bars = line_mask(ex - clamp_pos, 0.028) * in_y;

		// Đường gân tâm nứt sáng tăng dần khi đếm ngược tới 0.6s.
		float fault_w = mix(0.022, 0.14, pow(clamp(progress, 0.0, 1.0), 1.8));
		float center_fault = (1.0 - smoothstep(fault_w * 0.35, fault_w, ex)) * in_y;

		// Mũi tên chevron chĩa mũi nhọn (+ex) và chảy xuôi đúng hướng lưỡi chém sắp rạch qua (nhanh hơn sau khi khóa).
		float chev_spd = mix(3.2, 6.8, is_locked);
		float chev_phase = world_y * 0.44 + ex * 0.42 - TIME * chev_spd + seed;
		float chev = line_mask(fract(chev_phase) - 0.5, 0.075) * (1.0 - smoothstep(0.62, 0.88, ex)) * in_y;

		// Rung nhịp báo nguy hiểm ở 35% cuối + chớp lóe gắt khoảnh khắc khóa 0.2s.
		float urgency = smoothstep(0.55, 1.0, progress);
		float pulse = 0.72 + 0.28 * sin(TIME * (10.0 + urgency * 18.0));
		float lock_sweep = lock_flash * (0.55 + 0.45 * (1.0 - ex));

		float glow_lines = clamp(
			outer_rail * 1.10
			+ end_caps * 0.95
			+ scissor_bars * (0.85 + urgency * 0.55)
			+ center_fault * (0.45 + progress * 1.15)
			+ chev * (0.48 + is_locked * 0.45),
			0.0, 1.6
		);
		vec3 bg_col = mix(abyss_color.rgb, deep_color.rgb, clamp(progress * 0.35 + (1.0 - ex) * 0.14, 0.0, 1.0));
		vec3 line_col = mix(body_color.rgb, core_color.rgb, clamp(outer_rail * 0.75 + scissor_bars * 0.65 + center_fault * (0.35 + urgency * 0.65) + lock_sweep, 0.0, 1.0));
		col = mix(bg_col, line_col, clamp(glow_lines, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(lock_sweep * 0.85, 0.0, 1.0));

		float base_alpha = max(backing * (0.76 + progress * 0.14), clamp(glow_lines, 0.0, 1.0));
		alpha = clamp(base_alpha * mask * fade, 0.0, 0.96);
		hdr = mix(0.90, intensity * (1.15 + urgency * 0.85 + lock_flash * 1.15), clamp(glow_lines * 0.85 + lock_sweep, 0.0, 1.0));
	} else if (mode == 1) {
		// mode 1: Màn sáng rọi dọc từ trên trời xuống dọc dải cảnh báo (UV.y = 0 đáy sàn, UV.y = 1 trên cao).
		float h = clamp(UV.y, 0.0, 1.0);
		float x_end = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
		float vert_fade = (1.0 - smoothstep(0.15, 0.98, h)) * smoothstep(0.0, 0.04, h);
		float n_curt = fbm(vec2(UV.x * 16.0 + seed, h * 3.0 + TIME * 4.5));
		float shafts = smoothstep(0.36, 0.88, 0.5 + 0.5 * sin(UV.x * 46.0 + n_curt * 3.2)) * 0.55 + n_curt * 0.35;
		float streak_drop = pow(fract(h * 1.8 + TIME * 2.4 + UV.x * 2.3), 3.0) * 0.55;
		float build = smoothstep(0.10, 1.0, progress);

		col = mix(deep_color.rgb, body_color.rgb, clamp(1.0 - h * 0.65 + shafts * 0.35, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp((1.0 - h) * build * 0.42 + streak_drop * 0.42, 0.0, 1.0));
		alpha = clamp((0.10 + shafts * 0.32 + streak_drop * 0.24) * x_end * vert_fade * (0.22 + 0.62 * build) * fade, 0.0, 0.62);
		hdr = intensity * (0.62 + build * 0.48 + lock_flash * 0.42);
	} else if (mode == 2) {
		// mode 2: Lưỡi chém khổng lồ giáng từ trên trời xuống:
		// UV.x = 1.0 là mép cắt sắc trước mũi, UV.x = 0.0 là vệt năng lượng tạt phía sau;
		// UV.y = 0.0 là điểm chạm xé mặt đất, UV.y = 1.0 vươn lên trời cao.
		float u_x = clamp(UV.x, 0.0, 1.0);
		float h = clamp(UV.y, 0.0, 1.0);
		float top_taper = 1.0 - smoothstep(0.76, 1.0, h);
		float front_cut = smoothstep(0.84, 0.97, u_x) * (1.0 - smoothstep(0.975, 1.0, u_x));
		float wake_flow = fbm(vec2(u_x * 6.5 - TIME * 11.0 + seed, h * 4.5 + TIME * 16.0));
		float razor_streaks = smoothstep(0.30, 0.88, wake_flow + (u_x - 0.35) * 0.55);
		float body_mask = smoothstep(0.04, 0.62, u_x) * (1.0 - smoothstep(0.975, 1.0, u_x));
		float ground_flare = (1.0 - smoothstep(0.0, 0.16, h)) * smoothstep(0.28, 0.96, u_x);
		float edge_serrate = smoothstep(0.18 + (1.0 - u_x) * 0.45, 0.85, wake_flow + u_x * 0.5);

		col = mix(deep_color.rgb, body_color.rgb, clamp(u_x * 1.15 + razor_streaks * 0.35, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(front_cut * 1.15 + ground_flare * 0.95 + pow(u_x, 3.2) * 0.80, 0.0, 1.0));
		alpha = clamp(max(front_cut * 1.0, body_mask * edge_serrate * (0.65 + 0.35 * razor_streaks)) * top_taper * fade, 0.0, 0.98);
		hdr = intensity * mix(1.0, 2.35, max(front_cut, ground_flare));
	} else {
		// mode 3: Rãnh xẻ đất sâu dọc tuyến 18m (hiện dần theo carve_u từ UV.y = 0 -> 1, sau đó khép lại theo close_progress).
		float ex = abs(UV.x - 0.5) * 2.0;
		float y_norm = clamp(UV.y, 0.0, 1.0);
		float world_y = y_norm * max(span_length, 1.0);

		float revealed = 1.0 - smoothstep(carve_u - 0.04, carve_u + 0.015, y_norm);
		if (revealed < 0.01) {
			discard;
		}
		float end_taper = smoothstep(0.0, 0.75, world_y) * smoothstep(0.0, 0.85, max(span_length - world_y, 0.0));
		float cut_jagged = (value_noise(vec2(world_y * 0.85 + seed, sign(UV.x - 0.5) * 4.1)) - 0.5) * 0.18
			+ (value_noise(vec2(world_y * 2.4 - seed, sign(UV.x - 0.5) * 9.3)) - 0.5) * 0.07;
		float half_w = max(0.02, (0.76 - close_progress * 0.88) * mix(0.28, 1.0, end_taper));
		float d_edge = ex + cut_jagged;

		float trench = (1.0 - smoothstep(half_w - 0.04, half_w + 0.02, d_edge)) * end_taper;
		float outer_bruise = (1.0 - smoothstep(half_w + 0.01, half_w + 0.18, d_edge)) * end_taper;
		float rim_bevel = line_mask(d_edge - half_w + 0.02, 0.028) * end_taper;

		// Lõi khe nóng rực ngay phía sau mũi cày rồi nguội dịu xuống màu vực băng sâu.
		float fresh_cut = smoothstep(max(0.0, carve_u - 0.24), carve_u, y_norm) * (1.0 - close_progress);
		float spine = line_mask((UV.x - 0.5) * 2.0 + cut_jagged * 0.45, 0.022 + fresh_cut * 0.045) * trench;
		float sub_streak = smoothstep(0.45, 0.86, fbm(vec2((UV.x - 0.5) * 3.5, world_y * 0.45 - TIME * 0.6 + seed))) * trench;

		vec3 interior = mix(abyss_color.rgb, deep_color.rgb, sub_streak * (0.65 - close_progress * 0.35));
		interior += body_color.rgb * (spine * (0.85 + fresh_cut * 1.15) + sub_streak * 0.35 * (1.0 - close_progress));
		interior = mix(interior, core_color.rgb * 1.45, clamp(spine * (0.45 + fresh_cut * 0.55), 0.0, 0.92));

		float cool_rim = 1.0 - close_progress * 0.72;
		vec3 ground_edge = vec3(0.006, 0.026, 0.085);
		col = mix(ground_edge, interior, trench);
		col += mix(body_color.rgb, core_color.rgb, 0.65) * rim_bevel * (1.05 + fresh_cut * 0.85) * cool_rim;

		float close_fade = 1.0 - smoothstep(0.68, 1.0, close_progress);
		alpha = clamp(max(trench * 0.96, max(outer_bruise * 0.56, rim_bevel * 0.95)) * revealed * fade * close_fade, 0.0, 0.96);
		hdr = 1.0 + fresh_cut * 0.65;
	}

	alpha = clamp(alpha, 0.0, 1.0);
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col * hdr;
	ALPHA = alpha;
}
