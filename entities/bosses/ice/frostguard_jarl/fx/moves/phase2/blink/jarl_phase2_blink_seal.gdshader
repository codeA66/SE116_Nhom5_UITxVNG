shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 3 chế độ cho chuỗi dịch chuyển tái kết tinh Phase 2 của Frostguard Jarl (WebGL/Compatibility-safe):
// mode 0 = Ấn cổ tự Bắc Âu 8 cánh Lam Cobalt (Telegraph & neo điểm xuất hiện trên mặt sàn);
// mode 1 = Cột xoáy khí lạnh dâng thẳng đứng quanh thân gấu lúc tái kết tinh (Cylinder không nắp);
// mode 2 = Vòng sóng tinh thể sắc nét sát sàn lúc gấu khóa khối hoàn tất.

uniform int mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float boost : hint_range(0.0, 2.0) = 0.0;
uniform float seed = 0.0;
uniform vec4 deep_color : source_color = vec4(0.04, 0.32, 0.94, 1.0);
uniform vec4 body_color : source_color = vec4(0.22, 0.84, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);

float ring_band(float r, float center_r, float width) {
	return exp(-pow((r - center_r) / max(width, 0.004), 2.0));
}

void fragment() {
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = 1.75;

	if (mode == 0) {
		// Ấn cổ tự 8 cánh Bắc Âu: bung mở rõ ràng trong 0.18s báo hiệu, xoay nhanh & rực sáng lúc gấu kết tinh.
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float spin_a = ang + TIME * 1.45 + seed;
		float spin_b = ang - TIME * 2.15 - seed * 0.5;

		float outer_ring = ring_band(r, 0.90, 0.026);
		float mid_ring = ring_band(r, 0.70, 0.018) * 0.90;
		float inner_ring = ring_band(r, 0.38, 0.016) * 0.85;

		// Vòng cổ tự 16 vạch sắc giữa 2 vòng đồng tâm
		float rune_band = smoothstep(0.68, 0.72, r) * (1.0 - smoothstep(0.87, 0.91, r));
		float rune_ticks = pow(max(0.0, sin(spin_b * 16.0)), 6.0) * rune_band * 0.92;

		// Ngôi sao băng Bắc Âu 8 cánh sắc vươn từ tâm ra viền ngoài
		float star8_main = pow(max(0.0, cos(spin_a * 4.0)), 14.0) * (1.0 - smoothstep(0.10, 0.96, r));
		float star8_sub = pow(max(0.0, cos(spin_a * 4.0 + 0.785398)), 16.0) * (1.0 - smoothstep(0.14, 0.74, r)) * 0.72;

		// Mạng lục giác pha lê bên trong ấn
		float hex_r = 0.52 + 0.045 * cos(spin_a * 6.0);
		float hex_ring = ring_band(r, hex_r, 0.014) * 0.75;

		// Lõi tụ khí lạnh sáng mạnh dần theo boost
		float core_glow = exp(-r * 3.6) * (0.42 + boost * 0.45);
		float mist_bed = exp(-pow((r - 0.58) / 0.28, 2.0)) * 0.22;

		float m = clamp(outer_ring + mid_ring + inner_ring + rune_ticks + star8_main * 1.05 + star8_sub + hex_ring + core_glow * 0.75 + mist_bed, 0.0, 1.35);
		float unfold = smoothstep(0.0, 0.22, progress);
		col = mix(deep_color.rgb, body_color.rgb, clamp(m * 0.80, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(outer_ring * 0.55 + star8_main * 0.58 + core_glow * 0.42 + boost * 0.18, 0.0, 0.92));
		alpha = clamp(m * unfold * fade * (0.74 + boost * 0.12), 0.0, 0.90);
		hdr = 1.45 + boost * 0.45;
	} else if (mode == 1) {
		// Cột xoáy khí lạnh thẳng đứng: các dải xoắn ốc mảnh bốc lên từ ấn cổ tự, mờ êm hai đầu trên/dưới.
		float u = UV.x;
		float v = UV.y;
		float vert_env = smoothstep(0.0, 0.16, v) * (1.0 - smoothstep(0.45, 1.0, v));
		float swirl_a = pow(max(0.0, sin((u * 6.0 + v * 2.8 - TIME * 3.4 + seed) * TAU * 0.5)), 6.0);
		float swirl_b = pow(max(0.0, sin((u * 10.0 - v * 2.2 - TIME * 4.6 - seed) * TAU * 0.5)), 8.0) * 0.72;
		float streak = pow(max(0.0, sin((u * 16.0 + seed * 3.0) * PI)), 14.0) * (1.0 - v) * 0.65;
		float veil = 0.10 * (1.0 - v);

		float m = clamp((swirl_a * 0.88 + swirl_b * 0.85 + streak + veil) * vert_env, 0.0, 1.20);
		col = mix(deep_color.rgb, body_color.rgb, clamp(m * 0.85, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(swirl_a * 0.45 + streak * 0.72 + boost * 0.20, 0.0, 0.88));
		alpha = clamp(m * fade * (0.56 + boost * 0.16), 0.0, 0.80);
		hdr = 1.48 + boost * 0.42;
	} else {
		// Vòng sóng tinh thể sắc nét bung sát sàn khi Jarl tái kết tinh hoàn tất.
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float ease_p = 1.0 - pow(1.0 - progress, 2.6);
		float r_front = mix(0.38, 0.96, ease_p);
		float lead = ring_band(r, r_front, 0.024);
		float echo = ring_band(r, r_front * 0.82, 0.014) * 0.60;
		float rays = pow(max(0.0, cos(ang * 8.0 + seed)), 12.0) * ring_band(r, r_front, 0.070) * 0.75;
		float env = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.28, 1.0, progress));

		float m = clamp(lead + echo + rays, 0.0, 1.25);
		col = mix(body_color.rgb, core_color.rgb, clamp(lead * 0.72 + rays * 0.35, 0.0, 0.92));
		alpha = clamp(m * env * fade * 0.88, 0.0, 0.92);
		hdr = 1.78;
	}

	alpha = clamp(alpha, 0.0, 1.0);
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col * hdr;
	ALPHA = alpha;
}
