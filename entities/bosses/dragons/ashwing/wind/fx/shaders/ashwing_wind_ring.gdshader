shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Vòng cảnh báo màu trắng rỗng hoàn toàn phần lõi bên trong (mode 0 = viền tròn mặt đất, mode 1 = dải gió trắng bốc lên quanh viền).
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	float a = 0.0;
	if (mode < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		// Lõi r < 0.74 rỗng tuyệt đối theo đúng yêu cầu để lộ nguyên mặt đá đấu trường bên trong.
		if (r < 0.74 || r > 1.0) {
			discard;
		}
		float angle = atan(p.y + 0.0001, p.x);
		float rim = 1.0 - smoothstep(0.015, 0.075, abs(r - 0.89));
		float outer_wisp = (1.0 - smoothstep(0.02, 0.09, abs(r - 0.94))) * smoothstep(-0.15, 0.75, sin(angle * 7.0 - TIME * 7.5));
		float wind_notches = 0.72 + 0.28 * sin(angle * 10.0 + TIME * 5.0);
		a = max(rim * wind_notches, outer_wisp * 0.85);
	} else {
		float rise = UV.y;
		float taper = smoothstep(0.0, 0.16, rise) * (1.0 - smoothstep(0.45, 1.0, rise));
		float streak = smoothstep(0.18, 0.86, sin(UV.x * TAU * 6.0 - rise * 9.0 - TIME * 8.5) * 0.5 + 0.5);
		a = taper * streak * (0.45 + 0.55 * progress);
	}
	a = clamp(a * alpha_mult, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = vec3(1.0, 1.0, 1.0);
	ALPHA = a;
}
