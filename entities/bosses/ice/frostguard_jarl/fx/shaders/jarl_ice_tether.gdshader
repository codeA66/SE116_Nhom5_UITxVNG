shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader hiện đại – sạch sắc cho chiêu 1H_stab (WebGL-safe, không instance uniform):
// mode 0 = Dây năng lượng kéo dao (từ dao UV.y=0 chảy mạnh về tay gấu UV.y=1);
// mode 1 = Vỏ nón xé gió băng + dải trail tốc độ cao bám theo dao bay;
// mode 2 = Vệt băng sàn clean hiện đại (báo tuyến & vệt rạn gọn theo đường kéo về của dao).
uniform int mode = 0;
uniform vec4 deep_color : source_color = vec4(0.02, 0.24, 0.72, 1.0);
uniform vec4 body_color : source_color = vec4(0.16, 0.78, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.94, 0.99, 1.0, 1.0);
uniform float span_length : hint_range(0.5, 60.0) = 12.0;
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float close_progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 6.0) = 1.85;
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

float line_mask(float d, float w) {
	return 1.0 - smoothstep(w, w + max(fwidth(d), 0.002), abs(d));
}

void fragment() {
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = intensity;

	if (mode == 0) {
		// Dây năng lượng băng kéo căng từ dao (UV.y=0) hút về tay gấu (UV.y=1).
		float ex = abs(UV.x - 0.5) * 2.0;
		float world_y = UV.y * max(span_length, 1.0);
		float end_fade = smoothstep(0.0, 0.06, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y));

		float core_beam = 1.0 - smoothstep(0.04, 0.24 + progress * 0.14, ex);
		// Sóng lực kéo chạy nhanh ngược từ dao về phía tay gấu.
		float flow_phase = world_y * 0.85 - TIME * (9.5 + progress * 9.0) + seed;
		float pulse_wave = pow(0.5 + 0.5 * sin(flow_phase * TAU * 0.5), 3.0);
		float strand_a = line_mask((UV.x - 0.5) * 2.0 - sin(world_y * 2.2 - TIME * 14.0) * 0.42, 0.085);
		float strand_b = line_mask((UV.x - 0.5) * 2.0 + sin(world_y * 2.2 - TIME * 14.0 + 1.5) * 0.42, 0.075);
		float strands = max(strand_a, strand_b * 0.82) * (0.55 + 0.45 * progress);

		float glow_halo = (1.0 - smoothstep(0.0, 0.92, ex)) * (0.28 + 0.45 * progress);
		col = mix(deep_color.rgb, body_color.rgb, clamp(glow_halo + strands, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(core_beam * (0.82 + pulse_wave * 0.45) + strands * 0.45, 0.0, 1.0));
		alpha = clamp(max(core_beam * (0.78 + pulse_wave * 0.22), max(strands * 0.9, glow_halo)) * end_fade * (0.45 + 0.55 * progress), 0.0, 0.98);
		hdr = intensity * (0.95 + progress * 0.95 + pulse_wave * 0.45);
	} else if (mode == 1) {
		// Nón xé gió & dải trail băng tốc độ cao ôm theo mũi dao (UV.y = 1 mũi nhọn, UV.y = 0 đuôi tan).
		float tip_fade = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		float n_streak = value_noise(vec2(UV.x * 10.0 + seed, UV.y * 5.5 + TIME * 16.0));
		float razor_lines = smoothstep(0.42, 0.88, 0.5 + 0.5 * sin(UV.x * TAU * 4.0 + n_streak * 2.4));
		float nose_hot = smoothstep(0.62, 0.96, UV.y);
		float wake_erode = smoothstep(0.18, 0.82, n_streak + UV.y * 0.52);

		col = mix(deep_color.rgb, body_color.rgb, clamp(UV.y * 0.85 + razor_lines * 0.35, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(nose_hot * 0.92 + razor_lines * 0.45, 0.0, 1.0));
		alpha = clamp(tip_fade * wake_erode * (0.45 + 0.55 * max(razor_lines, nose_hot)), 0.0, 0.94);
		hdr = intensity * mix(0.85, 1.55, nose_hot);
	} else {
		// mode 2: Vệt băng sàn clean hiện đại chạy theo đường kéo dao về (báo tuyến chevron sắc + rãnh băng sâu gọn).
		float ex = abs(UV.x - 0.5) * 2.0;
		float world_y = UV.y * max(span_length, 1.0);
		float end_fade = smoothstep(0.0, 0.55, world_y) * smoothstep(0.0, 0.75, max(span_length - world_y, 0.0));
		float half_w = max(0.04, (0.86 - close_progress * 0.90) * mix(0.35, 1.0, end_fade));

		float facet = (value_noise(vec2(world_y * 0.9 + seed, sign(UV.x - 0.5) * 3.0)) - 0.5) * 0.12;
		float d_edge = ex + facet;
		float lane = 1.0 - smoothstep(half_w - 0.04, half_w + 0.02, d_edge);
		float side_rail = line_mask(d_edge - half_w + 0.02, 0.032) * end_fade;

		// Mũi tên chevron năng lượng băng chĩa mũi nhọn (+ex) và trôi xuôi từ dao về phía tay gấu.
		float chev_coord = world_y * 0.42 + ex * 0.36 - TIME * 3.6;
		float chev = line_mask(fract(chev_coord) - 0.5, 0.065) * (1.0 - smoothstep(0.55, 0.88, ex)) * lane;
		float center_cut = line_mask((UV.x - 0.5) * 2.0, 0.024) * lane;

		vec3 bg = mix(vec3(0.008, 0.028, 0.095), deep_color.rgb, clamp(progress * 0.45 + (1.0 - ex) * 0.25, 0.0, 1.0));
		col = mix(bg, body_color.rgb, clamp(chev * 0.78 + center_cut * 0.65, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(side_rail * 0.85 + chev * 0.55 * progress, 0.0, 1.0));

		float close_fade = 1.0 - smoothstep(0.62, 1.0, close_progress);
		alpha = max(lane * (0.42 + 0.42 * progress), max(side_rail * 0.92, chev * 0.85)) * end_fade * close_fade;
		hdr = intensity * (0.85 + 0.55 * progress);
	}

	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col * hdr;
	ALPHA = clamp(alpha, 0.0, 0.98);
}
