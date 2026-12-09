shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader Pháp Trận Bắc Âu 3 Tầng Cực Lớn & Ấn Mục Tiêu Đơn Điểm cho Đại Kiếm Trời Giáng (Compatibility/WebGL-safe).
// tier_mode = 0: Tầng ngoài (vòng cổ tự kép + 8 nan Vegvisir Bắc Âu + vạch rune xung quanh).
// tier_mode = 1: Tầng giữa (ngôi sao 8 cánh lồng ghép xoay ngược chiều + lưới tinh thể kim cương).
// tier_mode = 2: Tầng lõi cổng không gian (vực sao sâu + xoáy năng lượng nơi mũi Đại Kiếm trồi xuống).
// tier_mode = 3: Ấn mục tiêu đơn điểm dưới mặt đất báo chuẩn bán kính seal_sword_impact_radius.
uniform int tier_mode = 0;
uniform vec4 void_color : source_color = vec4(0.006, 0.016, 0.068, 1.0);
uniform vec4 deep_cobalt : source_color = vec4(0.04, 0.28, 0.92, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.20, 0.88, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.95, 0.995, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.2) = 1.0;
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.35;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float square_sdf(vec2 p, float half_s) {
	vec2 d = abs(p) - vec2(half_s);
	return max(d.x, d.y);
}

void fragment() {
	if (fade <= 0.005) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.01) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float n = vnoise(p * 6.5 + vec2(seed, TIME * 1.4));
	float alive = (dissolve <= 0.005) ? 1.0 : smoothstep(dissolve - 0.12, dissolve + 0.08, n * 0.72 + (1.0 - r * 0.45) * 0.45);
	if (alive <= 0.02) {
		discard;
	}
	float reveal = smoothstep(0.0, 0.12, progress - r * 0.85);
	if (reveal <= 0.01) {
		discard;
	}

	if (tier_mode == 0) {
		// Tầng ngoài: 2 vòng đồng tâm lớn + dải cổ tự rune + 8 nan Vegvisir vươn chéo.
		float r_out = exp(-pow((r - 0.93) / 0.022, 2.0));
		float r_mid = exp(-pow((r - 0.80) / 0.018, 2.0));
		float r_in = exp(-pow((r - 0.58) / 0.015, 2.0));

		// Dải vạch cổ tự Bắc Âu nằm gọn giữa r_mid và r_out.
		float rune_band = smoothstep(0.81, 0.835, r) * (1.0 - smoothstep(0.90, 0.925, r));
		float glyph_ticks = smoothstep(0.42, 0.88, abs(sin(ang * 16.0)))
			* smoothstep(0.32, 0.82, 0.5 + 0.5 * sin(ang * 32.0 + r * 28.0 + seed));
		float runes = rune_band * glyph_ticks * 0.92;

		// 8 nan sao Bắc Âu có đầu ngạnh tinh thể.
		float spoke_ang = abs(sin(ang * 4.0));
		float spokes = exp(-pow((spoke_ang * r) / 0.016, 2.0)) * smoothstep(0.26, 0.34, r) * (1.0 - smoothstep(0.90, 0.96, r));
		float tips = exp(-pow((r - 0.93) / 0.042, 2.0)) * pow(max(cos(ang * 4.0) * cos(ang * 4.0), sin(ang * 4.0) * sin(ang * 4.0)), 14.0);

		float glow_halo = exp(-pow((r - 0.86) / 0.11, 2.0)) * 0.34;
		float shape = clamp(r_out * 0.98 + r_mid * 0.86 + r_in * 0.68 + runes + spokes * 0.82 + tips * 0.90 + glow_halo, 0.0, 1.0);
		float alpha = shape * reveal * alive * fade * (1.0 - smoothstep(0.96, 1.01, r));
		if (alpha < 0.018) {
			discard;
		}
		vec3 col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(r_out + r_mid * 0.8 + runes * 0.85 + spokes * 0.75, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp((r_out * 0.72 + tips * 0.88 + spokes * 0.45) * (0.65 + charge * 0.45), 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.88, 1.42, clamp(charge * 0.55 + r_out * 0.5, 0.0, 1.0)));
		ALPHA = clamp(alpha, 0.0, 0.94);
	} else if (tier_mode == 1) {
		// Tầng giữa: Ngôi sao 8 cánh lồng 2 hình vuông xoay 45° + vòng tinh thể sáng sắc.
		const float S45 = 0.70710678;
		vec2 p45 = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		float sq1 = exp(-pow(abs(square_sdf(p, 0.56)) / 0.020, 2.0));
		float sq2 = exp(-pow(abs(square_sdf(p45, 0.56)) / 0.020, 2.0));
		float ring_a = exp(-pow((r - 0.78) / 0.018, 2.0));
		float ring_b = exp(-pow((r - 0.42) / 0.016, 2.0));
		float inner_fill = (1.0 - smoothstep(0.0, 0.76, r)) * 0.16;

		float shape = clamp(max(sq1, sq2) * 0.96 + ring_a * 0.88 + ring_b * 0.78 + inner_fill, 0.0, 1.0);
		float alpha = shape * reveal * alive * fade * (1.0 - smoothstep(0.94, 1.01, r));
		if (alpha < 0.018) {
			discard;
		}
		float crisp = max(max(sq1, sq2), ring_a);
		vec3 col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(crisp * 0.92 + ring_b * 0.65, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(crisp * (0.55 + charge * 0.42), 0.0, 0.95));
		ALBEDO = col * (intensity * mix(0.85, 1.38, clamp(crisp * 0.5 + charge * 0.5, 0.0, 1.0)));
		ALPHA = clamp(alpha, 0.0, 0.92);
	} else if (tier_mode == 2) {
		// Tầng lõi cổng không gian nơi Đại Kiếm từ từ lộ mũi trồi xuống.
		float sw_ang = ang + r * 5.2 - TIME * (3.2 + charge * 4.0);
		float spiral = smoothstep(0.32, 0.88, 0.5 + 0.5 * sin(sw_ang * 4.0 + n * 3.0));
		float core_void = 1.0 - smoothstep(0.18, 0.72, r);
		float portal_lip = exp(-pow((r - 0.72) / 0.048, 2.0));
		float rim_razor = exp(-pow((r - 0.72) / 0.016, 2.0));

		float alpha = clamp((core_void * 0.86 + portal_lip * 0.94 + spiral * (1.0 - smoothstep(0.35, 0.94, r)) * 0.55) * reveal * alive * fade, 0.0, 0.96);
		if (alpha < 0.018) {
			discard;
		}
		vec3 col = mix(void_color.rgb, deep_cobalt.rgb, clamp(spiral * 0.75 + portal_lip * 0.45, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(portal_lip * 0.95 + spiral * 0.40, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(rim_razor * (0.78 + charge * 0.25), 0.0, 0.98));
		ALBEDO = col * (intensity * mix(0.95, 1.48, clamp(portal_lip * 0.6 + charge * 0.4, 0.0, 1.0)));
		ALPHA = alpha;
	} else {
		// tier_mode == 3: Ấn mục tiêu đơn điểm trên mặt sàn báo chuẩn bán kính cắm Đại Kiếm.
		float outer_r = exp(-pow((r - 0.94) / 0.026, 2.0));
		float shrink_r = mix(0.92, 0.14, clamp(charge, 0.0, 1.0));
		float lock_ring = exp(-pow((r - shrink_r) / 0.024, 2.0));
		float cross_a = exp(-pow(abs(p.x) / 0.018, 2.0)) * (1.0 - smoothstep(0.68, 0.94, abs(p.y)));
		float cross_b = exp(-pow(abs(p.y) / 0.018, 2.0)) * (1.0 - smoothstep(0.68, 0.94, abs(p.x)));
		float basin = (1.0 - smoothstep(0.0, 0.94, r)) * mix(0.20, 0.44, charge);
		float bullseye = exp(-r * r * (10.0 + charge * 12.0)) * (0.45 + charge * 0.55);

		float shape = clamp(outer_r * 0.95 + lock_ring * 0.92 + max(cross_a, cross_b) * 0.65 + basin + bullseye * 0.85, 0.0, 1.0);
		float alpha = shape * reveal * alive * fade * (1.0 - smoothstep(0.97, 1.01, r));
		if (alpha < 0.018) {
			discard;
		}
		vec3 col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(outer_r + lock_ring + bullseye * 0.75, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp((lock_ring * 0.75 + bullseye * 0.85 + outer_r * 0.35) * (0.55 + charge * 0.45), 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.88, 1.46, clamp(charge * 0.65 + lock_ring * 0.4, 0.0, 1.0)));
		ALPHA = clamp(alpha, 0.0, 0.92);
	}
}
