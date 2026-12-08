shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader Cảnh Báo X-Rift Theo Kiểu Dòng Chảy Không Gian Tự Nhiên (đồng bộ bảng màu vũ trụ-băng của JarlXRift).
// Compatibility/WebGL-safe (không instance uniform, không SCREEN_TEXTURE).
// mode = 0: Vùng trũng xoáy không gian trên mặt sàn + làn sương tinh vân-băng hữu cơ viền chu vi rip_radius (phương án 2.A).
// mode = 1: Các dải dòng chảy không gian 3D uốn lượn xoắn hút tụ vào tâm vị trí Player.
// mode = 2: 2 khe rạn chiều không gian chữ X hữu cơ (lộ vực tinh vân tối + viền khúc xạ cyan-trắng bén lạnh).
// mode = 3: Nhát rạch không gian đa tầng lúc bùng nổ chuyển tiếp sang JarlXRift Cực Đại.
uniform int mode = 0;
uniform vec4 void_color : source_color = vec4(0.005, 0.012, 0.055, 1.0);
uniform vec4 nebula_indigo : source_color = vec4(0.06, 0.09, 0.40, 1.0);
uniform vec4 deep_cobalt : source_color = vec4(0.04, 0.30, 0.88, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.15, 0.86, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform float lock_progress : hint_range(0.0, 1.0) = 0.0;
uniform float progress : hint_range(0.0, 1.2) = 0.5;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.32;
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

float star_flecks(vec2 uv, float scale) {
	vec2 gv = fract(uv * scale) - 0.5;
	vec2 id = floor(uv * scale);
	float rnd = hash21(id + vec2(seed, 5.1));
	if (rnd < 0.72) {
		return 0.0;
	}
	vec2 jit = vec2(hash21(id + 13.7) - 0.5, hash21(id + 27.3) - 0.5) * 0.56;
	float d = length(gv - jit);
	float tw = 0.45 + 0.55 * sin(TIME * (3.6 + rnd * 6.0) + rnd * 32.0);
	return smoothstep(0.10, 0.0, d) * tw * smoothstep(0.72, 0.96, rnd);
}

// Khoảng cách tới cánh khe rạn chữ X thuôn nhọn tự nhiên (đồng điệu hình khối với JarlXRift).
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

		// Các dòng xoáy không gian cuộn hút vào tâm (tự nhiên, không cứng góc như UI).
		float spiral_streams = smoothstep(0.36, 0.88, 0.5 + 0.5 * sin(ang * 4.0 + r * 9.5 - TIME * (swirl_spd * 1.65) + neb * 3.4));
		float inward_wave = smoothstep(0.30, 0.86, 0.5 + 0.5 * sin(r * 13.0 + TIME * (5.2 + lock_progress * 9.0) - neb2 * 2.8));

		// Làn sương tinh vân-băng hữu cơ dọc chu vi rip_radius (r ~ 0.84..0.95) giúp Player ước lượng rõ tầm né Dash!
		float rim_warp = (neb - 0.5) * 0.065 + 0.022 * sin(ang * 3.0 - TIME * (2.8 + lock_progress * 4.5));
		float rim_target = mix(0.89, 0.85, lock_progress);
		float organic_rim = exp(-pow((r - (rim_target + rim_warp)) / 0.048, 2.0));
		float rim_wisps = exp(-pow((r - (rim_target - 0.06 - rim_warp * 0.7)) / 0.075, 2.0)) * smoothstep(0.28, 0.82, neb2);

		// Vùng trũng vực tối ở giữa + 2 vệt ứng suất chéo ±45° hiện mờ dần khi khóa chặt.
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
		// Giữ lõi vực tối sâu tạo cảm giác không gian bị hút lõm thực sự bên dưới chân Player!
		col = mix(col, void_color.rgb, well_core * (0.76 - lock_progress * 0.16) * (1.0 - floor_stress * 0.85));

		float hdr = intensity * mix(0.84, 1.38, clamp(floor_stress + organic_rim * lock_progress * 0.5, 0.0, 1.0));
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: DẢI DÒNG CHẢY KHÔNG GIAN 3D UỐN LƯỢN XOẮN TỤ VÀO TÂM (UV.x=0 ngoài -> UV.x=1 tâm) ===
		float u = clamp(UV.x, 0.0, 1.0);
		float y_abs = abs(UV.y * 2.0 - 1.0);
		float flow_spd = mix(2.4, 6.2, lock_progress);
		float n = fbm(vec2(u * 4.8 - TIME * flow_spd + seed, UV.y * 2.6 + seed * 0.7));

		// Sóng dòng chảy mềm cuộn vào tâm, vót mảnh dần khi hút sát điểm nứt.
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

		// Rạn nứt hữu cơ uốn lượn như không gian bị bóp vỡ, không thẳng đơ kiểu chữ X vẽ máy.
		float jag_a = (fbm(vec2(abs(pa.y) * 6.5 - TIME * spd + seed, pa.x * 3.0 + 1.3)) - 0.5) * 0.075;
		float jag_b = (fbm(vec2(abs(pb.y) * 6.5 - TIME * spd - seed, pb.x * 3.0 - 2.1)) - 0.5) * 0.075;
		float fine = (vnoise(p * 18.0 + vec2(TIME * 3.0, -TIME * 2.6)) - 0.5) * 0.018;

		float d_a = crease_arm_sdf(pa, arm_len, arm_w) + jag_a + fine;
		float d_b = crease_arm_sdf(pb, arm_len, arm_w) + jag_b + fine;
		float d_x = min(d_a, d_b);

		float inside = 1.0 - smoothstep(-0.012, 0.008, d_x);
		float rim_glow = exp(-pow(d_x / (0.024 + lock_progress * 0.012), 2.0));
		float rim_razor = exp(-pow((d_x + 0.003) / 0.010, 2.0));

		// Làn khúc xạ tinh vân uốn thoát nhẹ dọc 2 mép khe rạn.
		float halo_wisps = (1.0 - smoothstep(0.0, 0.24, max(d_x, 0.0)))
			* smoothstep(0.34, 0.84, fbm(p * 5.8 - vec2(0.0, TIME * 3.8 + seed)));

		// Tâm kỳ dị không gian nén tụ sáng sắc khi khóa sắp rạch bùng.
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
	} else {
		// === MODE 3: NHÁT RẠCH KHÔNG GIAN ĐA TẦNG LÚC BÙNG NỔ (UV.x dọc đường rạch, UV.y ngang bề rộng) ===
		float u = clamp(UV.x, 0.0, 1.0);
		float y_abs = abs(UV.y * 2.0 - 1.0);
		float n = fbm(vec2(u * 10.0 + seed, UV.y * 5.0 - TIME * 6.0));
		float profile = sin(u * 3.14159) * mix(1.0, 0.35, progress);
		float d = y_abs - profile * 0.78 + (n - 0.5) * 0.16;

		float void_split = 1.0 - smoothstep(-0.08, 0.04, y_abs - profile * 0.34);
		float plasma_lips = exp(-pow((y_abs - profile * 0.36) / 0.12, 2.0)) * smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.90, 1.0, u));
		float outer_shear = (1.0 - smoothstep(0.0, 0.24, max(d, 0.0))) * smoothstep(0.28, 0.82, n);

		float alpha = clamp((void_split * 0.90 + plasma_lips * 0.96 + outer_shear * 0.56) * fade, 0.0, 0.96);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(void_color.rgb, nebula_indigo.rgb, 0.45) * void_split;
		col += mix(deep_cobalt.rgb, cyan_color.rgb, clamp(plasma_lips * 1.1, 0.0, 1.0)) * (plasma_lips + outer_shear * 0.65);
		col += white_core.rgb * pow(clamp(plasma_lips, 0.0, 1.0), 1.8) * 1.15;
		ALBEDO = col * (intensity * mix(0.9, 1.45, plasma_lips));
		ALPHA = alpha;
	}
}
