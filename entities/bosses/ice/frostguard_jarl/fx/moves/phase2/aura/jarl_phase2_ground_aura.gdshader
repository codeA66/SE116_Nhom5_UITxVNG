shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader 3 chế độ cho dấu ấn thường trực Phase 2 của Frostguard Jarl (WebGL/Compatibility-safe):
// mode 0 = Vòng ấn cổ tự băng thanh mảnh trượt dưới chân (quay ngược chiều vòng hào quang trên lưng, lõi thoáng để không che hitbox);
// mode 1 = Vệt bước chân đóng băng (Object Pool cố định) tỏa vết nứt tinh thể & sương lạnh rồi tan êm;
// mode 2 = Vòng xung cổ tự mở rộng từ vòng hào quang sau lưng khi Jarl gồng / tung chiêu (Reactive Halo).
uniform int mode = 0;
uniform vec4 deep_color : source_color = vec4(0.05, 0.42, 0.98, 1.0);
uniform vec4 body_color : source_color = vec4(0.24, 0.84, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.94, 0.99, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float boost : hint_range(0.0, 1.5) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float ring_band(float r, float center_r, float width) {
	return exp(-pow((r - center_r) / max(width, 0.004), 2.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y + 0.0001, p.x);
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = 1.55;

	if (mode == 0) {
		// Vòng ấn cổ tự dưới chân: 2 vòng tròn mảnh đồng tâm + 8 tia tinh thể + nhịp rune Bắc Âu tinh tế.
		float outer_ring = ring_band(r, 0.88, 0.022);
		float inner_ring = ring_band(r, 0.72, 0.016) * 0.82;
		float rune_band = smoothstep(0.70, 0.74, r) * (1.0 - smoothstep(0.86, 0.90, r));
		float rune_ticks = pow(max(0.0, sin(ang * 16.0)), 6.0) * rune_band * 0.75;
		float spokes = pow(max(0.0, cos(ang * 4.0)), 14.0) * smoothstep(0.56, 0.72, r) * (1.0 - smoothstep(0.92, 0.99, r));
		float hex_wave = ring_band(r, 0.62 + 0.045 * cos(ang * 6.0), 0.012) * 0.58;
		float mist_halo = exp(-pow((r - 0.80) / 0.16, 2.0)) * 0.24;

		float breath = 0.86 + 0.14 * sin(TIME * 2.4 + ang * 2.0);
		float m = clamp((outer_ring + inner_ring + rune_ticks + spokes * 0.95 + hex_wave + mist_halo) * breath, 0.0, 1.35);

		col = mix(deep_color.rgb, body_color.rgb, clamp(m * 0.9, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(outer_ring * 0.65 + spokes * 0.55 + boost * 0.35, 0.0, 1.0));
		alpha = clamp(m * fade * (0.58 + boost * 0.26), 0.0, 0.88);
		hdr = 1.45 + boost * 1.15;
	} else if (mode == 1) {
		// Vệt bước chân đóng băng (6 nhánh tinh thể sắc + vòng rạn nhỏ, tan dần khi fade -> 0).
		float a_s = ang + seed;
		float branches = pow(max(0.0, cos(a_s * 3.0)), 10.0) * (1.0 - smoothstep(0.10, 0.92, r));
		float sub_branches = pow(max(0.0, cos(a_s * 6.0 + 0.45)), 12.0) * (1.0 - smoothstep(0.18, 0.72, r)) * 0.7;
		float crack_ring = ring_band(r, 0.44 + 0.08 * sin(a_s * 5.0), 0.032) * 0.65;
		float core_frost = exp(-r * 3.2) * 0.55;

		float m = clamp((branches * 0.95 + sub_branches + crack_ring + core_frost) * (1.0 - smoothstep(0.84, 1.0, r)), 0.0, 1.25);
		col = mix(deep_color.rgb, body_color.rgb, clamp(m, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(branches * 0.65 + core_frost * 0.5, 0.0, 1.0));
		alpha = clamp(m * fade * 0.72, 0.0, 0.82);
		hdr = 1.5;
	} else {
		// Vòng xung hào quang Reactive Halo bung ra khi Jarl bắt đầu gồng / ra chiêu.
		float ease_p = 1.0 - pow(1.0 - progress, 2.4);
		float r_front = mix(0.28, 0.94, ease_p);
		float lead = ring_band(r, r_front, 0.030);
		float echo = ring_band(r, r_front * 0.84, 0.018) * 0.65;
		float spikes = pow(max(0.0, cos(ang * 8.0 + seed)), 8.0) * ring_band(r, r_front, 0.075) * 0.7;
		float env = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.25, 1.0, progress));
		float m = clamp(lead + echo + spikes, 0.0, 1.35);

		col = mix(body_color.rgb, core_color.rgb, clamp(lead * 0.85, 0.0, 1.0));
		alpha = clamp(m * env * fade * 0.92, 0.0, 0.95);
		hdr = 2.15;
	}

	alpha = clamp(alpha, 0.0, 1.0);
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col * hdr;
	ALPHA = alpha;
}
