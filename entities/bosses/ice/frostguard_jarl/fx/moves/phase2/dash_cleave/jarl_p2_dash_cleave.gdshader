shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader đa tầng chuyên biệt cho đòn Phase 2 — 2H Lướt Bổ Rìu (trọng lượng nặng, cày băng, khác hẳn Song Dao X).
// Compatibility/WebGL-safe (không instance uniform).
// mode = 0: Đường cảnh báo làn lướt bổ rìu nặng trên sàn (chỉ phóng ra sau khi gấu giơ rìu xong).
// mode = 1: Tầng lõi Quạt Chém Bổ Rìu 3D cong bất đối xứng (mép lưỡi bổ dày sắc + khoét tinh thể băng góc cạnh + vân nứt sáng).
// mode = 2: Tầng sương áp suất đuổi sau & tia gió cắt đứng (Pressure-Veil).
// mode = 3: Đôi cánh sóng gió cày băng hình chữ V sát sàn hất tung 2 bên (Twin Ground Plow Wings).
// mode = 4: Rãnh cào băng vực tối + mạng rạn Voronoi hữu cơ trên mặt sàn (Glacial Ground Gouge Scar).
// mode = 5: Vòng xung kích & miệng hố băng gai (Heavy Launch / Slam Crater Shock Ring).
uniform int mode = 0;
uniform vec4 void_indigo : source_color = vec4(0.008, 0.025, 0.16, 1.0);
uniform vec4 deep_indigo : source_color = vec4(0.020, 0.09, 0.44, 1.0);
uniform vec4 cobalt_color : source_color = vec4(0.05, 0.28, 0.90, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.14, 0.84, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.25) = 0.5;
uniform float lock_progress : hint_range(0.0, 1.0) = 0.0;
uniform float arc_head : hint_range(0.0, 1.25) = 1.0;
uniform float arc_tail : hint_range(-0.4, 1.25) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.34;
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

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.54 * vnoise(p);
	v += 0.29 * vnoise(p * 2.13 + vec2(8.1, 4.7));
	v += 0.17 * vnoise(p * 4.29 - vec2(4.3, 12.5));
	return v;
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
		// === MODE 0: ĐƯỜNG CẢNH BÁO LÀN BỔ RÌU NẶNG (UV.x ngang bề rộng, UV.y dọc chiều lao) ===
		float x_abs = abs(UV.x * 2.0 - 1.0);
		float y_u = UV.y;
		float reveal = 1.0 - smoothstep(progress - 0.06, progress + 0.04, y_u);
		if (reveal <= 0.005) {
			discard;
		}
		float end_fade = smoothstep(0.0, 0.05, y_u) * (1.0 - smoothstep(0.93, 1.0, y_u));
		float n = fbm(vec2(UV.x * 5.0 + seed, y_u * max(lane_length * 0.45, 2.2) - TIME * 2.4));

		float body_fill = (1.0 - smoothstep(0.74, 0.98, x_abs)) * (0.36 + 0.10 * n);
		// Thanh viền băng sắc hai bên + rãnh trục bổ nặng ở giữa.
		float side_rails = smoothstep(0.80, 0.90, x_abs) * (1.0 - smoothstep(0.94, 1.0, x_abs));
		float center_spine = exp(-pow(x_abs / (0.095 - lock_progress * 0.025), 2.0));
		float chev_coord = y_u * max(lane_length * 0.40, 2.0) - TIME * (3.8 + lock_progress * 4.8) + x_abs * 0.85;
		float cf = fract(chev_coord);
		float chevron = smoothstep(0.0, 0.12, cf) * (1.0 - smoothstep(0.24, 0.42, cf)) * (1.0 - smoothstep(0.74, 0.92, x_abs));

		float pulse = 0.86 + 0.14 * sin(TIME * (9.5 + lock_progress * 18.0));
		float alpha = clamp((body_fill + side_rails * 0.95 + center_spine * 0.62 + chevron * 0.72) * reveal * end_fade * fade, 0.0, 0.92);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(void_indigo.rgb, deep_indigo.rgb, clamp(body_fill * 1.5, 0.0, 1.0));
		col = mix(col, cobalt_color.rgb, clamp(body_fill + chevron * 0.5 + center_spine * 0.4, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(chevron * 0.85 + side_rails * 0.82 + center_spine * 0.72, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(side_rails * (0.48 + lock_progress * 0.46) + center_spine * lock_progress * 0.65 + lock_progress * chevron * 0.50, 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.84, 1.40, clamp(side_rails + lock_progress * 0.65, 0.0, 1.0)) * pulse);
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: QUẠT CHÉM BỔ RÌU 3D BẤT ĐỐI XỨNG (UV.x dọc đường bổ, UV.y=0 sống trong tối -> UV.y=1 lưỡi bổ sắc trắng-cyan) ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.x - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float head_cut = 1.0 - smoothstep(0.94, 1.015, trail_u);
		float tail_cut = smoothstep(0.0, 0.22, trail_u);
		float ends_taper = smoothstep(0.0, 0.045, UV.x) * (1.0 - smoothstep(0.955, 1.0, UV.x));
		float flow_t = TIME * 4.2 + seed;
		float wave_n = fbm(vec2(UV.x * 7.5 - flow_t * 0.65, UV.y * 3.6 + seed));

		// Mép trong dày uy lực ở đầu lưỡi rìu, vuốt xé răng cưa tinh thể về đuôi.
		float inner_start = mix(0.68, 0.08, pow(clamp(trail_u, 0.0, 1.0), 0.66)) + (wave_n - 0.5) * 0.18;
		// Mép lưỡi cắt ngoài có răng băng nhẹ (heavy axe fangs) tạo nét bổ cuồng bạo!
		float fang_jag = (vnoise(vec2(UV.x * 22.0 + seed, 1.7)) - 0.5) * 0.045;
		float outer_end = 0.985 + fang_jag - (1.0 - trail_u) * 0.05;
		float band = smoothstep(inner_start - 0.04, inner_start + 0.05, UV.y)
			* (1.0 - smoothstep(outer_end - 0.032, outer_end + 0.014, UV.y));

		// Khoét lỗ tinh thể góc cạnh (heavy glacial shatter cutouts) trong bụng quạt chém.
		vec2 cell_uv = vec2(UV.x * 10.5 - seed * 0.6, UV.y * 4.4 + (wave_n - 0.5) * 0.5);
		float cells = voronoi_cell(cell_uv);
		float hole_zone = (1.0 - smoothstep(0.64, 0.82, UV.y)) * (1.0 - smoothstep(0.72, 0.94, trail_u));
		float hole_thresh = mix(0.38, 0.14, clamp(trail_u * 0.62 + UV.y * 0.38, 0.0, 1.0));
		float cel_cutout = mix(1.0, smoothstep(hole_thresh - 0.03, hole_thresh + 0.03, cells), hole_zone);

		// Dải vân rạn băng phát sáng + sọc xung lực bổ xuống + mép lưỡi rìu trắng dày sắc!
		float shock_streaks = smoothstep(0.36, 0.72, sin(UV.y * 22.0 + wave_n * 5.2 - UV.x * 16.0) * 0.5 + 0.5);
		float crack_vein = (1.0 - smoothstep(0.02, 0.11, cells)) * smoothstep(0.28, 0.84, UV.y) * smoothstep(0.25, 0.90, trail_u);
		float rim_blade = smoothstep(0.80, 0.935, UV.y) * (1.0 - smoothstep(0.955, 0.998, UV.y));
		float chop_front = smoothstep(0.86, 0.985, trail_u) * smoothstep(inner_start + 0.05, 0.96, UV.y);
		float ink_shadow = smoothstep(inner_start - 0.02, inner_start + 0.12, UV.y) * (1.0 - smoothstep(inner_start + 0.14, inner_start + 0.34, UV.y));

		float shape = band * cel_cutout * head_cut * tail_cut * ends_taper;
		float alpha = clamp(max(shape * 0.96, rim_blade * head_cut * tail_cut * ends_taper * 0.98) * fade, 0.0, 0.97);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(void_indigo.rgb, deep_indigo.rgb, smoothstep(0.05, 0.34, UV.y));
		col = mix(col, cobalt_color.rgb, smoothstep(0.22, 0.64, UV.y + trail_u * 0.18) * (1.0 - ink_shadow * 0.48));
		col = mix(col, cyan_color.rgb, smoothstep(0.46, 0.82, UV.y + shock_streaks * 0.22 + crack_vein * 0.45));
		float white_m = clamp(rim_blade * 0.94 + chop_front * 0.78 + crack_vein * 0.55, 0.0, 1.0);
		col = mix(col, white_core.rgb, white_m);
		ALBEDO = col * (intensity * mix(0.76, 1.48, clamp(rim_blade * 0.92 + chop_front * 0.72, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 2) {
		// === MODE 2: TẦNG SƯƠNG ÁP SUẤT ĐUỔI SAU + TIA GIÓ BỔ ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.x - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float head_cut = 1.0 - smoothstep(0.93, 1.01, trail_u);
		float tail_cut = smoothstep(0.0, 0.22, trail_u);
		float ends_taper = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.95, 1.0, UV.x));
		float wisp_n = fbm(vec2(UV.x * 9.5 - TIME * 4.8 + seed, UV.y * 4.6 - seed));
		float y_dist = abs(UV.y * 2.0 - 1.0);
		float env = 1.0 - smoothstep(0.22, 0.98, y_dist);
		float wisps = smoothstep(0.28, 0.78, wisp_n + (1.0 - y_dist) * 0.24);
		float gust_a = exp(-pow((UV.y - 0.22 - (wisp_n - 0.5) * 0.08) / 0.028, 2.0));
		float gust_b = exp(-pow((UV.y - 0.78 + (wisp_n - 0.5) * 0.08) / 0.032, 2.0));
		float gusts = clamp(gust_a * 0.75 + gust_b * 0.90, 0.0, 1.0);
		float sparks = smoothstep(0.81, 0.95, vnoise(vec2(UV.x * 34.0 + seed, UV.y * 14.0 + TIME * 5.2))) * env;

		float alpha = clamp((env * wisps * 0.46 + gusts * 0.72 + sparks * 0.84) * head_cut * tail_cut * ends_taper * fade, 0.0, 0.84);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(deep_indigo.rgb * 1.2, cobalt_color.rgb, clamp(env * 0.85 + wisps * 0.3, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(gusts * 0.86 + wisps * 0.4, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(sparks * 0.92 + gust_b * 0.52, 0.0, 0.95));
		ALBEDO = col * (intensity * mix(0.80, 1.32, clamp(gusts * 0.6 + sparks * 0.7, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 3) {
		// === MODE 3: ĐÔI CÁNH SÓNG GIÓ CÀY BĂNG SÁT SÀN HẤT TUNG 2 BÊN (UV.x dọc đường lao, UV.y=0 chân sàn -> UV.y=1 đỉnh sóng bọt băng) ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.x - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float head_cut = 1.0 - smoothstep(0.95, 1.01, trail_u);
		float tail_cut = smoothstep(0.0, 0.20, trail_u);
		float ends = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.95, 1.0, UV.x));

		float flow = fbm(vec2(UV.x * 8.5 - TIME * 6.5 + seed, UV.y * 3.8 + seed));
		float crest_h = mix(0.45, 0.96, pow(clamp(trail_u, 0.0, 1.0), 0.55)) - (flow - 0.5) * 0.24;
		float wave_body = smoothstep(0.02, 0.16, UV.y) * (1.0 - smoothstep(crest_h - 0.18, crest_h + 0.04, UV.y));
		float foam_lip = exp(-pow((UV.y - crest_h + 0.06) / 0.075, 2.0)) * smoothstep(0.10, 0.92, trail_u);
		float snow_streaks = smoothstep(0.34, 0.84, 0.5 + 0.5 * sin(UV.x * 26.0 - UV.y * 12.0 - TIME * 14.0 + flow * 3.2)) * wave_body;
		float spray_dots = smoothstep(0.80, 0.94, vnoise(vec2(UV.x * 32.0 + seed, UV.y * 16.0 - TIME * 6.0))) * smoothstep(0.35, 0.98, UV.y);

		float alpha = clamp((wave_body * (0.48 + snow_streaks * 0.34) + foam_lip * 0.90 + spray_dots * 0.78) * head_cut * tail_cut * ends * fade, 0.0, 0.90);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(void_indigo.rgb, deep_indigo.rgb, smoothstep(0.0, 0.32, UV.y));
		col = mix(col, cobalt_color.rgb, smoothstep(0.18, 0.62, UV.y + flow * 0.25));
		col = mix(col, cyan_color.rgb, clamp(snow_streaks * 0.75 + foam_lip * 0.85, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(foam_lip * 0.88 + spray_dots * 0.92, 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.78, 1.38, clamp(foam_lip + spray_dots * 0.6, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 4) {
		// === MODE 4: RÃNH CÀO BĂNG VỰC TỐI + MẠNG RẠN VORONOI HỮU CƠ TRÊN MẶT SÀN ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.y - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float x_s = UV.x * 2.0 - 1.0;
		float x_abs = abs(x_s);
		float head_cut = 1.0 - smoothstep(0.95, 1.01, trail_u);
		float tail_cut = smoothstep(0.0, 0.16, trail_u);
		float ends = smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y));

		float y_w = UV.y * max(lane_length * 0.45, 2.4);
		float n = fbm(vec2(x_s * 4.2 + seed, y_w * 1.4));
		float center_jagged = abs(x_s + (n - 0.5) * 0.16);
		// Rãnh cày băng tối sâu ngay chính giữa hành lang (tiền đề cho rãnh Chém Trời Giáng!).
		float abyss_trench = 1.0 - smoothstep(0.10, 0.34, center_jagged);
		float trench_lips = exp(-pow((center_jagged - 0.26) / 0.075, 2.0));
		float vor = voronoi_cell(vec2(x_s * 5.0 + seed, y_w * 2.2 + x_abs * 1.1));
		float cracks = (1.0 - smoothstep(0.02, 0.14, vor)) * (1.0 - smoothstep(0.28, 0.92, x_abs));
		float frost_dust = smoothstep(0.36, 0.80, n) * (1.0 - smoothstep(0.32, 0.96, x_abs)) * 0.46;
		float sparkles = smoothstep(0.84, 0.96, vnoise(vec2(x_s * 24.0 + seed, y_w * 14.0))) * (1.0 - smoothstep(0.22, 0.92, x_abs));

		float alpha = clamp((abyss_trench * 0.88 + trench_lips * 0.92 + cracks * 0.78 + frost_dust + sparkles * 0.84) * head_cut * tail_cut * ends * fade, 0.0, 0.94);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(void_indigo.rgb * 0.45, deep_indigo.rgb, clamp(frost_dust + cracks * 0.4, 0.0, 1.0));
		col = mix(col, cobalt_color.rgb, clamp(frost_dust * 0.95 + trench_lips * 0.45, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(trench_lips * 0.92 + cracks * 0.88, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(trench_lips * 0.62 + cracks * 0.42 + sparkles * 0.92, 0.0, 0.94));
		col = mix(col, void_indigo.rgb * 0.30, abyss_trench * (1.0 - trench_lips * 0.85));
		ALBEDO = col * (intensity * mix(0.76, 1.34, clamp(trench_lips * 0.85 + sparkles, 0.0, 1.0)));
		ALPHA = alpha;
	} else {
		// === MODE 5: VÒNG SÓNG NẶNG & MIỆNG HỐ BĂNG GAI (Launch Shock / Impact Crater Burst) ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float n_ang = fbm(vec2(cos(ang) * 2.8 + seed, sin(ang) * 2.8 + TIME * 2.0));
		float outer_r = mix(0.24, 0.90, progress);
		float inner_r = mix(0.12, 0.68, progress);

		// Vòng sóng có gai băng góc cạnh (ice crown spikes) đậm chất vũ khí hạng nặng!
		float crown = pow(0.5 + 0.5 * sin(ang * 10.0 + seed * 2.5), 2.0) * 0.11;
		float ring_main = exp(-pow((r - (outer_r + crown * (1.0 - progress * 0.35))) / (0.055 * (1.0 - progress * 0.42)), 2.0));
		float ring_inner = exp(-pow((r - inner_r) / 0.032, 2.0)) * 0.72;
		float jagged_rays = smoothstep(0.52, 0.90, 0.5 + 0.5 * sin(ang * 12.0 + n_ang * 3.0 + seed))
			* smoothstep(inner_r - 0.06, outer_r + 0.02, r) * (1.0 - smoothstep(outer_r + 0.02, min(outer_r + 0.18, 1.0), r));

		float alpha = clamp((ring_main * 0.95 + ring_inner * 0.68 + jagged_rays * 0.64) * (1.0 - smoothstep(0.92, 1.0, r)) * fade, 0.0, 0.94);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, clamp(ring_inner + jagged_rays * 0.5, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(ring_main + jagged_rays * 0.85, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(ring_main * 0.82 + jagged_rays * 0.40, 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.88, 1.48, ring_main));
		ALPHA = alpha;
	}
}
