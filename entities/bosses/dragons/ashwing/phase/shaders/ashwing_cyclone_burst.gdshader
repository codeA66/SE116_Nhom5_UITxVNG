shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Sóng nổ ngực, vòng gió quét mặt sàn, Vòng Xoáy Đuôi 3D và lưỡi giáo gió cyan.
uniform vec3 color_main : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 color_core : source_color = vec3(0.92, 1.0, 0.99);
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float spin_speed = 4.5;
uniform float mode : hint_range(0.0, 3.0) = 0.0; // 0 = vòng phẳng UV tròn, 1 = vòng khối trụ/nón, 2 = pha lê/giáo đặc, 3 = cầu xung kích rỗng Fresnel

void fragment() {
	if (alpha_mult <= 0.01) {
		discard;
	}
	float mask = 1.0;
	float core = 0.5;
	if (mode < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0 || r < 0.25) {
			discard;
		}
		float angle = atan(p.y + 0.0001, p.x);
		float ring_a = 1.0 - smoothstep(0.01, 0.14, abs(r - 0.80));
		float ring_b = (1.0 - smoothstep(0.01, 0.10, abs(r - 0.58))) * 0.72;
		float swirl = 0.65 + 0.35 * sin(angle * 5.0 - TIME * spin_speed + r * 6.0);
		mask = max(ring_a, ring_b) * swirl;
		core = clamp(ring_a * swirl, 0.0, 1.0);
	} else if (mode < 1.5) {
		float edge = 1.0 - smoothstep(0.18, 0.96, abs(UV.y * 2.0 - 1.0));
		float streak = smoothstep(0.15, 0.88, sin(UV.x * TAU * 3.0 - TIME * spin_speed) * 0.5 + 0.5);
		mask = edge * (0.45 + 0.55 * streak);
		core = edge * streak;
	} else if (mode < 2.5) {
		float pulse = 0.88 + 0.12 * sin(TIME * 6.0 - UV.y * 8.0);
		float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.7);
		mask = 0.92 * pulse;
		core = clamp(UV.y * 0.75 + fresnel * 0.55, 0.0, 1.0);
	} else {
		float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.1);
		float bands = 0.55 + 0.45 * sin(UV.y * 24.0 - TIME * spin_speed);
		mask = clamp(fresnel * 1.15 * bands, 0.0, 1.0);
		core = pow(fresnel, 1.4);
	}
	float a = clamp(mask * alpha_mult, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = mix(color_main, color_core, clamp(core, 0.0, 1.0)) * (1.15 + core * 0.35);
	ALPHA = a;
}
