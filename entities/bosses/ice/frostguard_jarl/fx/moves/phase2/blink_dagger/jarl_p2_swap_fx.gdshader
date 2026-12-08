shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 4 chế độ chuyên biệt cho đòn Phase 2 — Vũ Điệu Đổi Chỗ Song Ảnh 5 Nhịp (Compatibility/WebGL-safe).
// mode = 0: Tia băng Lam Cobalt nối Gấu <-> Dao báo hoán đổi (2 luồng xung chạy ngược chiều nhau + sợi năng lượng xoắn).
// mode = 1: Ấn cổ tự phóng dao xoay sau chuôi dao đang lơ lửng (khóa hướng & tụ sáng trước khi phóng).
// mode = 2: Tia dẫn hướng băng mảnh lóe trước mũi dao lúc khóa góc nhắm Player.
// mode = 3: Sóng chém ngang 1H Arc cách điệu 2 tầng Phase 2 (layer_role = 0 lưỡi liềm sắc khoét giọt, 1 sương đuổi sau).
uniform int mode = 0;
uniform float layer_role = 0.0;
uniform vec4 void_indigo : source_color = vec4(0.012, 0.04, 0.24, 1.0);
uniform vec4 deep_indigo : source_color = vec4(0.022, 0.10, 0.48, 1.0);
uniform vec4 cobalt_color : source_color = vec4(0.05, 0.30, 0.92, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.15, 0.85, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.2) = 0.5;
uniform float lock_progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.36;
uniform float beam_length : hint_range(1.0, 48.0) = 12.0;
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
	v += 0.55 * vnoise(p);
	v += 0.28 * vnoise(p * 2.13 + vec2(7.1, 4.5));
	v += 0.17 * vnoise(p * 4.29 - vec2(4.9, 11.7));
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
		// === MODE 0: TIA BĂNG LAM COBALT NỐI GẤU <-> DAO BÁO HOÁN ĐỔI (UV.x dọc chiều dài [0..1], UV.y ngang bề rộng) ===
		float u = clamp(UV.x, 0.0, 1.0);
		float y_s = UV.y * 2.0 - 1.0;
		float y_abs = abs(y_s);
		float ends = smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.96, 1.0, u));
		float n = fbm(vec2(u * max(beam_length * 0.45, 3.0) + seed, UV.y * 3.5 - TIME * 4.5));

		// Hai sợi xoắn kép chạy đối xứng ngược chiều báo rõ 2 đầu sắp đổi chỗ cho nhau!
		float wave_len = max(beam_length * 0.52, 3.5);
		float helix_a = sin(u * wave_len * 3.14159 - TIME * 18.0 + seed) * mix(0.46, 0.16, progress);
		float helix_b = sin(u * wave_len * 3.14159 + TIME * 18.0 + seed + 3.14159) * mix(0.46, 0.16, progress);
		float strand_a = exp(-pow((y_s - helix_a) / 0.15, 2.0));
		float strand_b = exp(-pow((y_s - helix_b) / 0.15, 2.0));
		float core_beam = exp(-pow(y_abs / mix(0.24, 0.12, progress), 2.0));

		// Hai xung sáng phóng ngược chiều A->B và B->A gặp nhau giữa tia đúng lúc đổi chỗ!
		float pulse_ab = exp(-pow((u - progress) / 0.14, 2.0));
		float pulse_ba = exp(-pow((u - (1.0 - progress)) / 0.14, 2.0));
		float pulses = clamp(pulse_ab + pulse_ba, 0.0, 1.25);

		float mist = (1.0 - smoothstep(0.18, 0.96, y_abs)) * smoothstep(0.28, 0.80, n) * 0.42;
		float alpha = clamp((core_beam * (0.78 + pulses * 0.35) + max(strand_a, strand_b) * 0.86 + mist) * ends * fade, 0.0, 0.96);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, clamp(mist * 1.4 + max(strand_a, strand_b) * 0.65, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(max(strand_a, strand_b) * 0.85 + core_beam * 0.72 + pulses * 0.55, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(core_beam * (0.58 + progress * 0.38) + pulses * core_beam * 0.72, 0.0, 0.98));
		ALBEDO = col * (intensity * mix(0.88, 1.50, clamp(core_beam * 0.6 + pulses * 0.65, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: ẤN CỔ TỰ PHÓNG DAO XOAY SAU CHUÔI DAO LƠ LỬNG ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float spin = TIME * mix(2.8, 8.2, lock_progress);
		float ring_out = exp(-pow((r - mix(0.86, 0.74, lock_progress)) / 0.036, 2.0));
		float ring_in = exp(-pow((r - mix(0.54, 0.42, lock_progress)) / 0.028, 2.0));
		float star8 = pow(abs(cos((ang + spin * 0.35) * 4.0)), 6.0) * smoothstep(0.18, 0.44, r) * (1.0 - smoothstep(0.68, 0.90, r));
		float runes = smoothstep(0.28, 0.52, abs(sin((ang - spin * 0.5) * 8.0))) * smoothstep(0.56, 0.60, r) * (1.0 - smoothstep(0.76, 0.80, r)) * 0.75;
		float core_pin = exp(-r * mix(7.5, 4.8, lock_progress)) * (0.45 + lock_progress * 0.85);

		float alpha = clamp((ring_out * 0.94 + ring_in * 0.82 + star8 * 0.88 + runes + core_pin) * (1.0 - smoothstep(0.92, 1.0, r)) * fade, 0.0, 0.95);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(deep_indigo.rgb, cobalt_color.rgb, clamp(runes + ring_in * 0.5, 0.0, 1.0));
		col = mix(col, cyan_color.rgb, clamp(ring_out * 0.92 + star8 * 0.90 + runes * 0.65, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(core_pin * 0.92 + ring_out * (0.42 + lock_progress * 0.50) + star8 * 0.48, 0.0, 0.98));
		ALBEDO = col * (intensity * mix(0.90, 1.48, clamp(core_pin + lock_progress * 0.55, 0.0, 1.0)));
		ALPHA = alpha;
	} else if (mode == 2) {
		// === MODE 2: TIA DẪN HƯỚNG KHÓA MỤC TIÊU TRƯỚC MŨI DAO LƠ LỬNG (UV.x dọc dài, UV.y ngang) ===
		float u = clamp(UV.x, 0.0, 1.0);
		float y_abs = abs(UV.y * 2.0 - 1.0);
		float line_w = mix(0.26, 0.11, lock_progress);
		float beam = exp(-pow(y_abs / line_w, 2.0));
		float flow = smoothstep(0.20, 0.88, 0.5 + 0.5 * sin(u * 26.0 - TIME * 22.0 + seed));
		float taper = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.22, 1.0, u));
		float alpha = clamp(beam * (0.45 + flow * 0.45) * taper * fade, 0.0, 0.85);
		if (alpha < 0.015) {
			discard;
		}
		vec3 col = mix(cobalt_color.rgb, cyan_color.rgb, clamp(beam * 0.85 + flow * 0.35, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(beam * (0.42 + lock_progress * 0.52), 0.0, 0.96));
		ALBEDO = col * (intensity * mix(0.85, 1.42, lock_progress));
		ALPHA = alpha;
	} else {
		// === MODE 3: SÓNG CHÉM NGANG 1H ARC CÁCH ĐIỆU 2 TẦNG PHASE 2 (UV.x dọc cung [0..1], UV.y=0 đuôi -> UV.y=1 lưỡi cắt ngoài) ===
		float arc_ends = smoothstep(0.0, 0.10, UV.x) * (1.0 - smoothstep(0.90, 1.0, UV.x));
		float mid_swell = sin(UV.x * 3.14159);
		float n = fbm(vec2(UV.x * 8.5 - TIME * 4.5 + seed, UV.y * 4.2 + seed));
		float inner_edge = mix(0.74, 0.14, pow(clamp(mid_swell, 0.0, 1.0), 0.75)) + (n - 0.5) * 0.14;

		if (layer_role < 0.5) {
			float band = smoothstep(inner_edge - 0.04, inner_edge + 0.05, UV.y) * (1.0 - smoothstep(0.95, 0.996, UV.y));
			float cells = voronoi_droplet(vec2(UV.x * 11.5 + seed, UV.y * 5.0));
			float hole_zone = (1.0 - smoothstep(0.68, 0.84, UV.y));
			float cutout = mix(1.0, smoothstep(0.22, 0.32, cells), hole_zone);
			float rim = smoothstep(0.83, 0.94, UV.y) * (1.0 - smoothstep(0.96, 0.998, UV.y));
			float streaks = smoothstep(0.40, 0.72, sin(UV.y * 24.0 + n * 4.5 - UV.x * 12.0) * 0.5 + 0.5);

			float alpha = clamp(max(band * cutout * 0.94, rim * 0.98) * arc_ends * fade, 0.0, 0.96);
			if (alpha < 0.02) {
				discard;
			}
			vec3 col = mix(void_indigo.rgb, deep_indigo.rgb, smoothstep(0.08, 0.40, UV.y));
			col = mix(col, cobalt_color.rgb, smoothstep(0.24, 0.64, UV.y));
			col = mix(col, cyan_color.rgb, smoothstep(0.48, 0.84, UV.y + streaks * 0.22));
			col = mix(col, white_core.rgb, clamp(rim * 0.96, 0.0, 0.98));
			ALBEDO = col * (intensity * mix(0.80, 1.48, rim));
			ALPHA = alpha;
		} else {
			float band2 = smoothstep(max(inner_edge - 0.16, 0.02), inner_edge + 0.12, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));
			float wisps = smoothstep(0.30, 0.78, n + (UV.y - 0.45) * 0.28);
			float sparks = smoothstep(0.82, 0.95, vnoise(vec2(UV.x * 34.0 + seed, UV.y * 16.0 + TIME * 5.5))) * band2;
			float alpha2 = clamp((band2 * wisps * 0.48 + sparks * 0.78) * arc_ends * fade, 0.0, 0.78);
			if (alpha2 < 0.015) {
				discard;
			}
			vec3 col2 = mix(deep_indigo.rgb * 1.25, cobalt_color.rgb, smoothstep(0.15, 0.65, UV.y));
			col2 = mix(col2, cyan_color.rgb, smoothstep(0.35, 0.85, UV.y + wisps * 0.22));
			col2 = mix(col2, white_core.rgb, clamp(sparks * 0.92, 0.0, 0.96));
			ALBEDO = col2 * (intensity * 0.88);
			ALPHA = alpha2;
		}
	}
}
