shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Tâm xoáy Cyclone ở ngực: tụ gió trắng-cyan khi nạp rồi bùng thành vòng xoáy bão rực ở giữa ngực.
uniform float opening : hint_range(0.0, 1.0) = 0.0;
uniform float surge : hint_range(0.0, 1.5) = 0.0;
uniform float settled : hint_range(0.0, 1.0) = 0.0;
uniform vec3 cyan_color : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 core_color : source_color = vec3(0.92, 1.0, 0.99);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float angle = atan(p.y + 0.0001, p.x);
	float spin_dir = mix(-1.0, 1.0, clamp(settled + surge, 0.0, 1.0));
	float spin = TIME * (5.2 + surge * 6.5) * spin_dir;
	float spiral_a = sin(angle * 3.0 - r * 11.5 + spin);
	float spiral_b = sin(angle * 2.0 + r * 7.5 - spin * 0.7);
	float arms = smoothstep(0.05, 0.72, mix(spiral_a, spiral_b, 0.35));

	float outer_fade = 1.0 - smoothstep(0.55, 0.98, r);
	float active_scale = mix(0.45, 1.0, max(settled, clamp(surge, 0.0, 1.0)));
	float vortex_core = 1.0 - smoothstep(0.06, 0.34 + surge * 0.22, r);
	float pinpoint = 1.0 - smoothstep(0.02, 0.16 + surge * 0.10, r);
	float halo_ring = (1.0 - smoothstep(0.03, 0.12, abs(r - (0.58 + 0.12 * sin(TIME * 4.0))))) * active_scale * 0.65;

	float density = max(arms * outer_fade * active_scale, max(vortex_core, halo_ring));
	float intensity = clamp(density * (0.45 + 0.55 * opening + surge * 0.55), 0.0, 1.0);
	if (intensity < 0.02) {
		discard;
	}
	vec3 col = mix(vec3(0.08, 0.84, 0.92), cyan_color, clamp(arms + 0.35, 0.0, 1.0));
	col = mix(col, core_color, clamp(vortex_core * 1.15 + surge * 0.35, 0.0, 1.0));
	col += vec3(0.5, 0.85, 0.88) * (pinpoint * (0.65 + surge * 0.9));
	ALBEDO = col;
	ALPHA = clamp(intensity * opening * 0.96, 0.0, 1.0);
}
