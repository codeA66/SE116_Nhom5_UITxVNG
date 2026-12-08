shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 4 chế độ cho đòn song dao rạch vết nứt không gian chữ X (WebGL/Compatibility-safe, không dùng instance uniform):
// mode 0 = Cổng vết nứt chữ X huyền ảo (lõi vực vũ trụ băng tối sâu dưới ngưỡng bloom + tinh vân xoáy parallax 3 tầng + sao lấp lánh + viền plasma sắc);
// mode 1 = Vòng ấn rune băng mảnh sắc & luồng gió xoáy bao quanh lúc xoay 360 độ lấy đà;
// mode 2 = Lóe chéo 2 nhát rạch song dao hình chữ X đúng khoảnh khắc mở vết nứt;
// mode 3 = Đuôi sao chổi năng lượng thuôn nhọn kéo phía sau khi vết nứt lao tốc độ cao.
uniform int mode = 0;
uniform vec4 void_color : source_color = vec4(0.004, 0.010, 0.042, 1.0);
uniform vec4 nebula_indigo : source_color = vec4(0.055, 0.075, 0.34, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.34, 0.86, 1.0);
uniform vec4 body_color : source_color = vec4(0.14, 0.84, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform float open_progress : hint_range(0.0, 1.0) = 1.0;
uniform float fire_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float charge_level : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 6.0) = 1.55;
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
	v += 0.54 * value_noise(p);
	v += 0.28 * value_noise(p * 2.11 + vec2(11.3, 6.7));
	v += 0.18 * value_noise(p * 4.29 - vec2(5.2, 16.4));
	return v;
}

float star_layer(vec2 uv, float scale, float t_shift) {
	vec2 gv = fract(uv * scale) - 0.5;
	vec2 id = floor(uv * scale);
	float rnd = hash21(id + vec2(seed, 3.7));
	if (rnd < 0.68) {
		return 0.0;
	}
	vec2 jitter = vec2(hash21(id + 17.3) - 0.5, hash21(id + 31.9) - 0.5) * 0.58;
	float d = length(gv - jitter);
	float twinkle = 0.40 + 0.60 * sin(TIME * (2.8 + rnd * 5.6) + rnd * 40.0 + t_shift);
	float core = smoothstep(0.085, 0.0, d);
	float cross_glint = (1.0 - smoothstep(0.0, 0.022, abs(gv.x - jitter.x))) * smoothstep(0.15, 0.0, abs(gv.y - jitter.y))
		+ (1.0 - smoothstep(0.0, 0.022, abs(gv.y - jitter.y))) * smoothstep(0.15, 0.0, abs(gv.x - jitter.x));
	return (core + cross_glint * 0.42) * twinkle * smoothstep(0.68, 0.96, rnd);
}

// Khoảng cách có dấu tới một cánh chéo thuôn nhọn sắc nét của vết rạch chữ X (khe V giữa 4 cánh sâu rõ).
float x_arm_sdf(vec2 p, float arm_len, float base_half_w) {
	float ax = abs(p.x);
	float ay = abs(p.y);
	float along = clamp(ay / max(arm_len, 0.05), 0.0, 1.0);
	float w = base_half_w * pow(1.0 - along, 1.08) * (1.0 - 0.18 * sin(along * 3.14159));
	float dx = ax - w;
	float dy = ay - arm_len;
	return max(dx, dy);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec3 col = body_color.rgb;
	float alpha = 0.0;

	if (mode == 0) {
		// Dựng 2 cánh chữ X xoay ±45 độ có 4 mũi sắc nhọn và 4 hõm cắt sâu đặc trưng.
		const float S45 = 0.70710678;
		vec2 p_a = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		vec2 p_b = vec2(p.x * S45 + p.y * S45, -p.x * S45 + p.y * S45);

		float open_e = smoothstep(0.0, 1.0, open_progress);
		float arm_len = mix(0.24, 0.96, open_e);
		float arm_w = mix(0.06, 0.285, open_e) * (1.0 + charge_level * 0.08 + fire_pulse * 0.04);

		// Răng cưa năng lượng băng chạy dọc mép rách liên tục suốt 5 giây.
		float flow_spd = mix(2.2, 5.4, charge_level);
		float n_edge_a = (fbm(vec2(abs(p_a.y) * 5.8 - TIME * flow_spd + seed, sign(p_a.x) * 2.1 + p_a.x * 3.0)) - 0.5) * 0.092;
		float n_edge_b = (fbm(vec2(abs(p_b.y) * 5.8 - TIME * flow_spd - seed, sign(p_b.x) * 2.1 + p_b.x * 3.0)) - 0.5) * 0.092;
		float jag_fine = (value_noise(p * 16.0 + vec2(TIME * 2.6, -TIME * 2.3)) - 0.5) * 0.024;

		float d_a = x_arm_sdf(p_a, arm_len, arm_w) + n_edge_a + jag_fine;
		float d_b = x_arm_sdf(p_b, arm_len, arm_w) + n_edge_b + jag_fine;
		float d_x = min(d_a, d_b);

		// Tách rõ vùng lõi vũ trụ tối sâu (d_x < -0.025) khỏi dải viền plasma rách mảnh sắc (d_x ~ 0) để giữ chiều sâu huyền ảo!
		float inside = 1.0 - smoothstep(-0.022, 0.012, d_x);
		float rim_glow = exp(-pow(d_x / (0.030 + charge_level * 0.010), 2.0));
		float rim_razor = exp(-pow((d_x + 0.004) / 0.013, 2.0));
		float inner_rim_fade = smoothstep(-0.12, -0.018, d_x) * inside;
		float outer_wisps = (1.0 - smoothstep(0.0, 0.20 + charge_level * 0.08, max(d_x, 0.0)))
			* smoothstep(0.30, 0.85, fbm(p * 5.4 + vec2(0.0, -TIME * 3.2 + seed)));

		// Chiều sâu Parallax 3 tầng trong lõi vũ trụ băng (dịch theo góc nhìn camera).
		vec2 view_tan = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
		vec2 p_mid = p - view_tan * 0.28;
		vec2 p_deep = p - view_tan * 0.58;

		// Tinh vân xoáy băng sâu (giữ độ sáng lõi 0.02..0.55 dưới ngưỡng bloom để giữ trọn chiều sâu & tương phản!).
		float r_mid = length(p_mid);
		float ang_mid = atan(p_mid.y, p_mid.x);
		float swirl_spd = mix(1.3, 3.8, charge_level);
		float swirl_ang = ang_mid + r_mid * 4.4 - TIME * swirl_spd;
		vec2 swirl_uv = vec2(cos(swirl_ang), sin(swirl_ang)) * r_mid * 3.0;
		float neb_a = fbm(swirl_uv + vec2(seed, -TIME * 0.6));
		float neb_b = fbm(p_deep * 3.8 - vec2(TIME * 0.5, -TIME * 0.68) + seed * 1.7);
		float vortex_ribbons = smoothstep(0.42, 0.88, 0.5 + 0.5 * sin(ang_mid * 3.0 + r_mid * 8.2 - TIME * (swirl_spd * 1.7) + neb_a * 3.2));

		// Hai tầng sao thiên hà lấp lánh sắc nét nổi bật trên nền vực đêm lam thẫm.
		float stars_far = star_layer(p_deep + vec2(TIME * 0.05, -TIME * 0.03), 6.2, 0.0);
		float stars_near = star_layer(p_mid - vec2(TIME * 0.08, TIME * 0.06), 3.8, 2.1);
		float stars = clamp(stars_far * 0.75 + stars_near * 1.15, 0.0, 1.4);

		// Điểm sáng kỳ dị nhỏ gọn đúng tâm chữ X + vòng sóng giật mỗi phát bắn (chừa rộng vùng vực tối sâu xung quanh).
		float r_now = length(p);
		float pulse_ring = fire_pulse * exp(-pow((r_now - (1.0 - fire_pulse) * 0.78) / 0.060, 2.0)) * inside;
		float center_pin = exp(-r_now * (17.5 - charge_level * 5.0 - fire_pulse * 4.5));
		float center_cross = (exp(-abs(p.x) * 42.0) * exp(-abs(p.y) * 6.8) + exp(-abs(p.y) * 42.0) * exp(-abs(p.x) * 6.8))
			* (0.38 + fire_pulse * 0.85 + charge_level * 0.68);

		// Phối màu lõi vũ trụ sâu: nền đen-chàm sâu thẳm -> dải tinh vân lam-cyan uyển chuyển -> sao trắng -> tâm kỳ dị sắc.
		vec3 interior = void_color.rgb;
		interior += nebula_indigo.rgb * smoothstep(0.35, 0.86, neb_b) * (0.58 + charge_level * 0.24);
		interior += deep_color.rgb * (neb_a * 0.28 + vortex_ribbons * 0.34) * (0.62 + charge_level * 0.30);
		interior += body_color.rgb * (vortex_ribbons * neb_a * 0.36 + inner_rim_fade * 0.20 + pulse_ring * 0.85);
		interior += mix(body_color.rgb, core_color.rgb, 0.82) * stars * 0.96;
		interior += core_color.rgb * (center_pin * (1.10 + fire_pulse * 1.05 + charge_level * 0.85) + center_cross * 0.65);

		// Viền rách plasma sắc lạnh (chỉ mép rách vượt nhẹ ngưỡng bloom tạo hào quang đẹp quanh lõi tối).
		vec3 rim_col = mix(deep_color.rgb, body_color.rgb, clamp(rim_glow * 1.2, 0.0, 1.0)) * (1.05 + charge_level * 0.42);
		rim_col += core_color.rgb * rim_razor * (0.95 + charge_level * 0.55 + fire_pulse * 0.35);

		col = interior * inside;
		col += rim_col * rim_glow;
		col += mix(deep_color.rgb, body_color.rgb, 0.65) * outer_wisps * (0.58 + charge_level * 0.42) * (1.0 - inside);

		float edge_fade = 1.0 - smoothstep(0.92, 1.0, max(abs(p.x), abs(p.y)));
		alpha = clamp(max(inside * 0.97, max(rim_glow * 0.96, outer_wisps * 0.55)) * edge_fade * fade, 0.0, 0.98);
		// Chỉ nhân nhẹ intensity lên các vùng viền/tâm để lõi thiên hà luôn tối sâu rõ nét!
		float hdr_mask = clamp(rim_razor + center_pin + pulse_ring * 0.85, 0.0, 1.0);
		col *= mix(1.0, max(intensity, 1.0), hdr_mask);
	} else if (mode == 1) {
		// mode 1: Vòng ấn rune băng mảnh sắc & luồng gió xoáy trong suốt để nhìn rõ chữ X tối đang xoay ở tâm.
		float r = length(p);
		float ang = atan(p.y, p.x);
		float outer_ring = exp(-pow((r - 0.85) / 0.020, 2.0));
		float inner_ring = exp(-pow((r - 0.68) / 0.016, 2.0));

		// Hoa văn rune Bắc Âu thanh mảnh xoay đều giữa 2 vành tròn.
		float rune_zone = smoothstep(0.70, 0.72, r) * (1.0 - smoothstep(0.82, 0.84, r));
		float seg_idx = floor((ang + 3.14159) / 0.349);
		float seg_u = fract((ang + 3.14159) / 0.349 + TIME * 0.42);
		float rune_bar = (smoothstep(0.20, 0.25, seg_u) * (1.0 - smoothstep(0.30, 0.35, seg_u))
			+ smoothstep(0.58, 0.63, seg_u) * (1.0 - smoothstep(0.70, 0.75, seg_u)) * step(0.38, hash21(vec2(seg_idx, seed + 4.0))));
		float rune_glyphs = clamp(rune_bar, 0.0, 1.0) * rune_zone * 0.85;

		// Hai dải gió xoáy lạnh mảnh uốn quanh vành ngoài.
		float wind_arc_a = exp(-pow((r - 0.76 - 0.05 * sin(ang * 2.0 - TIME * 7.8)) / 0.026, 2.0))
			* smoothstep(0.28, 0.94, 0.5 + 0.5 * sin(ang * 3.0 - TIME * 11.0 + seed));
		float wind_arc_b = exp(-pow((r - 0.92) / 0.022, 2.0))
			* smoothstep(0.35, 0.95, 0.5 + 0.5 * sin(ang * 2.0 + TIME * 8.8));

		float m = clamp(outer_ring * 0.85 + inner_ring * 0.68 + rune_glyphs * 0.75 + wind_arc_a * 0.78 + wind_arc_b * 0.62, 0.0, 1.15);
		col = mix(deep_color.rgb, body_color.rgb, clamp(m, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(outer_ring * 0.52 + wind_arc_a * 0.48, 0.0, 0.85));
		col *= intensity * (0.72 + charge_level * 0.28);
		alpha = clamp(m * (1.0 - smoothstep(0.95, 1.0, r)) * fade * 0.86, 0.0, 0.88);
	} else if (mode == 2) {
		// mode 2: Lóe chéo 2 nhát rạch song dao sắc mảnh hình chữ X lúc mở cổng (không bị cục trắng lớn).
		const float S45 = 0.70710678;
		vec2 p_a = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		vec2 p_b = vec2(p.x * S45 + p.y * S45, -p.x * S45 + p.y * S45);
		float slash_a = exp(-abs(p_a.x) * 24.0) * (1.0 - smoothstep(0.45, 0.98, abs(p_a.y)));
		float slash_b = exp(-abs(p_b.x) * 24.0) * (1.0 - smoothstep(0.45, 0.98, abs(p_b.y)));
		float flare = exp(-length(p) * 6.5);
		float s = clamp(max(slash_a, slash_b) * 1.15 + flare * 0.75, 0.0, 1.3);
		col = mix(body_color.rgb, core_color.rgb, clamp(s * 0.80, 0.0, 1.0)) * intensity;
		alpha = clamp(s * fade, 0.0, 0.95);
	} else {
		// mode 3: Đuôi sao chổi năng lượng kéo dài phía sau vết nứt lúc phóng tốc độ cao (UV.y=0 mũi ôm vết nứt, UV.y=1 chóp đuôi nhọn).
		float h = clamp(UV.y, 0.0, 1.0);
		float flow = fbm(vec2(UV.x * 12.0 + seed, h * 4.6 - TIME * 16.0));
		float streaks = smoothstep(0.28, 0.88, 0.5 + 0.5 * sin(UV.x * 36.0 + flow * 3.2)) * 0.65 + flow * 0.35;
		float taper = smoothstep(0.0, 0.08, h) * (1.0 - smoothstep(0.14, 0.98, h));
		col = mix(deep_color.rgb, body_color.rgb, clamp((1.0 - h) * 0.75 + streaks * 0.4, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp((1.0 - h) * 0.55 * streaks, 0.0, 1.0)) * intensity;
		alpha = clamp((0.14 + streaks * 0.58) * taper * fade, 0.0, 0.82);
	}

	alpha = clamp(alpha, 0.0, 1.0);
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
