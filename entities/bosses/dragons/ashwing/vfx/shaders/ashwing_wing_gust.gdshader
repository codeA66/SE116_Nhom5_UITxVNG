shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.96, 0.99, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.68, 0.90, 0.96, 1.0);
uniform float time = 0.0;
uniform float intensity : hint_range(0.0, 1.5) = 0.0;
uniform float mode : hint_range(0.0, 1.0) = 0.0; // 0 = vòng gió tỏa tròn mặt đất, 1 = luồng gió quạt xuống khi vỗ cánh

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}
	if (mode < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float angle = atan(p.y + 0.0001, p.x);
		float ripple = 0.015 * sin(angle * 7.0 - time * 3.0) + 0.010 * cos(angle * 11.0 + time * 2.2);
		float ring_pos = fract((r + ripple) * 2.2 - time * 1.45);
		float ring_a = smoothstep(0.02, 0.12, ring_pos) * (1.0 - smoothstep(0.16, 0.34, ring_pos));
		float ring_pos_b = fract((r - ripple * 0.6) * 3.4 - time * 2.1);
		float ring_b = smoothstep(0.01, 0.08, ring_pos_b) * (1.0 - smoothstep(0.11, 0.24, ring_pos_b)) * 0.55;
		float streaks = 0.72 + 0.28 * sin(angle * 10.0 - time * 5.0);
		float ring = max(ring_a, ring_b) * streaks;
		float fade = smoothstep(0.12, 0.26, r) * (1.0 - smoothstep(0.66, 0.98, r));
		float alpha = clamp(ring * fade * intensity * 0.64, 0.0, 0.76);
		if (alpha < 0.012) {
			discard;
		}
		ALBEDO = mix(rim_color.rgb, core_color.rgb, clamp(ring * 0.85, 0.0, 1.0)) * 1.08;
		ALPHA = alpha;
	} else {
		float v = clamp(UV.y, 0.0, 1.0);
		float fade = smoothstep(0.0, 0.22, v) * (1.0 - smoothstep(0.68, 1.0, v));
		float rib = smoothstep(0.18, 0.86, sin(UV.x * TAU * 8.0 + UV.y * 6.0 - time * 5.0) * 0.5 + 0.5);
		float down_wave = 0.55 + 0.45 * sin(UV.y * 12.0 - time * 6.2);
		float alpha = clamp(fade * rib * down_wave * intensity * 0.52, 0.0, 0.55);
		if (alpha < 0.012) {
			discard;
		}
		ALBEDO = mix(rim_color.rgb, core_color.rgb, rib * 0.85) * 1.10;
		ALPHA = alpha;
	}
}
