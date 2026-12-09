shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader đa tầng chuyên biệt cho đòn Phase 2 — Song Dao Lướt Chém Dấu X (Compatibility/WebGL-safe, không instance uniform).
// Bảng màu 70% Sapphire-Cyan + 30% Lam Cobalt & lõi Chàm sâu, khống chế HDR chống cháy trắng bệt.
// mode = 0: Lưỡi liềm After-Slash chữ X bất đối xứng (mép cắt ngoài trắng-cyan sắc lẹm, bụng cong khoét giọt băng stylized).
// mode = 1: Tầng sương băng đuổi sau + các sợi tia rạch mảnh song song (hairline micro-cuts & starlight sparks).
// mode = 2: Vỏ khí động lực xuyên không (Volumetric Cryo Slipstream Cone & dải gió xoắn bọc quanh thân gấu).
// mode = 3: Vòng phá âm băng nghiêng vuông góc hướng lao (Launch / Mid-Cross / Brake Sonic Mach Ring).
// mode = 4: Vệt trượt băng cào sàn hình V/X sát mặt đất (Ground Frost Wake).
// mode = 5: Lóe vết cắt chữ X tại giao điểm không gian (Mid-Cross Space-Shear Glint).
uniform int mode = 0;
uniform vec4 void_indigo : source_color = vec4(0.012, 0.035, 0.22, 1.0);
uniform vec4 deep_indigo : source_color = vec4(0.020, 0.09, 0.46, 1.0);
uniform vec4 cobalt_color : source_color = vec4(0.05, 0.30, 0.90, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.14, 0.84, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform float arc_head : hint_range(0.0, 1.25) = 1.0;
uniform float arc_tail : hint_range(-0.4, 1.25) = 0.0;
uniform float progress : hint_range(0.0, 1.2) = 0.5;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.32;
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
	v += 0.29 * vnoise(p * 2.13 + vec2(7.3, 4.1));
	v += 0.17 * vnoise(p * 4.27 - vec2(5.1, 11.9));
	return v;
}

float voronoi_droplet(vec2 p) {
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
		// === MODE 0: LƯỠI LIỀM AFTER-SLASH CHỮ X BẤT ĐỐI XỨNG (UV.x dọc đường lao, UV.y=0 bụng đuôi -> UV.y=1 mép cắt sắc) ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.x - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}

		float head_cut = 1.0 - smoothstep(0.94, 1.015, trail_u);
		float tail_cut = smoothstep(0.0, 0.24, trail_u);
		float ends_taper = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.95, 1.0, UV.x));
		float flow_t = TIME * 4.6 + seed;
		float wave_n = fbm(vec2(UV.x * 8.5 - flow_t * 0.72, UV.y * 3.8 + seed));

		// Mép trong lượn răng cưa mảnh dần về đuôi tạo dáng lưỡi liềm anime thay vì dải chữ nhật thẳng.
		float inner_start = mix(0.70, 0.10, pow(clamp(trail_u, 0.0, 1.0), 0.72)) + (wave_n - 0.5) * 0.16;
		float outer_end = 0.985 - (1.0 - trail_u) * 0.06;
		float band = smoothstep(inner_start - 0.035, inner_start + 0.045, UV.y)
			* (1.0 - smoothstep(outer_end - 0.028, outer_end + 0.012, UV.y));

		// Khoét lỗ giọt băng oval ở bụng trong để lộ nền tối phía sau và tạo nét vẽ tay sắc bén.
		vec2 drop_uv = vec2(UV.x * 13.0 - seed * 0.8, UV.y * 5.2 + sin(UV.x * 9.5 + seed) * 0.24);
		float cells = voronoi_droplet(drop_uv);
		float hole_zone = (1.0 - smoothstep(0.68, 0.85, UV.y)) * (1.0 - smoothstep(0.76, 0.95, trail_u));
		float hole_thresh = mix(0.39, 0.15, clamp(trail_u * 0.65 + UV.y * 0.35, 0.0, 1.0));
		float cel_cutout = mix(1.0, smoothstep(hole_thresh - 0.035, hole_thresh + 0.035, cells), hole_zone);

		// Dải sọc tốc độ sắc gọn + viền mực chàm sâu gần bụng + lưỡi dao cạo trắng-cyan dọc mép cắt ngoài.
		float streaks = smoothstep(0.40, 0.72, sin(UV.y * 26.0 + wave_n * 5.0 - UV.x * 18.0) * 0.5 + 0.5);
		float rim_razor = smoothstep(0.84, 0.945, UV.y) * (1.0 - smoothstep(0.96, 0.996, UV.y));
		float blade_tip = smoothstep(0.88, 0.985, trail_u) * smoothstep(inner_start + 0.08, 0.95, UV.y);
		float ink_spine = smoothstep(inner_start - 0.01, inner_start + 0.08, UV.y) * (1.0 - smoothstep(inner_start + 0.10, inner_start + 0.28, UV.y));
		float inner_glint = (1.0 - smoothstep(0.0, 0.032, abs(UV.y - (inner_start + 0.025)))) * smoothstep(0.22, 0.82, trail_u);

		float shape = band * cel_cutout * head_cut * tail_cut * ends_taper;
		float alpha = clamp(max(shape * 0.95, max(rim_razor * head_cut * tail_cut * ends_taper * 0.98, inner_glint * 0.72)) * fade, 0.0, 0.96);
		if (alpha < 0.02) {
			discard;
		}

		vec3 col = mix(void_indigo.rgb, deep_indigo.rgb, smoothstep(0.06, 0.36, UV.y));
		col = mix(col, cobalt_color.rgb, smoothstep(0.22, 0.64, UV.y + trail_u * 0.18) * (1.0 - ink_spine * 0.45));
		col = mix(col, cyan_color.rgb, smoothstep(0.48, 0.84, UV.y + streaks * 0.24 + trail_u * 0.12));
		float white_m = clamp(rim_razor * 0.94 + blade_tip * 0.72 + inner_glint * 0.36, 0.0, 1.0);
		col = mix(col, white_core.rgb, white_m);

		float hdr = intensity * mix(0.76, 1.46, clamp(rim_razor * 0.92 + blade_tip * 0.68, 0.0, 1.0));
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: TẦNG SƯƠNG BĂNG ĐUỔI SAU + CÁC SỢI TIA RẠCH MẢNH SONG SONG ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.x - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float head_cut = 1.0 - smoothstep(0.93, 1.01, trail_u);
		float tail_cut = smoothstep(0.0, 0.22, trail_u);
		float ends_taper = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.95, 1.0, UV.x));
		float wisp_n = fbm(vec2(UV.x * 11.0 - TIME * 5.2 + seed, UV.y * 5.4 - seed));

		float y_dist = abs(UV.y * 2.0 - 1.0);
		float env = 1.0 - smoothstep(0.25, 0.98, y_dist);
		float wisps = smoothstep(0.30, 0.78, wisp_n + (1.0 - y_dist) * 0.22);

		// 3 sợi tia rạch không gian mảnh sắc chạy song song tạo chiều sâu nhiều lớp.
		float line_a = exp(-pow((UV.y - 0.16 - (wisp_n - 0.5) * 0.06) / 0.022, 2.0));
		float line_b = exp(-pow((UV.y - 0.52 + (wisp_n - 0.5) * 0.05) / 0.018, 2.0)) * smoothstep(0.18, 0.85, trail_u);
		float line_c = exp(-pow((UV.y - 0.86 - (wisp_n - 0.5) * 0.05) / 0.024, 2.0));
		float hairlines = clamp(line_a * 0.78 + line_b * 0.65 + line_c * 0.92, 0.0, 1.0);

		float sparks = smoothstep(0.82, 0.95, vnoise(vec2(UV.x * 38.0 + seed, UV.y * 16.0 + TIME * 5.8))) * env;
		float alpha = clamp((env * wisps * 0.42 + hairlines * 0.76 + sparks * 0.82) * head_cut * tail_cut * ends_taper * fade, 0.0, 0.84);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(deep_indigo.rgb * 1.25, cobalt_color.rgb, clamp(env * 0.85 + wisps * 0.3, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(hairlines * 0.88 + wisps * 0.35, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(sparks * 0.92 + line_c * 0.58, 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.80, 1.32, clamp(hairlines * 0.6 + sparks * 0.7, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 2) {
		// === MODE 2: VỎ KHÍ ĐỘNG LỰC XUYÊN KHÔNG (UV.y=0 mũi nón dẫn đầu -> UV.y=1 đuôi gió tuôn về sau) ===
		float h = clamp(UV.y, 0.0, 1.0);
		float flow = fbm(vec2(UV.x * 10.0 + seed, h * 4.5 - TIME * 17.5));
		float spiral = 0.5 + 0.5 * sin(UV.x * 25.1327 + h * 9.5 - TIME * 19.0 + flow * 3.0);
		float wind_streaks = smoothstep(0.32, 0.84, spiral) * 0.68 + smoothstep(0.38, 0.82, flow) * 0.42;

		// Mép phá âm sáng sắc ở đầu mũi nón + các lưỡi gió băng kéo xé tơi về đuôi.
		float nose_ring = exp(-pow((h - 0.14) / 0.075, 2.0));
		float mid_ring = exp(-pow((h - 0.44) / 0.055, 2.0)) * 0.65;
		float nose_cut = smoothstep(0.0, 0.07, h);
		float tail_shred = 1.0 - smoothstep(0.36, 0.99, h + (flow - 0.5) * 0.28);
		float alpha = clamp((nose_ring * 0.94 + mid_ring * 0.68 + wind_streaks * 0.68) * nose_cut * tail_shred * fade, 0.0, 0.90);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(void_indigo.rgb, cobalt_color.rgb, clamp((1.0 - h) * 0.65 + flow * 0.35, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(wind_streaks * 0.78 + nose_ring * 0.88 + mid_ring * 0.65, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(nose_ring * 0.90 + mid_ring * 0.42 + smoothstep(0.76, 0.95, spiral) * (1.0 - h) * 0.52, 0.0, 0.98));
		ALBEDO = col * (intensity * mix(0.86, 1.46, clamp(nose_ring + mid_ring * 0.4, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 3) {
		// === MODE 3: VÒNG PHÁ ÂM BĂNG VUÔNG GÓC HƯỚNG LAO (Sonic Mach Ring) ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float n_ang = fbm(vec2(cos(ang) * 2.4 + seed, sin(ang) * 2.4 + TIME * 2.2));
		float outer_r = mix(0.30, 0.90, progress);
		float inner_r = mix(0.18, 0.72, progress);

		float ring_main = exp(-pow((r - outer_r - (n_ang - 0.5) * 0.045) / (0.048 * (1.0 - progress * 0.45)), 2.0));
		float ring_sub = exp(-pow((r - inner_r) / 0.026, 2.0)) * 0.72;
		float feather_rays = smoothstep(0.55, 0.92, 0.5 + 0.5 * sin(ang * 14.0 + seed * 3.0 + n_ang * 2.5))
			* smoothstep(inner_r - 0.04, outer_r, r) * (1.0 - smoothstep(outer_r, min(outer_r + 0.14, 1.0), r));

		float alpha = clamp((ring_main * 0.94 + ring_sub * 0.65 + feather_rays * 0.58) * (1.0 - smoothstep(0.92, 1.0, r)) * fade, 0.0, 0.92);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(cobalt_color.rgb, cyan_color.rgb, clamp(ring_main + feather_rays * 0.7, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(ring_main * 0.78 + feather_rays * 0.35, 0.0, 0.95));
		ALBEDO = col * (intensity * mix(0.90, 1.44, ring_main));
		ALPHA = alpha;
	} else if (mode == 4) {
		// === MODE 4: VỆT RẠCH BĂNG & SƯƠNG TRƯỢT HỮU CƠ TRÊN SÀN (tách hẳn kiểu sọc ngựa vằn) ===
		float span = max(arc_head - arc_tail, 0.02);
		float trail_u = (UV.y - arc_tail) / span;
		if (trail_u <= -0.02 || trail_u >= 1.03) {
			discard;
		}
		float x_s = UV.x * 2.0 - 1.0;
		float x_abs = abs(x_s);
		float head_cut = 1.0 - smoothstep(0.95, 1.01, trail_u);
		float tail_cut = smoothstep(0.0, 0.18, trail_u);
		float ends = smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y));

		float y_world = UV.y * max(lane_length * 0.42, 2.2);
		float n = fbm(vec2(x_s * 4.4 + seed, y_world * 1.45 - TIME * 1.2));
		// Hai vết cào băng sâu tối chéo nhẹ + khe vực tối ở giữa làm nổi bật hoàn toàn dải chém sáng phía trên.
		float cross_off = mix(0.32, -0.32, UV.y);
		float scar_a = exp(-pow((x_s - cross_off - (n - 0.5) * 0.12) / 0.12, 2.0));
		float scar_b = exp(-pow((x_s + cross_off + (n - 0.5) * 0.12) / 0.12, 2.0));
		float scars = max(scar_a, scar_b);
		float dark_gouge = (1.0 - smoothstep(0.0, 0.46, x_abs + (n - 0.5) * 0.16)) * 0.68;

		// Khe rạn tinh thể Voronoi mảnh sắc (tránh sọc ngang lặp đều) + vệt sương lạnh hất ngược 2 bên mép.
		float vor = voronoi_droplet(vec2(x_s * 5.2 + seed, y_world * 2.1 + x_abs * 1.2));
		float ice_cracks = (1.0 - smoothstep(0.03, 0.14, vor)) * (1.0 - smoothstep(0.24, 0.88, x_abs));
		float edge_wisps = smoothstep(0.26, 0.72, x_abs) * (1.0 - smoothstep(0.76, 0.98, x_abs)) * smoothstep(0.36, 0.80, n);
		float frost_sparkles = smoothstep(0.84, 0.96, vnoise(vec2(x_s * 24.0 + seed, y_world * 14.0))) * (1.0 - smoothstep(0.2, 0.92, x_abs));

		float alpha = clamp((dark_gouge + scars * 0.72 + ice_cracks * 0.76 + edge_wisps * 0.48 + frost_sparkles * 0.82) * head_cut * tail_cut * ends * fade, 0.0, 0.90);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(void_indigo.rgb * 0.65, deep_indigo.rgb, clamp(scars * 0.55 + edge_wisps * 0.6, 0.0, 1.0));
		col = mix(col, cobalt_color.rgb, clamp(edge_wisps * 0.85 + scars * 0.42, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(ice_cracks * 0.90 + scars * 0.35 + edge_wisps * 0.30, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(ice_cracks * 0.46 + frost_sparkles * 0.92, 0.0, 0.88));
		ALBEDO = col * (intensity * mix(0.72, 1.24, clamp(ice_cracks * 0.75 + frost_sparkles, 0.0, 1.0)));
		ALPHA = alpha;
	} else {
		// === MODE 5: LÓE VẾT CẮT CHỮ X TẠI GIAO ĐIỂM KHÔNG GIAN (Mid-Cross Space-Shear Glint) ===
		vec2 p = UV * 2.0 - 1.0;
		const float S45 = 0.70710678;
		vec2 pa = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		vec2 pb = vec2(p.x * S45 + p.y * S45, -p.x * S45 + p.y * S45);

		float spread = mix(0.35, 1.0, progress);
		float arm_a = exp(-abs(pa.x) * (18.0 + progress * 12.0)) * (1.0 - smoothstep(0.30 * spread, 0.98 * spread, abs(pa.y)));
		float arm_b = exp(-abs(pb.x) * (18.0 + progress * 12.0)) * (1.0 - smoothstep(0.30 * spread, 0.98 * spread, abs(pb.y)));
		float cross_x = max(arm_a, arm_b);
		float pinch = exp(-length(p) * (6.2 + progress * 4.0));
		float void_ring = exp(-pow((length(p) - mix(0.10, 0.44, progress)) / 0.045, 2.0)) * 0.65;

		float alpha = clamp((cross_x * 0.98 + pinch * 0.82 + void_ring * 0.65) * fade, 0.0, 0.96);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(cobalt_color.rgb, cyan_color.rgb, clamp(cross_x + void_ring, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(cross_x * 0.72 + pinch * 0.92, 0.0, 0.98));
		ALBEDO = col * (intensity * mix(1.0, 1.50, clamp(pinch + cross_x * 0.5, 0.0, 1.0)));
		ALPHA = alpha;
	}
}
