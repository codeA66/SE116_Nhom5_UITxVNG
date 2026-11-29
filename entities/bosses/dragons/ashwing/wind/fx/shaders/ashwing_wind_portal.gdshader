shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Cổng gió trắng nằm ngang 180° trên đầu rồng: lõi xoáy trắng sắc nét + nhiều cánh gió xoay mạnh quanh vành.
uniform float alpha_mult : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float angle = atan(p.y + 0.0001, p.x);
	float spin = TIME * 5.6;
	float swirl_a = smoothstep(0.08, 0.72, sin(angle * 4.0 - r * 12.0 + spin));
	float swirl_b = smoothstep(0.18, 0.88, sin(angle * 6.0 + r * 7.5 - spin * 1.35));
	float core = 1.0 - smoothstep(0.08, 0.44, r);
	float mid_vortex = swirl_a * (1.0 - smoothstep(0.42, 0.94, r));
	float outer_ring = (1.0 - smoothstep(0.015, 0.11, abs(r - 0.80))) * (0.55 + 0.45 * swirl_b);
	float rim_ring = (1.0 - smoothstep(0.015, 0.08, abs(r - 0.93))) * swirl_b;
	float density = max(max(core, mid_vortex * 0.95), max(outer_ring * 0.95, rim_ring)) * (1.0 - smoothstep(0.88, 1.0, r));
	float a = clamp(density * alpha_mult * 1.15, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	vec3 col = mix(vec3(0.68, 0.96, 1.0), vec3(1.0, 1.0, 1.0), clamp(core * 1.1 + mid_vortex * 0.75 + outer_ring * 0.5, 0.0, 1.0));
	ALBEDO = col * 1.20;
	ALPHA = a;
}
