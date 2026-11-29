shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Shader dùng chung cho hiệu ứng gió Phase 1 V2:
// mode 0 = quả cầu gió xoáy; mode 1 = cột lốc xoáy phụ; mode 2 = dải lụa gió tách lớp cel-shaded sắc nét;
// mode 3 = dải lụa đuôi orb cong & bọc cánh; mode 4 = xung gió tán rỗng ruột.
uniform vec3 color_edge : source_color = vec3(0.38, 0.94, 0.98);
uniform vec3 color_core : source_color = vec3(1.0, 1.0, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float spin_speed = 7.0;
uniform float mode : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	float a = 0.0;
	float core = 0.5;
	if (mode < 0.5) {
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float fresnel = pow(max(1.0 - ndotv, 0.0001), 1.45);
		float swirl = smoothstep(0.18, 0.84, sin(UV.x * TAU * 3.0 - UV.y * 10.0 - TIME * spin_speed) * 0.5 + 0.5);
		a = clamp(max(ndotv * 0.62, fresnel * 0.98) * (0.68 + 0.32 * swirl), 0.0, 1.0);
		core = clamp(fresnel * 0.85 + swirl * 0.45, 0.0, 1.0);
	} else if (mode < 1.5) {
		float rise = clamp(1.0 - UV.y, 0.0, 1.0);
		float fade = smoothstep(0.0, 0.12, rise) * (1.0 - smoothstep(0.75, 1.0, rise));
		float bands = smoothstep(0.14, 0.74, sin(UV.x * TAU * 4.0 - rise * 14.0 - TIME * spin_speed) * 0.5 + 0.5);
		float streak = 0.50 + 0.50 * sin(UV.x * TAU * 8.0 + TIME * (spin_speed * 0.7));
		a = fade * (0.30 + 0.70 * bands * streak);
		core = clamp(bands * streak, 0.0, 1.0);
	} else if (mode < 2.5) {
		float cross_taper = 1.0 - smoothstep(0.42, 0.92, abs(UV.y * 2.0 - 1.0));
		float end_taper = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.50, 1.0, UV.x));
		float spine = smoothstep(0.28, 0.68, 1.0 - abs(UV.y - 0.36) * 2.3);
		float flow = 0.82 + 0.18 * smoothstep(-0.25, 0.35, sin(UV.x * 13.0 - TIME * spin_speed));
		float raw = cross_taper * end_taper * flow;
		a = smoothstep(0.14, 0.40, raw);
		core = clamp(spine * 0.92 + smoothstep(0.72, 0.96, raw) * 0.25, 0.0, 1.0);
	} else if (mode < 3.5) {
		float cross_taper = 1.0 - smoothstep(0.20, 0.92, abs(UV.y * 2.0 - 1.0));
		float length_taper = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.48, 1.0, UV.x));
		float wave = 0.72 + 0.28 * smoothstep(-0.2, 0.5, sin(UV.x * 16.0 - TIME * spin_speed));
		a = smoothstep(0.10, 0.36, cross_taper * length_taper * wave);
		core = clamp(cross_taper * wave * 1.1, 0.0, 1.0);
	} else {
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float rim = pow(max(1.0 - ndotv, 0.0001), 2.1);
		float spiral = smoothstep(0.28, 0.88, sin(UV.x * TAU * 5.0 - UV.y * 12.0 - TIME * (spin_speed * 1.6)) * 0.5 + 0.5);
		float equatorial = 1.0 - smoothstep(0.35, 0.98, abs(UV.y * 2.0 - 1.0));
		a = clamp(rim * 0.92 + spiral * equatorial * 0.42, 0.0, 1.0) * smoothstep(0.08, 0.85, spiral + rim);
		core = clamp(rim * 0.7 + spiral * 0.55, 0.0, 1.0);
	}
	a = clamp(a * alpha_mult, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	float glow = (mode > 1.5 && mode < 2.5) ? (1.18 + core * 0.24) : (1.10 + core * 0.28);
	ALBEDO = mix(color_edge, color_core, clamp(core, 0.0, 1.0)) * glow;
	ALPHA = a;
}
