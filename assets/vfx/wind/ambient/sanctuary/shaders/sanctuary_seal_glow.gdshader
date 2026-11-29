shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Kéo dài mượt 3 nhánh xoắn ốc Archimedes của WindSeal ra rìa theo đúng quỹ đạo cong gốc trong Phase 2.
uniform vec3 color_edge : source_color = vec3(0.24, 0.88, 1.0);
uniform vec3 color_core : source_color = vec3(0.88, 1.0, 1.0);
uniform float reveal_progress : hint_range(0.0, 1.0) = 0.0;
uniform float glow_intensity : hint_range(0.0, 2.5) = 0.0;
uniform float u_max = 2.22;
uniform float flow_speed = 2.6;
uniform float energy_speed = 0.85;
uniform float energy_intensity : hint_range(0.0, 2.5) = 1.15;

varying float v_u;
varying float v_u_tip;
varying float v_side;

void vertex() {
	float u = UV.x;
	float u_tip = mix(1.0, u_max, reveal_progress);
	float u_clamped = min(u, u_tip);
	float u_norm = clamp(u_clamped / max(u_tip, 0.001), 0.0, 1.0);

	// Khớp chính xác đường bao bề rộng của WindSeal gốc rồi giãn mượt khi đầu xoắn tiến ra ngoài.
	float full_w = 0.10 + 0.56 * sin(PI * u_norm);
	float active_mask = step(u, u_tip + 0.025);
	float tip_pinch = 1.0 - smoothstep(max(u_tip - 0.14, 0.0), u_tip, u);
	float half_w = full_w * 0.5 * mix(1.0, tip_pinch, smoothstep(0.86, 1.0, u_norm)) * active_mask;

	VERTEX += NORMAL * ((UV.y * 2.0 - 1.0) * half_w);
	v_u = u;
	v_u_tip = u_tip;
	v_side = UV.y;
}

void fragment() {
	if (glow_intensity <= 0.005 || v_u > v_u_tip) {
		discard;
	}
	float front_mask = smoothstep(v_u_tip, max(v_u_tip - 0.035, 0.0), v_u);
	if (front_mask <= 0.005) {
		discard;
	}
	float side = abs(v_side * 2.0 - 1.0);
	float width_shape = 1.0 - smoothstep(0.68, 0.99, side);
	float u_norm = clamp(v_u / max(v_u_tip, 0.001), 0.0, 1.0);
	float end_fade = smoothstep(0.0, 0.04, u_norm);
	float flow_wave = 0.68 + 0.32 * sin(v_u * 11.0 - TIME * flow_speed);
	// Dòng xung năng lượng kép chạy dọc theo quỹ đạo xoắn từ tâm ra ngoài (chỉ visual).
	float stream_phase = fract(v_u * 1.45 - TIME * energy_speed);
	float energy_bolt = smoothstep(0.56, 0.92, stream_phase) * (1.0 - smoothstep(0.92, 1.0, stream_phase));
	float micro_harmonic = 0.5 + 0.5 * sin(v_u * 22.0 - TIME * (energy_speed * 8.5));
	float grow_active = step(0.005, reveal_progress) * (1.0 - smoothstep(0.95, 1.0, reveal_progress));
	float tip_surge = exp(-pow((v_u - v_u_tip) * 16.0, 2.0)) * (0.35 + 0.45 * grow_active);
	float core_line = smoothstep(0.30, 0.92, 1.0 - side);
	float current_boost = (energy_bolt * (0.65 + 0.35 * core_line) + micro_harmonic * core_line * 0.42) * energy_intensity;
	float a = clamp(width_shape * end_fade * front_mask * (0.48 + 0.52 * flow_wave + current_boost * 0.25) * glow_intensity, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	vec3 col = mix(color_edge, color_core, clamp(core_line * 0.68 + tip_surge + current_boost * 0.55, 0.0, 1.0));
	ALBEDO = col * (1.12 + tip_surge * 0.55 + current_boost * 0.62 + glow_intensity * 0.18);
	ALPHA = a;
}
