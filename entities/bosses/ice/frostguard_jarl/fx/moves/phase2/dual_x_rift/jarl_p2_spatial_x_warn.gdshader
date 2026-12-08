shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader Cảnh Báo Dòng Chảy Không Gian & Vụ Nổ Chém Chữ X Cực Đại Trực Tiếp (Phase 2 — Compatibility/WebGL-safe).
// mode = 0: Vùng trũng xoáy không gian trên mặt sàn + làn sương tinh vân-băng hữu cơ viền chu vi rip_radius (phương án 2.A).
// mode = 1: Các dải dòng chảy không gian 3D uốn lượn xoắn hút tụ vào tâm vị trí Player.
// mode = 2: 2 khe rạn chiều không gian chữ X hữu cơ (lộ vực tinh vân tối + viền khúc xạ cyan-trắng bén lạnh).
// mode = 3: Lưỡi chém không gian chữ X cực đại lúc bùng nổ (layer_role=0 lõi vực vũ trụ + mép plasma, layer_role=1 sương xé gió).
// mode = 4: Vết rạch chữ X vực tối khắc sâu trên mặt sàn + mạng rạn Voronoi phát sáng & khép dần ở pha dư âm.
// mode = 5: Vòng sóng chấn động gai băng không gian đa tầng lúc bùng nổ.
uniform int mode = 0;
uniform float layer_role = 0.0;
uniform vec4 void_color : source_color = vec4(0.004, 0.010, 0.048, 1.0);
uniform vec4 nebula_indigo : source_color = vec4(0.06, 0.09, 0.42, 1.0);
uniform vec4 deep_cobalt : source_color = vec4(0.04, 0.30, 0.90, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.15, 0.86, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform float lock_progress : hint_range(0.0, 1.0) = 0.0;
uniform float progress : hint_range(0.0, 1.2) = 0.5;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.36;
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
	v += 0.28 * vnoise(p * 2.12 + vec2(10.7, 5.9));
	v += 0.18 * vnoise(p * 4.31 - vec2(4.8, 15.1));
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

float star_flecks(vec2 uv, float scale) {
	vec2 gv = fract(uv * scale) - 0.5;
	vec2 id = floor(uv * scale);
	float rnd = hash21(id + vec2(seed, 5.1));
	if (rnd < 0.70) {
		return 0.0;
	}
	vec2 jit = vec2(hash21(id + 13.7) - 0.5, hash21(id + 27.3) - 0.5) * 0.56;
	float d = length(gv - jit);
	float tw = 0.45 + 0.55 * sin(TIME * (3.6 + rnd * 6.0) + rnd * 32.0);
	return smoothstep(0.10, 0.0, d) * tw * smoothstep(0.70, 0.96, rnd);
}

float crease_arm_sdf(vec2 p, float arm_len, float half_w) {
	float ax = abs(p.x);
	float ay = abs(p.y);
	float along = clamp(ay / max(arm_len, 0.05), 0.0, 1.0);
	float w = half_w * pow(1.0 - along, 1.25);
	return max(ax - w, ay - arm_len);
}

void fragment() {
	if (fade <= 0.005) {
		discard;
	}

	if (mode == 0) {
		// === MODE 0: VÙNG TRŨNG XOÁY KHÔNG GIAN DƯỚI SÀN + VIỀN SƯƠNG TINH VÂN HỮU CƠ ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.02) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float swirl_spd = mix(1.8, 5.6, lock_progress);
		float swirl_twist = mix(3.4, 5.8, lock_progress);
		float sw_ang = ang + r * swirl_twist - TIME * swirl_spd;
		vec2 sw_uv = vec2(cos(sw_ang), sin(sw_ang)) * (r * 2.6 + 0.25);
		float neb = fbm(sw_uv + vec2(seed, -TIME * 0.9));
		float neb2 = fbm(p * 3.6 - vec2(TIME * 0.65, -TIME * 0.55) + seed * 1.4);

		float spiral_streams = smoothstep(0.36, 0.88, 0.5 + 0.5 * sin(ang * 4.0 + r * 9.5 - TIME * (swirl_spd * 1.65) + neb * 3.4));
		float inward_wave = smoothstep(0.30, 0.86, 0.5 + 0.5 * sin(r * 13.0 + TIME * (5.2 + lock_progress * 9.0) - neb2 * 2.8));

		float rim_warp = (neb - 0.5) * 0.065 + 0.022 * sin(ang * 3.0 - TIME * (2.8 + lock_progress * 4.5));
		float rim_target = mix(0.89, 0.85, lock_progress);
		float organic_rim = exp(-pow((r - (rim_target + rim_warp)) / 0.048, 2.0));
		float rim_wisps = exp(-pow((r - (rim_target - 0.06 - rim_warp * 0.7)) / 0.075, 2.0)) * smoothstep(0.28, 0.82, neb2);

		float basin = (1.0 - smoothstep(0.0, 0.88, r));
		float well_core = exp(-r * r * (3.8 + lock_progress * 2.8));
		const float S45 = 0.70710678;
		vec2 pa = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		vec2 pb = vec2(p.x * S45 + p.y * S45, -p.x * S45 + p.y * S45);
		float warp_x = (neb - 0.5) * 0.07;
		float stress_a = exp(-abs(pa.x + warp_x) * mix(14.0, 22.0, lock_progress)) * (1.0 - smoothstep(0.50, 0.88, abs(pa.y)));
		float stress_b = exp(-abs(pb.x - warp_x) * mix(14.0, 22.0, lock_progress)) * (1.0 - smoothstep(0.50, 0.88, abs(pb.y)));
		float floor_stress = max(stress_a, stress_b) * mix(0.34, 0.88, lock_progress);

		float stars = star_flecks(sw_uv * 0.45, 5.2) * basin;
		float edge_fade = 1.0 - smoothstep(0.92, 1.01, r);

		float alpha = clamp((well_core * 0.86 + basin * (spiral_streams * 0.44 + inward_wave * 0.22) + organic_rim * (0.68 + lock_progress * 0.24) + rim_wisps * 0.48 + floor_stress * 0.78) * edge_fade * fade, 0.0, 0.94);
		if (alpha < 0.015) {
			discard;
		}

		vec3 col = mix(void_color.rgb, nebula_indigo.rgb, clamp(neb2 * 0.72 + rim_wisps * 0.36, 0.0, 1.0));
		col = mix(col, deep_cobalt.rgb, clamp(spiral_streams * 0.62 + rim_wisps * 0.58 + floor_stress * 0.40, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(organic_rim * 0.84 + floor_stress * 0.86 + inward_wave * spiral_streams * 0.45, 0.0, 1.0));
		col += mix(cyan_color.rgb, white_core.rgb, 0.85) * stars * 1.15;
		col = mix(col, white_core.rgb, clamp(floor_stress * (0.35 + lock_progress * 0.52) + organic_rim * lock_progress * 0.35, 0.0, 0.92));
		col = mix(col, void_color.rgb, well_core * (0.76 - lock_progress * 0.16) * (1.0 - floor_stress * 0.85));

		float hdr = intensity * mix(0.84, 1.38, clamp(floor_stress + organic_rim * lock_progress * 0.5, 0.0, 1.0));
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: DẢI DÒNG CHẢY KHÔNG GIAN 3D UỐN LƯỢN XOẮN TỤ VÀO TÂM ===
		float u = clamp(UV.x, 0.0, 1.0);
		float y_abs = abs(UV.y * 2.0 - 1.0);
		float flow_spd = mix(2.4, 6.2, lock_progress);
		float n = fbm(vec2(u * 4.8 - TIME * flow_spd + seed, UV.y * 2.6 + seed * 0.7));

		float ribbon_w = mix(0.92, 0.34, pow(u, 0.85)) * (0.78 + 0.22 * sin(u * 9.0 - TIME * flow_spd * 1.4 + seed));
		float body = 1.0 - smoothstep(ribbon_w * 0.38, ribbon_w, y_abs + (n - 0.5) * 0.22);
		float core_filament = exp(-pow((UV.y - 0.5 + (n - 0.5) * 0.14) / (0.14 * ribbon_w + 0.03), 2.0));
		float pulse_packet = smoothstep(0.22, 0.92, 0.5 + 0.5 * sin(u * 12.0 - TIME * (flow_spd * 2.2) + seed * 2.0));
		float ends = smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.92, 1.0, u));
		float motes = smoothstep(0.82, 0.95, vnoise(vec2(u * 26.0 - TIME * flow_spd * 1.8, UV.y * 10.0 + seed))) * body;

		float alpha = clamp((body * (0.34 + pulse_packet * 0.32) + core_filament * (0.58 + lock_progress * 0.28) + motes * 0.78) * ends * fade, 0.0, 0.90);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(nebula_indigo.rgb, deep_cobalt.rgb, clamp(body * 0.8 + u * 0.35, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(core_filament * 0.85 + pulse_packet * 0.45 + u * 0.3, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(core_filament * (0.38 + lock_progress * 0.48) * smoothstep(0.35, 1.0, u) + motes * 0.85, 0.0, 0.95));
		ALBEDO = col * (intensity * mix(0.82, 1.38, clamp(core_filament * 0.7 + lock_progress * 0.4, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 2) {
		// === MODE 2: 2 KHE RẠN CHIỀU KHÔNG GIAN CHỮ X HỮU CƠ TRÊN KHÔNG ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.02) {
			discard;
		}
		const float S45 = 0.70710678;
		vec2 pa = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		vec2 pb = vec2(p.x * S45 + p.y * S45, -p.x * S45 + p.y * S45);

		float arm_len = mix(0.46, 0.94, smoothstep(0.0, 1.0, progress * 0.55 + lock_progress * 0.55));
		float arm_w = mix(0.028, 0.088, lock_progress);
		float spd = mix(2.2, 6.0, lock_progress);

		float jag_a = (fbm(vec2(abs(pa.y) * 6.5 - TIME * spd + seed, pa.x * 3.0 + 1.3)) - 0.5) * 0.075;
		float jag_b = (fbm(vec2(abs(pb.y) * 6.5 - TIME * spd - seed, pb.x * 3.0 - 2.1)) - 0.5) * 0.075;
		float fine = (vnoise(p * 18.0 + vec2(TIME * 3.0, -TIME * 2.6)) - 0.5) * 0.018;

		float d_a = crease_arm_sdf(pa, arm_len, arm_w) + jag_a + fine;
		float d_b = crease_arm_sdf(pb, arm_len, arm_w) + jag_b + fine;
		float d_x = min(d_a, d_b);

		float inside = 1.0 - smoothstep(-0.012, 0.008, d_x);
		float rim_glow = exp(-pow(d_x / (0.024 + lock_progress * 0.012), 2.0));
		float rim_razor = exp(-pow((d_x + 0.003) / 0.010, 2.0));
		float halo_wisps = (1.0 - smoothstep(0.0, 0.24, max(d_x, 0.0)))
			* smoothstep(0.34, 0.84, fbm(p * 5.8 - vec2(0.0, TIME * 3.8 + seed)));

		float singularity = exp(-r * mix(13.0, 7.5, lock_progress)) * (0.45 + lock_progress * 0.95);
		float implode_ring = lock_progress * exp(-pow((r - mix(0.68, 0.08, lock_progress)) / 0.036, 2.0)) * 0.78;

		float stars = star_flecks(p + vec2(TIME * 0.08, -TIME * 0.06), 6.0) * inside;
		float edge_fade = 1.0 - smoothstep(0.92, 1.01, r);

		float alpha = clamp(max(inside * 0.96, max(rim_glow * 0.95, max(halo_wisps * 0.52, max(singularity * 0.85, implode_ring)))) * edge_fade * fade, 0.0, 0.98);
		if (alpha < 0.015) {
			discard;
		}

		vec3 interior = void_color.rgb + nebula_indigo.rgb * 0.45 + white_core.rgb * stars * 1.1;
		vec3 rim_col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(rim_glow * 1.25, 0.0, 1.0)) * (1.05 + lock_progress * 0.40);
		rim_col += white_core.rgb * rim_razor * (0.88 + lock_progress * 0.52);

		vec3 col = interior * inside + rim_col * rim_glow;
		col += mix(deep_cobalt.rgb, cyan_color.rgb, 0.65) * halo_wisps * 0.55 * (1.0 - inside);
		col += mix(cyan_color.rgb, white_core.rgb, 0.72) * (singularity + implode_ring * 0.85);

		float hdr_m = clamp(rim_razor + singularity * 0.8 + implode_ring * 0.5, 0.0, 1.0);
		col *= mix(1.0, max(intensity, 1.0), hdr_m);
		ALBEDO = col;
		ALPHA = alpha;
	} else if (mode == 3) {
		// === MODE 3: LƯỠI CHÉM KHÔNG GIAN CHỮ X CỰC ĐẠI LÚC BÙNG NỔ (UV.x dọc đường chém [0..1], UV.y ngang bề rộng) ===
		float u = clamp(UV.x, 0.0, 1.0);
		// Quét rạch cực nhanh từ đầu -> cuối cánh chữ X trong những khung hình đầu!
		float reveal = 1.0 - smoothstep(progress - 0.08, progress + 0.04, u);
		if (reveal <= 0.005) {
			discard;
		}
		float y_abs = abs(UV.y * 2.0 - 1.0);
		float n = fbm(vec2(u * 10.5 - TIME * 4.2 + seed, UV.y * 5.2 + seed));
		float vor = voronoi_cell(vec2(u * 11.0 + seed, UV.y * 4.8));
		float erode = 1.0 - smoothstep(max(dissolve - 0.14, -0.05), dissolve + 0.08, vor * 0.85 + n * 0.35);
		float alive = (dissolve <= 0.005) ? 1.0 : (1.0 - erode);
		if (alive <= 0.02) {
			discard;
		}

		// Dáng lưỡi liềm phình rộng mạnh ở giữa giao điểm và vót nhọn sắc ở 2 đầu cánh X!
		float arch = pow(sin(u * 3.14159), 0.72);
		float ends = smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.95, 1.0, u));

		if (layer_role < 0.5) {
			// Tầng lõi: vết rạch vực vũ trụ sâu thẳm mở toạc giữa đường chém + 2 mép plasma trắng-cyan dao cạo!
			float half_w = arch * mix(0.84, 0.38, dissolve * 0.7);
			float d_void = y_abs - half_w * 0.44 + (n - 0.5) * 0.12;
			float void_split = (1.0 - smoothstep(-0.04, 0.03, d_void)) * ends;
			float lip_dist = abs(y_abs - half_w * 0.44 + (n - 0.5) * 0.09);
			float plasma_lips = exp(-pow(lip_dist / 0.12, 2.0)) * ends;
			float razor_edge = exp(-pow(lip_dist / 0.045, 2.0)) * ends;
			float outer_band = (1.0 - smoothstep(half_w * 0.55, half_w * 1.04, y_abs + (n - 0.5) * 0.14)) * ends;
			float cutout = mix(1.0, smoothstep(0.22, 0.34, vor), smoothstep(half_w * 0.48, half_w * 0.90, y_abs));
			float stars = star_flecks(vec2(u * 2.2, UV.y * 1.6) + vec2(TIME * 0.06, -TIME * 0.05), 5.6) * void_split;

			float alpha = clamp(max(void_split * 0.96, max(plasma_lips * 0.98, outer_band * cutout * 0.78)) * reveal * alive * fade, 0.0, 0.98);
			if (alpha < 0.02) {
				discard;
			}
			vec3 void_col = void_color.rgb + nebula_indigo.rgb * smoothstep(0.32, 0.85, n) * 0.65 + white_core.rgb * stars * 1.25;
			vec3 body_col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(plasma_lips * 1.1 + outer_band * 0.5, 0.0, 1.0));
			vec3 col = mix(body_col * outer_band * cutout, void_col, void_split);
			col += mix(cyan_color.rgb, white_core.rgb, clamp(razor_edge * 0.92, 0.0, 0.98)) * plasma_lips * 1.25;
			float hdr = mix(1.0, intensity * 1.38, clamp(razor_edge + plasma_lips * 0.5, 0.0, 1.0));
			ALBEDO = col * hdr;
			ALPHA = alpha;
		} else {
			// Tầng ngoài: dải sương xé không gian rộng + tia rạch mảnh song song & sao lóe đuổi quanh đường chém X!
			float half_w2 = arch * 0.96;
			float env = (1.0 - smoothstep(0.18, half_w2, y_abs)) * ends;
			float wisps = smoothstep(0.28, 0.78, n + (1.0 - y_abs) * 0.22);
			float hairline_a = exp(-pow((y_abs - half_w2 * 0.68) / 0.032, 2.0)) * ends;
			float sparks = smoothstep(0.82, 0.95, vnoise(vec2(u * 38.0 + seed, UV.y * 16.0 + TIME * 6.0))) * env;
			float alpha2 = clamp((env * wisps * 0.52 + hairline_a * 0.82 + sparks * 0.86) * reveal * alive * fade, 0.0, 0.86);
			if (alpha2 < 0.015) {
				discard;
			}
			vec3 col2 = mix(nebula_indigo.rgb * 1.3, deep_cobalt.rgb, clamp(env + wisps * 0.35, 0.0, 1.0));
			col2 = mix(col2, cyan_color.rgb, clamp(hairline_a * 0.90 + wisps * 0.42, 0.0, 1.0));
			col2 = mix(col2, white_core.rgb, clamp(sparks * 0.92 + hairline_a * 0.45, 0.0, 0.96));
			ALBEDO = col2 * (intensity * 0.92);
			ALPHA = alpha2;
		}
	} else if (mode == 4) {
		// === MODE 4: VẾT RẠCH CHỮ X VỰC TỐI KHẮC SÂU TRÊN MẶT SÀN + MẠNG RẠN VORONOI ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.02) {
			discard;
		}
		const float S45 = 0.70710678;
		vec2 pa = vec2(p.x * S45 - p.y * S45, p.x * S45 + p.y * S45);
		vec2 pb = vec2(p.x * S45 + p.y * S45, -p.x * S45 + p.y * S45);

		float n = fbm(p * 4.8 + vec2(seed, -seed * 0.5));
		float vor = voronoi_cell(p * 6.5 + vec2(seed));
		float erode = 1.0 - smoothstep(max(dissolve - 0.16, -0.05), dissolve + 0.08, vor * 0.82 + n * 0.38);
		float alive = (dissolve <= 0.005) ? 1.0 : (1.0 - erode);
		if (alive <= 0.02) {
			discard;
		}

		float arm_len = mix(0.32, 0.96, clamp(progress, 0.0, 1.0));
		float arm_w = mix(0.16, 0.08, dissolve);
		float jag_a = (n - 0.5) * 0.075;
		float jag_b = (fbm(p * 5.2 - vec2(seed)) - 0.5) * 0.075;
		float d_a = crease_arm_sdf(pa, arm_len, arm_w) + jag_a;
		float d_b = crease_arm_sdf(pb, arm_len, arm_w) + jag_b;
		float d_x = min(d_a, d_b);

		float trench = 1.0 - smoothstep(-0.025, 0.015, d_x);
		float lips = exp(-pow(d_x / 0.036, 2.0));
		float frost_cracks = (1.0 - smoothstep(0.02, 0.14, vor)) * (1.0 - smoothstep(0.0, 0.32, max(d_x, 0.0)));
		float stars = star_flecks(p * 1.4, 5.5) * trench;
		float edge_fade = 1.0 - smoothstep(0.90, 1.01, r);

		float alpha = clamp(max(trench * 0.94, max(lips * 0.95, frost_cracks * 0.80)) * edge_fade * alive * fade, 0.0, 0.96);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = (void_color.rgb + nebula_indigo.rgb * 0.35 + white_core.rgb * stars) * trench;
		col += mix(deep_cobalt.rgb, cyan_color.rgb, clamp(lips + frost_cracks * 0.7, 0.0, 1.0)) * (lips * 1.15 + frost_cracks * 0.85);
		col += white_core.rgb * pow(clamp(lips, 0.0, 1.0), 2.0) * 0.95;
		ALBEDO = col * mix(1.0, intensity * 1.32, clamp(lips + frost_cracks * 0.4, 0.0, 1.0));
		ALPHA = alpha;
	} else {
		// === MODE 5: VÒNG SÓNG CHẤN ĐỘNG KHÔNG GIAN TRÒN BÉN LẠNH + TIA BĂNG TỎA RADIAL (KHÔNG BỊ VUÔNG GÓC) ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float n_ang = fbm(vec2(cos(ang) * 3.6 + seed, sin(ang) * 3.6 + TIME * 2.8));
		float outer_r = mix(0.28, 0.94, progress);
		float inner_r = mix(0.16, 0.72, progress);

		// Giữ dáng vòng tròn không gian sắc nét, chỉ rung hữu cơ nhẹ theo fbm & tia băng tinh thể nhỏ (tránh phình 4 góc thành hình vuông).
		float flutter = (n_ang - 0.5) * 0.036 + sin(ang * 12.0 + seed * 2.0) * 0.012;
		float ring_w = mix(0.032, 0.018, progress);
		float ring_main = exp(-pow((r - (outer_r + flutter)) / ring_w, 2.0));
		float ring_razor = exp(-pow((r - (outer_r + flutter)) / (ring_w * 0.36), 2.0));
		float ring_inner = exp(-pow((r - inner_r) / 0.018, 2.0)) * 0.62;
		float rays = smoothstep(0.56, 0.94, 0.5 + 0.5 * sin(ang * 20.0 + n_ang * 3.2 + seed))
			* smoothstep(inner_r - 0.02, outer_r, r) * (1.0 - smoothstep(outer_r, min(outer_r + 0.11, 1.0), r));

		float alpha = clamp((ring_main * 0.88 + ring_inner * 0.58 + rays * 0.54) * (1.0 - smoothstep(0.93, 1.0, r)) * fade, 0.0, 0.90);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(nebula_indigo.rgb, deep_cobalt.rgb, clamp(ring_inner * 0.9 + rays * 0.6, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(ring_main * 0.92 + rays * 0.75, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(ring_razor * 0.86 + rays * 0.22, 0.0, 0.92));
		ALBEDO = col * (intensity * mix(0.84, 1.18, ring_razor));
		ALPHA = alpha;
	}
}
