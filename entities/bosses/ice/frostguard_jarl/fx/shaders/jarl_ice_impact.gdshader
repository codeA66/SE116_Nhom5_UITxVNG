shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 7 hiệu ứng băng cách điệu dùng chung (không dùng instance uniform để chạy ổn định trên WebGL):
// effect 0 = Vòng ấn tuyết lục giác tụ băng quanh tay khi kết tinh vũ khí;
// effect 1 = Sóng xung kích băng 2 tầng có tia băng xuyên tâm;
// effect 2 = Wall Ice Splash bung bẹt áp sát mặt tường khi đòn băng đập tường;
// effect 3 = Tia sao băng 4 cánh lấp lánh (đỉnh kết tinh / bụi sao sau khi vỡ);
// effect 4 = Dải khí lạnh chữ S xoắn bốc lên lúc vũ khí hoặc gai băng tan vỡ;
// effect 5 = Vòng cảnh báo đáp đất xanh băng cỡ lớn (viền ấn tuyết xoay + vòng nạp đầy báo nhịp rơi);
// effect 6 = Decal hố băng nứt xuyên tâm dưới chân đáp đất (lõi hố tối + mạch nứt phát sáng + viền sương tuyết).
uniform int effect = 0;
uniform vec4 deep_color : source_color = vec4(0.04, 0.30, 0.78, 1.0);
uniform vec4 body_color : source_color = vec4(0.16, 0.76, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.94, 0.99, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.5) = 1.0;
uniform float intensity : hint_range(0.0, 6.0) = 1.7;
uniform float seed = 0.0;

varying vec4 v_col;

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
	v += 0.55 * value_noise(p);
	v += 0.30 * value_noise(p * 2.13 + vec2(17.1, 8.7));
	v += 0.15 * value_noise(p * 4.29 - vec2(6.3, 19.4));
	return v;
}

float line_mask(float d, float w) {
	return 1.0 - smoothstep(w, w + max(fwidth(d), 0.002), abs(d));
}

float star_poly(float r, float ang, float sides, float scale_r, float width) {
	float seg = TAU / sides;
	float d_ang = mod(ang, seg) - seg * 0.5;
	float poly_r = (cos(seg * 0.5) / max(cos(d_ang), 0.08)) * scale_r;
	return line_mask(r - poly_r, width);
}

void vertex() {
	v_col = COLOR;
	if (effect == 4) {
		// 5 dải khí lạnh chữ S bung nở và xoắn bốc lên theo progress (0 -> 1).
		float swell = 1.0 + progress * 0.72;
		float twist = sin(VERTEX.y * 2.8 + seed + COLOR.r * TAU) * 0.34 * progress;
		VERTEX.xz = VERTEX.xz * swell + vec2(twist, -twist * 0.65);
		VERTEX.y += progress * (1.65 + COLOR.g * 0.85);
	} else if (effect == 3 && COLOR.a < 0.99) {
		// Nhóm sao lấp lánh vỡ băng (COLOR.a < 0.99 đánh dấu chế độ cluster trôi bay).
		VERTEX.xz *= mix(0.85, 1.75, progress);
		VERTEX.y += progress * (1.25 + COLOR.r * 1.95);
		VERTEX.xz += vec2(COLOR.g - 0.5, COLOR.b - 0.5) * progress * 1.45;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = intensity;

	if (effect == 0) {
		// Vòng ấn băng tuyết lục giác xoay & nén vào tâm nắm đấm lúc gồng kết tinh dao.
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float a1 = ang + TIME * 2.6 + seed;
		float a2 = ang - TIME * 1.9 - seed * 1.4;

		float outer_ring = line_mask(r - 0.88, 0.024) * smoothstep(-0.2, 0.45, sin(a1 * 6.0));
		float hex_a = star_poly(r, a1, 6.0, 0.66, 0.022);
		float hex_b = star_poly(r, a2 + PI / 6.0, 3.0, 0.46, 0.020);
		float hex_c = star_poly(r, a2, 3.0, 0.46, 0.020);
		float shrink_ring = line_mask(r - mix(0.92, 0.14, progress), 0.026);
		float spokes = line_mask(sin(a1 * 3.0), 0.055) * smoothstep(0.14, 0.24, r) * (1.0 - smoothstep(0.76, 0.88, r));
		float center_glow = (1.0 - smoothstep(0.0, 0.34, r)) * (0.45 + 0.55 * progress);

		float lines = max(max(outer_ring, shrink_ring * 1.15), max(hex_a, max(hex_b, max(hex_c, spokes * 0.72))));
		float env = smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.86, 1.0, progress));
		col = mix(deep_color.rgb, body_color.rgb, clamp(lines + center_glow, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(shrink_ring * 0.88 + hex_a * 0.55 + center_glow * 0.75, 0.0, 1.0));
		alpha = clamp(max(lines, center_glow * 0.55) * env, 0.0, 1.0);
		hdr = intensity * (0.95 + progress * 0.65);
	} else if (effect == 1) {
		// Sóng xung kích băng 2 tầng có 14 tia băng xuyên tâm sắc mảnh & mép băng rạn hữu cơ (không thành vòng trắng dày).
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float front = mix(0.14, 0.92, 1.0 - pow(1.0 - progress, 2.3));
		float n_w = fbm(vec2(ang * 4.5 + seed, r * 7.0 - TIME * 5.0));
		float break_mask = smoothstep(0.20, 0.72, n_w + 0.18);
		float crest = line_mask(r - front + (n_w - 0.5) * 0.065, 0.024) * mix(0.45, 1.0, break_mask);
		float inner = line_mask(r - front * 0.64, 0.016) * 0.62 * break_mask;
		float rays = pow(max(0.0, sin(ang * 14.0 + seed * 4.0 + n_w * 2.0)), 4.5)
			* smoothstep(0.08, 0.30, r) * (1.0 - smoothstep(front * 0.50, front + 0.03, r));
		float flash = (1.0 - smoothstep(0.0, 0.38, r)) * (1.0 - smoothstep(0.02, 0.32, progress));
		float env = 1.0 - smoothstep(0.24, 1.0, progress);

		col = mix(deep_color.rgb, body_color.rgb, clamp(inner + rays * 0.85 + crest, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(crest * 0.46 + flash * 0.80 + rays * 0.32, 0.0, 1.0));
		alpha = clamp(max(max(crest, inner), max(rays * 0.85, flash * 0.78)) * env, 0.0, 0.92);
		hdr = intensity * mix(0.75, 1.22, max(crest, flash));
	} else if (effect == 2) {
		// Wall Ice Splash bung bẹt áp sát tường đá/băng, tạt ra 2 bên + vọt lên cao bằng nhiễu FBM.
		float h = 1.0 - UV.y;
		float spread_x = mix(0.50, 1.0, sqrt(min(progress * 2.5, 1.0)));
		float x_n = abs(p.x) / max(0.08, spread_x);
		float n_coarse = value_noise(vec2(p.x * 4.2 + seed, h * 3.6 - TIME * 7.2));
		float n_fine = fbm(vec2(p.x * 9.0 + n_coarse * 1.5, h * 6.8 - TIME * 11.5));
		float turb = n_coarse * 0.55 + n_fine * 0.45;

		float impact_y = mix(0.28, 0.44, progress);
		float arch = 1.0 - pow(clamp(x_n, 0.0, 1.0), 1.55);
		float top_reach = impact_y + mix(0.26, 0.62, sqrt(progress)) * arch * (0.50 + 0.72 * turb);
		float bot_reach = max(0.03, impact_y - mix(0.24, 0.10, progress) * arch * (0.72 + 0.35 * n_coarse));
		float horiz = 1.0 - smoothstep(0.64, 1.0, x_n);
		float vert = smoothstep(bot_reach - 0.06, bot_reach + 0.05, h) * (1.0 - smoothstep(top_reach - 0.18, top_reach + 0.03, h));

		float wisp_field = turb + (1.0 - clamp(x_n, 0.0, 1.0)) * 0.28 + (1.0 - h) * 0.18;
		float erode = smoothstep(smoothstep(0.22, 0.96, progress) - 0.14, smoothstep(0.22, 0.96, progress) + 0.24, wisp_field);
		float hot_band = (1.0 - smoothstep(0.0, 0.48, x_n)) * (1.0 - smoothstep(0.02, 0.16, abs(h - impact_y)))
			* (1.0 - smoothstep(0.0, 0.46, progress));
		float fade_out = 1.0 - smoothstep(0.55, 1.0, progress);

		col = mix(deep_color.rgb, body_color.rgb, clamp(1.0 - h * 0.75 + turb * 0.3, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(hot_band * 0.82 + n_fine * 0.24, 0.0, 1.0));
		alpha = clamp(horiz * vert * erode * fade_out, 0.0, 0.94);
		hdr = intensity * mix(0.72, 1.32, hot_band);
	} else if (effect == 3) {
		// Tia sao băng 4 cánh sắc nét (đỉnh kết tinh vũ khí hoặc nhóm sao lấp lánh vỡ tinh thể).
		vec2 q = abs(p);
		float cross_arms = (1.0 - smoothstep(0.015, 0.11, q.x)) * (1.0 - smoothstep(0.16, 0.98, q.y))
			+ (1.0 - smoothstep(0.015, 0.11, q.y)) * (1.0 - smoothstep(0.16, 0.98, q.x));
		float diag = (1.0 - smoothstep(0.02, 0.16, abs(q.x - q.y))) * (1.0 - smoothstep(0.10, 0.55, length(q))) * 0.55;
		float center = 1.0 - smoothstep(0.05, 0.42, length(p));
		float twinkle = 0.68 + 0.32 * sin(TIME * 16.0 + v_col.r * 24.0 + seed);
		float pulse = sin(clamp(progress, 0.0, 1.0) * PI);

		col = mix(body_color.rgb, core_color.rgb, clamp(center + cross_arms * 0.5, 0.0, 1.0));
		alpha = clamp(max(max(cross_arms, diag), center) * twinkle * pulse, 0.0, 1.0);
		hdr = intensity * 1.35;
	} else if (effect == 4) {
		// effect 4: Dải khí lạnh chữ S tan biến mềm mại sau khi dao / gai băng nổ vỡ.
		float edge = abs(UV.y - 0.5) * 2.0;
		float tip = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.72, 1.0, UV.x));
		float pulse = 0.72 + 0.28 * sin(UV.x * 16.0 - TIME * 12.0 + v_col.r * 10.0 + seed);
		float env = smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.56, 1.0, progress));
		float core_stripe = 1.0 - smoothstep(0.06, 0.52, edge);

		col = mix(body_color.rgb, core_color.rgb, core_stripe);
		alpha = clamp(tip * pulse * env * (1.0 - smoothstep(0.24, 0.96, edge)), 0.0, 1.0);
		hdr = intensity * 1.15;
	} else if (effect == 5) {
		// effect 5: Vòng cảnh báo đáp đất xanh băng cỡ lớn với viền ấn tuyết xoay & vòng nạp đầy hướng ra mép.
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float a_cw = ang + TIME * 0.95 + seed;
		float a_ccw = ang - TIME * 0.65 - seed * 0.7;
		float frost_n = fbm(vec2(p.x * 4.0 + TIME * 0.45, p.y * 4.0 - TIME * 0.35));

		float outer_rim = line_mask(r - 0.94, 0.026);
		float outer_ticks = line_mask(r - 0.87, 0.014) * smoothstep(-0.15, 0.35, sin(a_cw * 12.0));
		float inner_hex = star_poly(r, a_ccw, 6.0, 0.68, 0.016) * 0.75;
		float spokes = line_mask(sin(a_ccw * 3.0), 0.032) * smoothstep(0.18, 0.28, r) * (1.0 - smoothstep(0.74, 0.86, r)) * 0.55;

		// Vòng sóng nạp đầy mở rộng từ tâm ra chạm viền ngoài khi progress -> 1.0 (báo đúng khoảnh khắc gấu giáng xuống).
		float fill_r = mix(0.06, 0.94, smoothstep(0.0, 1.0, progress));
		float fill_front = line_mask(r - fill_r, 0.030);
		float fill_disc = (1.0 - smoothstep(fill_r - 0.04, fill_r + 0.02, r)) * (0.18 + 0.26 * progress + 0.12 * frost_n);
		float base_tint = (1.0 - smoothstep(0.92, 0.98, r)) * (0.14 + 0.10 * frost_n);
		float pulse = 0.86 + 0.14 * sin(TIME * 10.0 + progress * 8.0);
		float fade_in = smoothstep(0.0, 0.14, progress);

		float lines = max(max(outer_rim * 1.15, fill_front * 1.25), max(outer_ticks * 0.85, max(inner_hex, spokes)));
		float body_mask = max(lines, max(fill_disc, base_tint));
		col = mix(deep_color.rgb, body_color.rgb, clamp(0.35 + lines * 0.65 + frost_n * 0.25, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(outer_rim * 0.55 + fill_front * 0.82 + inner_hex * 0.35, 0.0, 1.0));
		alpha = clamp(body_mask * pulse * fade_in, 0.0, 0.94);
		hdr = intensity * mix(0.88, 1.48, max(fill_front, outer_rim * progress));
	} else {
		// effect 6: Decal hố băng nứt xuyên tâm dưới chân đáp đất — lõi sâu xanh thẫm + 9 đường nứt ziczac + 2 vòng gãy đồng tâm + viền sương tuyết.
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float n_coarse = fbm(p * 3.8 + vec2(seed, -seed * 0.6));
		float n_fine = fbm(p * 11.5 - vec2(seed * 1.3, seed * 0.4));

		// 9 tia nứt chính ziczac tỏa mạnh từ tâm hố ra sát mép (độ rộng hẹp dần về ngọn).
		float jag = (n_coarse - 0.5) * 0.42 + (n_fine - 0.5) * 0.16;
		float rad_phase = abs(sin((ang + jag) * 4.5 + seed));
		float crack_w = mix(0.095, 0.022, smoothstep(0.08, 0.94, r));
		float radial_cracks = (1.0 - smoothstep(crack_w * 0.45, crack_w, rad_phase))
			* smoothstep(0.04, 0.12, r) * (1.0 - smoothstep(0.74, 0.96, r + (n_coarse - 0.5) * 0.16));

		// 5 nhánh nứt phụ nhỏ xen kẽ tầng giữa.
		float sub_phase = abs(sin((ang - jag * 1.25) * 7.5 + seed * 2.1));
		float sub_cracks = (1.0 - smoothstep(0.014, 0.048, sub_phase))
			* smoothstep(0.24, 0.40, r) * (1.0 - smoothstep(0.68, 0.88, r)) * 0.72;

		// 2 vòng rạn vỡ đồng tâm quanh miệng hố băng (r ~ 0.44 và r ~ 0.70).
		float ring_a = line_mask(r - 0.44 + (n_coarse - 0.5) * 0.09, 0.020) * smoothstep(0.28, 0.62, n_fine);
		float ring_b = line_mask(r - 0.70 + (n_fine - 0.5) * 0.08, 0.015) * smoothstep(0.32, 0.68, n_coarse) * 0.78;

		float all_cracks = clamp(max(max(radial_cracks, sub_cracks), max(ring_a, ring_b)), 0.0, 1.0);
		float crack_core = pow(all_cracks, 2.2);

		// Lõi hố băng bị đập vỡ tối thẫm ngay dưới chân + vành sương băng gồ ghề xung quanh.
		float bruise = (1.0 - smoothstep(0.18, 0.62, r + (n_coarse - 0.5) * 0.18)) * 0.74;
		float rime_band = smoothstep(0.30, 0.58, r) * (1.0 - smoothstep(0.72, 0.98, r)) * smoothstep(0.30, 0.76, n_coarse) * 0.42;

		// progress: 0 -> 0.08 bùng sáng rực, 0.08 -> 0.68 giữ rõ vết nứt, 0.68 -> 1.0 khép mờ tan tự nhiên.
		float flash_in = 1.0 - smoothstep(0.0, 0.22, progress);
		float fade_out = 1.0 - smoothstep(0.66, 1.0, progress);
		float crack_heat = 0.55 + 0.45 * flash_in + 0.12 * sin(TIME * 8.0 + r * 6.0);

		vec3 abyss = deep_color.rgb * 0.24;
		vec3 frost_rim = mix(deep_color.rgb, body_color.rgb, 0.55 + n_fine * 0.35);
		col = mix(abyss, frost_rim, clamp(rime_band * 1.45 + all_cracks * 0.75, 0.0, 1.0));
		col = mix(col, body_color.rgb * 1.25, clamp(all_cracks * crack_heat, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(crack_core * (0.68 + 0.32 * flash_in), 0.0, 1.0));

		float mask = max(max(bruise, rime_band), all_cracks * 0.96);
		alpha = clamp(mask * fade_out, 0.0, 0.95);
		hdr = intensity * mix(0.65, 1.65, clamp(crack_core + flash_in * 0.55, 0.0, 1.0));
	}

	alpha *= opacity;
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col * hdr;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
