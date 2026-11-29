shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Shader V2 cel-shaded cho lốc xoáy 15 cột Phase 1:
// mode 0 = lõi phễu xoáy cyan trong suốt có rãnh tối nổi chiều sâu; mode 1 = 3 dải xoắn gờ V trắng viền cyan rõ khe; mode 2 = xoáy hút gió cong sát sàn.
uniform vec3 color_outer : source_color = vec3(0.22, 0.78, 0.96);
uniform vec3 color_core : source_color = vec3(1.0, 1.0, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float spin_speed = 8.5;
uniform float phase_seed = 0.0;
uniform float mode : hint_range(0.0, 2.0) = 0.0;

void vertex() {
	if (mode < 1.5) {
		float y = clamp(VERTEX.y, 0.0, 1.0);
		float ang = TIME * spin_speed * (mode > 0.5 ? 1.18 : 1.0) + phase_seed;
		float c = cos(ang);
		float s = sin(ang);
		vec2 xz = vec2(VERTEX.x * c - VERTEX.z * s, VERTEX.x * s + VERTEX.z * c);
		float sway_x = sin(TIME * 7.2 + y * 5.0 + phase_seed) * 0.095 * y;
		float sway_z = cos(TIME * 6.4 + y * 4.5 + phase_seed * 0.7) * 0.095 * y;
		VERTEX = vec3(xz.x + sway_x, VERTEX.y, xz.y + sway_z);
	}
}

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	float a = 0.0;
	float core = 0.0;
	if (mode < 0.5) {
		float h = clamp(UV.y, 0.0, 1.0);
		float end_fade = smoothstep(0.0, 0.08, h) * (1.0 - smoothstep(0.84, 1.0, h));
		float spiral = smoothstep(0.28, 0.68, sin(UV.x * TAU * 3.0 - h * 13.0 - TIME * spin_speed) * 0.5 + 0.5);
		float streak = smoothstep(0.35, 0.78, sin(UV.x * TAU * 6.0 + h * 6.0 + TIME * (spin_speed * 0.55)) * 0.5 + 0.5);
		a = end_fade * (0.18 + 0.54 * spiral * (0.65 + 0.35 * streak));
		core = clamp(spiral * streak * 0.70 + (1.0 - h) * 0.18, 0.0, 1.0);
	} else if (mode < 1.5) {
		float cross_w = 1.0 - smoothstep(0.28, 0.84, abs(UV.y * 2.0 - 1.0));
		float tip = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
		float ridge = smoothstep(0.32, 0.72, 1.0 - abs(UV.y * 2.0 - 1.0));
		float shimmer = 0.86 + 0.14 * smoothstep(-0.2, 0.4, sin(UV.x * 20.0 - TIME * (spin_speed * 1.5) + phase_seed));
		a = smoothstep(0.14, 0.38, cross_w * tip * shimmer);
		core = clamp(ridge * 0.92 + shimmer * 0.18, 0.0, 1.0);
	} else {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0 || r < 0.14) {
			discard;
		}
		float angle = atan(p.y + 0.0001, p.x);
		float arms = smoothstep(0.32, 0.68, sin(angle * 3.0 - r * 10.5 - TIME * (spin_speed * 1.3) + phase_seed) * 0.5 + 0.5);
		float ring = (1.0 - smoothstep(0.02, 0.10, abs(r - 0.78))) * 0.88;
		float edge_fade = smoothstep(0.14, 0.28, r) * (1.0 - smoothstep(0.74, 1.0, r));
		a = smoothstep(0.14, 0.38, max(arms * edge_fade, ring));
		core = clamp(arms * 0.80 + ring * 0.70, 0.0, 1.0);
	}
	a = clamp(a * alpha_mult, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	float glow = (mode < 0.5) ? (0.92 + core * 0.16) : (1.04 + core * 0.14);
	ALBEDO = mix(color_outer, color_core, clamp(core, 0.0, 1.0)) * glow;
	ALPHA = a;
}
