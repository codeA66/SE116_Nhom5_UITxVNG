shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Shader VFX Đòn 3 Phase 3 (Lao chéo Thái Dương + 4 đợt Lướt Ngang Hỏa Tốc):
// mode 0 = Tia đường chéo cảnh báo trên không
// mode 1 = Vòng tròn cảnh báo dưới sàn tại điểm đáp
// mode 2 = Đường băng cảnh báo lướt ngang trên sàn (có mũi tên cuộn về trước)
// mode 3 = Vệt lửa cánh phượng hoàng kéo dài sau đường lao / đường lướt
uniform int mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float lock_t : hint_range(0.0, 1.0) = 0.0;
uniform float fade_t : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.32);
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

void fragment() {
	vec3 red = vec3(1.0, 0.14, 0.04);
	vec3 orange = vec3(1.0, 0.48, 0.08);
	vec3 gold = vec3(1.0, 0.88, 0.28);
	vec3 hot_white = vec3(1.0, 0.97, 0.84);

	if (mode == 0) {
		// Tia đường chéo cảnh báo từ Pyralon trên trời cắm vào tâm vòng tròn.
		float across = abs(UV.y - 0.5) * 2.0;
		float core = 1.0 - smoothstep(0.0, 0.34, across);
		float halo = 1.0 - smoothstep(0.10, 1.0, across);
		float stream = 0.65 + 0.35 * sin(UV.x * 26.0 - TIME * 16.0);
		float flash = smoothstep(0.25, 1.0, lock_t);
		vec3 col = mix(orange, gold, core);
		col = mix(col, hot_white, (core * core) * (0.55 + 0.45 * flash));
		float alpha = (halo * 0.56 + core * 0.86) * stream * smoothstep(0.0, 0.08, progress) * (1.0 - fade_t);
		ALBEDO = col * (1.85 + flash * 1.15);
		ALPHA = clamp(alpha, 0.0, 0.96);
	} else if (mode == 1) {
		// Vòng tròn cảnh báo Thái Dương dưới sàn.
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float rim = 1.0 - smoothstep(0.0, 0.09, abs(r - 0.91));
		float inner_ring = 1.0 - smoothstep(0.0, 0.07, abs(r - 0.44));
		float pulse_r = fract(progress * 1.35);
		float pulse = (1.0 - smoothstep(0.0, 0.10, abs(r - pulse_r))) * (1.0 - pulse_r * 0.45);
		float ang = atan(p.y, p.x);
		float rays = smoothstep(0.65, 1.0, abs(sin(ang * 4.0 - TIME * 2.2))) * (1.0 - smoothstep(0.12, 0.88, r)) * 0.48;
		float fill = (1.0 - smoothstep(0.0, 0.92, r)) * (0.14 + 0.24 * progress);
		float center_glow = (1.0 - smoothstep(0.0, 0.22, r)) * (0.45 + 0.55 * lock_t);

		vec3 col = mix(red, orange, clamp(fill + rays + pulse * 0.6, 0.0, 1.0));
		col = mix(col, gold, clamp(rim + inner_ring * 0.75 + center_glow * 0.5, 0.0, 1.0));
		col = mix(col, hot_white, clamp(lock_t * (rim + center_glow) * 0.85, 0.0, 1.0));
		float alpha = (fill + rim * 0.92 + inner_ring * 0.58 + pulse * 0.55 + rays + center_glow * 0.5) * (1.0 - fade_t);
		ALBEDO = col * (1.55 + lock_t * 0.95);
		ALPHA = clamp(alpha, 0.0, 0.94);
	} else if (mode == 2) {
		// Đường băng cảnh báo lướt ngang (UV.x = bề ngang, UV.y = dọc đường lao 0 -> 1).
		float edge_d = abs(UV.x - 0.5) * 2.0;
		if (UV.y > progress + 0.06) {
			discard;
		}
		float rails = smoothstep(0.76, 0.96, edge_d) * (1.0 - smoothstep(0.96, 1.0, edge_d));
		float chev_pos = fract(UV.y * 6.5 - TIME * 4.2 + edge_d * 0.42);
		float chev = (1.0 - smoothstep(0.0, 0.24, abs(chev_pos - 0.45))) * (1.0 - edge_d * 0.75);
		float body = (1.0 - edge_d * edge_d) * (0.18 + 0.20 * lock_t);
		float flash = smoothstep(0.15, 1.0, lock_t);
		float end_fade = smoothstep(0.0, 0.06, UV.y) * (1.0 - smoothstep(max(0.05, progress - 0.06), progress + 0.05, UV.y));

		vec3 col = mix(red, orange, clamp(body + chev * 0.65, 0.0, 1.0));
		col = mix(col, gold, clamp(rails * 0.85 + chev * 0.45 + flash * 0.45, 0.0, 1.0));
		col = mix(col, hot_white, clamp(flash * rails * 0.8, 0.0, 1.0));
		float alpha = (body + rails * 0.88 + chev * 0.62) * end_fade * (1.0 - fade_t);
		ALBEDO = col * (1.55 + flash * 1.05);
		ALPHA = clamp(alpha, 0.0, 0.92);
	} else {
		// mode == 3: Vệt lửa cánh phượng hoàng kéo dài dọc đường lao / lướt.
		float across = abs(UV.x - 0.5) * 2.0;
		float along = UV.y; // 0 = đầu mũi, 1 = đuôi vệt
		float taper = 1.0 - smoothstep(0.15, 1.0, along);
		float n = vnoise(vec2(UV.x * 7.5, along * 5.0 - TIME * 6.0));
		float center_core = (1.0 - smoothstep(0.0, 0.36, across)) * taper;
		float wing_ribbon = (1.0 - smoothstep(0.10, 0.95, abs(across - 0.48) * 1.45)) * (0.55 + 0.45 * n) * taper;
		float head_fade = smoothstep(0.0, 0.08, along);

		vec3 col = mix(red, orange, clamp(wing_ribbon + n * 0.35, 0.0, 1.0));
		col = mix(col, gold, clamp(center_core * 0.9 + wing_ribbon * 0.4, 0.0, 1.0));
		col = mix(col, hot_white, clamp(center_core * center_core * 0.85, 0.0, 1.0));
		float alpha = (center_core * 0.92 + wing_ribbon * 0.72) * head_fade * (1.0 - fade_t);
		if (alpha <= 0.02) {
			discard;
		}
		ALBEDO = col * 1.95;
		ALPHA = clamp(alpha, 0.0, 0.94);
	}
}
