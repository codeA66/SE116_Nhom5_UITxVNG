shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 3 chế độ cho chuỗi biến hình Phase 2 của Frostguard Jarl (WebGL/Compatibility-safe, không dùng instance uniform):
// mode 0 = Quả cầu áp suất sóng âm & băng bùng nở từ ngực gấu (lõi trong suốt giữ rõ dáng gấu, viền Fresnel có 3 gợn sóng âm sắc lẹm);
// mode 1 = Vành sóng âm băng đa tầng tỏa ngang uy lực (3 vòng đỉnh sóng âm đồng tâm + tia vận tốc xuyên tâm);
// mode 2 = Vòng xoáy hội tụ năng lượng lạnh dưới chân trong pha tụ lực trước khoảnh khắc chớp nổ 2.50s.
uniform int mode = 0;
uniform vec4 deep_color : source_color = vec4(0.03, 0.34, 0.92, 1.0);
uniform vec4 body_color : source_color = vec4(0.18, 0.86, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.96, 0.99, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 6.0) = 2.1;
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
	v += 0.56 * value_noise(p);
	v += 0.28 * value_noise(p * 2.13 + vec2(11.7, 5.9));
	v += 0.16 * value_noise(p * 4.27 - vec2(4.8, 17.3));
	return v;
}

float ring_band(float r, float center_r, float width) {
	return exp(-pow((r - center_r) / max(width, 0.004), 2.0));
}

void fragment() {
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = intensity;

	if (mode == 0) {
		// mode 0: Quả cầu áp suất sóng âm (Fresnel biên sắc, tâm trong suốt để luôn nhìn rõ Jarl giáp băng bên trong).
		float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float fresnel = pow(1.0 - ndotv, 2.2);
		float edge_rim = pow(1.0 - ndotv, 4.6);

		// 3 gợn sóng áp suất âm thanh dao động chạy dọc vỏ cầu khi bùng nở.
		float sonic_ripples = pow(0.5 + 0.5 * sin(fresnel * 24.0 - progress * 16.0 - TIME * 12.0), 3.0) * fresnel;
		float n_shell = fbm(vec2(UV.x * 10.0 + seed, UV.y * 6.0 - progress * 4.5));
		float frost_arcs = smoothstep(0.45, 0.90, n_shell) * fresnel * 0.65;

		float env = smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.28, 1.0, progress));
		float shell = clamp(edge_rim * 1.25 + sonic_ripples * 0.72 + frost_arcs * 0.55, 0.0, 1.4);

		col = mix(deep_color.rgb, body_color.rgb, clamp(fresnel * 1.2 + frost_arcs, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(edge_rim * 0.85 + sonic_ripples * 0.45, 0.0, 1.0));
		alpha = clamp(shell * env * fade * 0.78, 0.0, 0.86);
		hdr = intensity * (1.05 + (1.0 - progress) * 0.65);
	} else if (mode == 1) {
		// mode 1: Sóng âm băng 3 tầng đồng tâm uy lực (mặt sóng đầu sắc gắt + 2 sóng âm dội phía sau + tia xung lực).
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float ease_p = 1.0 - pow(1.0 - progress, 2.6);
		float front_r = mix(0.08, 0.95, ease_p);

		float n_w = fbm(vec2(ang * 5.0 + seed, r * 8.0 - TIME * 6.5));
		float wobble = (n_w - 0.5) * 0.028 * (1.0 - ease_p * 0.45);

		// 3 vòng đỉnh sóng âm kế tiếp nhau tạo cảm giác áp suất không khí nén và dội ra cực mạnh!
		float lead_wave = ring_band(r + wobble, front_r, 0.026);
		float mid_wave = ring_band(r + wobble * 0.7, front_r * 0.83, 0.018) * 0.78;
		float trail_wave = ring_band(r, front_r * 0.68, 0.014) * 0.48;

		// Tia vận tốc xung lực bắn xuyên tâm ngay sau mặt sóng đầu.
		float radial_streaks = pow(max(0.0, sin(ang * 24.0 + seed * 5.0 + n_w * 2.2)), 5.0)
			* smoothstep(front_r * 0.48, front_r * 0.88, r) * (1.0 - smoothstep(front_r - 0.01, front_r + 0.03, r));
		// Vùng sương nén mỏng giữa 2 vòng sóng đầu.
		float pressure_band = smoothstep(front_r * 0.72, front_r * 0.94, r) * (1.0 - smoothstep(front_r, front_r + 0.035, r)) * 0.28;

		float env = smoothstep(0.0, 0.04, progress) * (1.0 - smoothstep(0.24, 1.0, progress));
		float mask = clamp(lead_wave * 1.25 + mid_wave + trail_wave + radial_streaks * 0.72 + pressure_band, 0.0, 1.45);

		col = mix(deep_color.rgb, body_color.rgb, clamp(mask * 0.9, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(lead_wave * 0.92 + mid_wave * 0.45 + radial_streaks * 0.45, 0.0, 1.0));
		alpha = clamp(mask * env * fade, 0.0, 0.96);
		hdr = intensity * (1.0 + lead_wave * 0.75);
	} else {
		// mode 2: Vòng xoáy hội tụ khí lạnh kéo giật vào chân & ngực gấu trong pha tụ lực trước 2.50s.
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float swirl = ang + r * 4.2 - TIME * (4.0 + progress * 8.0);
		float spiral = smoothstep(0.32, 0.92, 0.5 + 0.5 * sin(swirl * 6.0 + seed));

		// Các vòng nén co rút dần từ r=0.95 về r=0.12 báo hiệu lực nổ sắp bung ra!
		float shrink_a = ring_band(r, fract(1.0 - TIME * (0.9 + progress * 1.6)), 0.032);
		float shrink_b = ring_band(r, fract(1.5 - TIME * (0.9 + progress * 1.6)), 0.026) * 0.72;
		float outer_seal = ring_band(r, mix(0.90, 0.32, pow(progress, 2.2)), 0.028);
		float core_glow = exp(-r * (4.5 - progress * 2.0)) * (0.35 + progress * 0.75);

		float m = clamp((spiral * 0.42 + shrink_a * 0.85 + shrink_b + outer_seal * 1.1 + core_glow) * (1.0 - smoothstep(0.88, 1.0, r)), 0.0, 1.35);
		col = mix(deep_color.rgb, body_color.rgb, clamp(m, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(outer_seal * 0.75 + core_glow * 0.70, 0.0, 1.0));
		alpha = clamp(m * smoothstep(0.0, 0.12, progress) * fade * 0.88, 0.0, 0.94);
		hdr = intensity * (0.75 + progress * 0.95);
	}

	alpha = clamp(alpha, 0.0, 1.0);
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col * hdr;
	ALPHA = alpha;
}
