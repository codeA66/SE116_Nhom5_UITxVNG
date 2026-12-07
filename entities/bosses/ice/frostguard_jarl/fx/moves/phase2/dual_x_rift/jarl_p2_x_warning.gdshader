shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader đa chế độ cho đòn Phase 2 — Song Dao Lướt Chém Chữ X (70% Sapphire-Cyan + 30% Lam Cobalt, khống chế HDR chống cháy trắng).
// mode = 0: Đường cảnh báo thẳng trên mặt sàn (mũi tên băng trượt dọc +Y, khóa hướng lóe sáng).
// mode = 1: Dấu cảnh báo chữ X phát sáng nổi bật trực tiếp tại vị trí Player (track 0.2s -> khóa co rít 0.3s).
// mode = 2: Dải After-Slash chữ X 2 tầng stylized (layer_role = 0 sắc nét khoét giọt, layer_role = 1 sương đuổi sau).
uniform int mode = 0;
uniform float layer_role = 0.0;
uniform vec4 deep_indigo : source_color = vec4(0.015, 0.07, 0.40, 1.0);
uniform vec4 cobalt_color : source_color = vec4(0.05, 0.26, 0.88, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.12, 0.80, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.95, 0.995, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.2) = 0.0;
uniform float lock_progress : hint_range(0.0, 1.0) = 0.0;
uniform float arc_head : hint_range(0.0, 1.2) = 1.0;
uniform float arc_tail : hint_range(-0.4, 1.2) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.28;
uniform float lane_length : hint_range(2.0, 32.0) = 12.0;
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

float voronoi_cell(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md = 4.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			md = min(md, dot(r, r));
		}
	}
	return sqrt(md);
}

void fragment() {
	if (fade <= 0.005) {
		discard;
	}

	if (mode == 0) {
		// === MODE 0: ĐƯỜNG CẢNH BÁO LAO THẲNG TRÊN MẶT SÀN ===
		float x_abs = abs(UV.x * 2.0 - 1.0); // 0 ở sống giữa, 1 ở 2 mép hành lang.
		float y_u = UV.y;                    // 0 ở chân gấu, 1 ở đầu đích lao.
		float reveal = 1.0 - smoothstep(progress - 0.06, progress + 0.04, y_u);
		if (reveal <= 0.005) {
			discard;
		}
		float end_fade = smoothstep(0.0, 0.06, y_u) * (1.0 - smoothstep(0.92, 1.0, y_u));
		float body_fill = (1.0 - smoothstep(0.76, 0.98, x_abs)) * 0.34;
		float side_rails = smoothstep(0.82, 0.91, x_abs) * (1.0 - smoothstep(0.94, 1.0, x_abs));
		float center_line = 1.0 - smoothstep(0.0, 0.055, x_abs);

		// Mũi tên băng chevron chạy dọc hướng lao giúp Player nhìn thấy ngay hướng xung phong ở camera 38m.
		float chev_coord = y_u * max(lane_length * 0.45, 2.0) - TIME * (4.2 + lock_progress * 4.5) + x_abs * 0.65;
		float chev_frac = fract(chev_coord);
		float chevron = smoothstep(0.0, 0.14, chev_frac) * (1.0 - smoothstep(0.24, 0.42, chev_frac)) * (1.0 - smoothstep(0.72, 0.92, x_abs));

		float pulse = 0.86 + 0.14 * sin(TIME * (10.0 + lock_progress * 18.0));
		float alpha = clamp((body_fill + side_rails * 0.92 + center_line * 0.48 + chevron * 0.72) * reveal * end_fade * fade, 0.0, 0.90);
		if (alpha < 0.02) {
			discard;
		}

		vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, clamp(body_fill * 1.4 + chevron * 0.4, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(chevron * 0.85 + side_rails * 0.75 + center_line * 0.60, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(side_rails * (0.45 + lock_progress * 0.45) + lock_progress * chevron * 0.55, 0.0, 0.95));
		float hdr = intensity * mix(0.82, 1.38, clamp(side_rails + lock_progress * 0.6, 0.0, 1.0)) * pulse;
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: DẤU CẢNH BÁO CHỮ X TRỰC TIẾP TẠI VỊ TRÍ PLAYER ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.05) {
			discard;
		}
		// Độ dày 2 nét chéo chữ X co gọn & sắc cạnh dần khi chuyển từ bám theo (0.2s) sang khóa cứng (0.3s).
		float arm_len = mix(0.88, 0.74, lock_progress);
		float d1 = abs(p.x - p.y) * 0.70710678;
		float d2 = abs(p.x + p.y) * 0.70710678;
		float taper = 1.0 - smoothstep(arm_len * 0.78, arm_len, r);
		float half_w = mix(0.105, 0.072, lock_progress) * mix(1.0, 0.35, smoothstep(0.35, arm_len, r));

		float bar1 = (1.0 - smoothstep(half_w * 0.55, half_w, d1)) * taper;
		float bar2 = (1.0 - smoothstep(half_w * 0.55, half_w, d2)) * taper;
		float x_shape = max(bar1, bar2);

		float core1 = (1.0 - smoothstep(half_w * 0.12, half_w * 0.38, d1)) * taper;
		float core2 = (1.0 - smoothstep(half_w * 0.12, half_w * 0.38, d2)) * taper;
		float x_core = max(core1, core2);

		// Vòng khóa ngoài co rít vào tâm trong 0.3s khóa cứng báo chính xác thời điểm rạch bùng!
		float ring_r = mix(0.92, 0.62, lock_progress);
		float ang = atan(p.y, p.x);
		float seg_mask = smoothstep(0.18, 0.32, abs(sin(ang * 4.0 + TIME * (2.6 + lock_progress * 6.5))));
		float outer_ring = (1.0 - smoothstep(0.012, 0.042, abs(r - ring_r))) * mix(0.65, 1.0, seg_mask);
		float inner_glow = (1.0 - smoothstep(0.0, 0.34, r)) * (0.28 + lock_progress * 0.35);

		// 4 chấm sao góc chéo chữ X xoay lóe nổi bật từ góc camera 38m.
		float flash = 0.85 + 0.15 * sin(TIME * (14.0 + lock_progress * 26.0));
		float alpha = clamp((x_shape * 0.94 + outer_ring * 0.86 + inner_glow) * fade, 0.0, 0.96);
		if (alpha < 0.02) {
			discard;
		}

		vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, clamp(inner_glow + x_shape * 0.6, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(x_shape * 0.88 + outer_ring * 0.90, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(x_core * (0.68 + lock_progress * 0.32) + outer_ring * lock_progress * 0.55, 0.0, 0.98));
		float hdr = intensity * mix(0.88, 1.48, clamp(x_core + lock_progress * 0.55, 0.0, 1.0)) * flash;
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else {
		// === MODE 2: DẢI AFTER-SLASH CHỮ X 2 TẦNG STYLIZED ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.x - arc_tail) / span; // 1.0 ở đầu mũi dao đang rạch, 0.0 ở đuôi tan.
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float head_cut = 1.0 - smoothstep(0.94, 1.01, trail_u);
		float tail_cut = smoothstep(0.0, 0.24, trail_u);
		float y_dist = abs(UV.y * 2.0 - 1.0); // 0 ở lõi đường cắt, 1 ở 2 rìa ngoài.
		float width_profile = mix(0.28, 0.96, pow(clamp(trail_u, 0.0, 1.0), 0.62));
		float n = vnoise(vec2(UV.x * 10.0 - TIME * 4.5 + seed, UV.y * 5.0));

		if (layer_role < 0.5) {
			// Tầng 1: Dải chém sắc nét có lỗ khoét giọt stylized & lõi cắt trắng-cyan.
			float band = 1.0 - smoothstep(width_profile * 0.68, width_profile, y_dist + (n - 0.5) * 0.14);
			float cells = voronoi_cell(vec2(UV.x * 11.0 - seed, UV.y * 4.8));
			float cutout_zone = smoothstep(0.26, 0.72, y_dist) * (1.0 - smoothstep(0.74, 0.94, trail_u));
			float cutout = mix(1.0, smoothstep(0.24, 0.36, cells), cutout_zone);
			float razor_core = 1.0 - smoothstep(0.0, width_profile * 0.28, y_dist);
			float alpha = clamp((band * cutout * 0.90 + razor_core * 0.95) * head_cut * tail_cut * fade, 0.0, 0.95);
			if (alpha < 0.02) {
				discard;
			}
			vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, smoothstep(0.12, 0.65, 1.0 - y_dist));
			col = mix(col, cyan_color.rgb, smoothstep(0.35, 0.85, (1.0 - y_dist) + trail_u * 0.25));
			col = mix(col, white_core.rgb, clamp(razor_core * 0.92 + smoothstep(0.88, 0.98, trail_u) * 0.65, 0.0, 0.98));
			ALBEDO = col * (intensity * mix(0.78, 1.46, razor_core));
			ALPHA = alpha;
		} else {
			// Tầng 2: Dải sương băng bán trong suốt rộng hơn đuổi sau + lấp lánh sao.
			float band2 = 1.0 - smoothstep(width_profile * 0.45, min(width_profile * 1.12, 1.0), y_dist);
			float wisps = smoothstep(0.32, 0.78, n);
			float sparks = smoothstep(0.84, 0.96, vnoise(vec2(UV.x * 32.0 + seed, UV.y * 14.0 + TIME * 5.0))) * band2;
			float alpha2 = clamp((band2 * wisps * 0.46 + sparks * 0.72) * head_cut * tail_cut * fade, 0.0, 0.72);
			if (alpha2 < 0.015) {
				discard;
			}
			vec3 col2 = mix(cobalt_color.rgb, cyan_color.rgb, smoothstep(0.2, 0.8, 1.0 - y_dist));
			col2 = mix(col2, white_core.rgb, clamp(sparks * 0.92, 0.0, 1.0));
			ALBEDO = col2 * (intensity * 0.90);
			ALPHA = alpha2;
		}
	}
}
