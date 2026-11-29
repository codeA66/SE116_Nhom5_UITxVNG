shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Tia beam gió & mũi laser gió V2 cel-shaded sắc nét:
// mode 0 = vỏ ngoài viền trắng rực + lõi xanh lam + các tia tốc độ lao thẳng;
// mode 1 = lõi laser gió / beam trắng chói sắc lẹm;
// mode 2 = dải xoắn ốc 3D trắng tinh quấn quanh tia.
uniform vec3 rim_white : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 core_cyan : source_color = vec3(0.36, 0.94, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float mode : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	float a = 0.0;
	vec3 col = rim_white;

	if (mode < 0.5) {
		vec3 n = normalize(NORMAL);
		vec3 v = normalize(VIEW);
		float ndotv = clamp(abs(dot(n, v)), 0.0, 1.0);
		float rim = smoothstep(0.24, 0.62, 1.0 - ndotv);
		float end_fade = smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		float ribs = smoothstep(0.45, 0.80, sin(UV.x * TAU * 8.0) * 0.5 + 0.5);
		float forward_streaks = smoothstep(0.30, 0.78, sin(UV.y * 34.0 - TIME * 28.0 + UV.x * 12.0) * 0.5 + 0.5);
		float white_rays = ribs * forward_streaks;
		col = mix(core_cyan, rim_white, clamp(rim * 0.92 + white_rays * 0.90, 0.0, 1.0)) * (1.26 + white_rays * 0.24);
		float body_alpha = mix(0.80, 1.0, clamp(rim + white_rays * 0.75, 0.0, 1.0));
		a = clamp(body_alpha * end_fade * alpha_mult, 0.0, 1.0);
	} else if (mode < 1.5) {
		vec3 n = normalize(NORMAL);
		vec3 v = normalize(VIEW);
		float ndotv = clamp(abs(dot(n, v)), 0.0, 1.0);
		float end_fade = smoothstep(0.0, 0.04, UV.y) * (1.0 - smoothstep(0.96, 1.0, UV.y));
		float pulse = 0.84 + 0.16 * smoothstep(-0.2, 0.5, sin(UV.y * 28.0 - TIME * 34.0));
		col = mix(core_cyan * 0.45 + vec3(0.55), rim_white, clamp(pow(max(ndotv, 0.0001), 0.60) * 0.88 + pulse * 0.25, 0.0, 1.0)) * 1.40;
		a = clamp(end_fade * (0.88 + 0.12 * ndotv) * alpha_mult, 0.0, 1.0);
	} else {
		float cross_w = 1.0 - smoothstep(0.28, 0.92, abs(UV.x * 2.0 - 1.0));
		float tip_fade = smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
		float pulse = 0.74 + 0.26 * smoothstep(-0.2, 0.5, sin(UV.y * 24.0 - TIME * 26.0));
		col = mix(core_cyan, rim_white, 0.90) * 1.36;
		a = clamp(smoothstep(0.14, 0.38, cross_w * tip_fade * pulse) * alpha_mult, 0.0, 1.0);
	}

	if (a < 0.02) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
