shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Shader đa chế độ phong cách ribbon năng lượng Phase 2 (cyan-mint rực + lõi trắng):
// mode 0 = Magic Circle nhiều tầng hoa văn hình học / cổ ngữ xoay;
// mode 1 = Vòng cảnh báo rỗng lõi Phase 2;
// mode 2 = Cổng trời gió xoáy Phase 2;
// mode 3 = Vách năng lượng lồng giam lục giác.
uniform vec3 color_outer : source_color = vec3(0.08, 0.84, 0.92);
uniform vec3 color_body : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 color_core : source_color = vec3(0.92, 1.0, 0.99);
uniform float alpha_mult : hint_range(0.0, 2.0) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float spin_speed = 1.2;
uniform float ring_seed = 0.0;
uniform float mode : hint_range(0.0, 3.0) = 0.0;

float star_poly(float r, float ang, float sides, float scale_r, float width) {
	float seg = TAU / sides;
	float d_ang = mod(ang, seg) - seg * 0.5;
	float poly_r = (cos(seg * 0.5) / max(cos(d_ang), 0.08)) * scale_r;
	return 1.0 - smoothstep(width * 0.35, width, abs(r - poly_r));
}

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	float a = 0.0;
	float core_w = 0.0;
	float body_w = 0.0;

	if (mode < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float base_ang = atan(p.y + 0.0001, p.x);
		float ang_a = base_ang + TIME * spin_speed + ring_seed * 1.35;
		float ang_b = base_ang - TIME * (spin_speed * 0.78) - ring_seed * 2.15;

		float ring_outer = 1.0 - smoothstep(0.012, 0.038, abs(r - 0.94));
		float ring_sub = 1.0 - smoothstep(0.010, 0.030, abs(r - 0.86));
		float ring_mid = 1.0 - smoothstep(0.012, 0.036, abs(r - 0.66));
		float ring_inner = 1.0 - smoothstep(0.012, 0.034, abs(r - 0.42));
		float ring_core = 1.0 - smoothstep(0.010, 0.032, abs(r - 0.24));

		float sides = mod(ring_seed, 2.0) < 0.5 ? 3.0 : 4.0;
		float poly_a = star_poly(r, ang_a, sides, 0.43, 0.034);
		float poly_b = star_poly(r, ang_a + PI / sides, sides, 0.43, 0.034);
		float hex_mid = star_poly(r, ang_b, 6.0, 0.67, 0.028);

		float rune_band = smoothstep(0.68, 0.73, r) * (1.0 - smoothstep(0.83, 0.87, r));
		float rune_glyph = smoothstep(0.28, 0.62, sin(ang_b * 24.0) * 0.5 + 0.5) * smoothstep(0.20, 0.72, sin(ang_a * 8.0 + 0.35) * 0.5 + 0.5);
		float inner_glyph = smoothstep(0.45, 0.50, r) * (1.0 - smoothstep(0.62, 0.66, r)) * smoothstep(0.35, 0.75, sin(ang_a * 18.0));
		float spokes = (1.0 - smoothstep(0.015, 0.055, abs(sin(ang_a * 3.0)))) * smoothstep(0.24, 0.30, r) * (1.0 - smoothstep(0.64, 0.70, r));
		float ambient_disc = (1.0 - smoothstep(0.25, 0.98, r)) * 0.14;

		float lines = max(max(ring_outer, ring_sub * 0.85), max(ring_mid, max(ring_inner, ring_core)));
		float stars = max(max(poly_a, poly_b), max(hex_mid * 0.88, spokes * 0.72));
		float runes = max(rune_band * rune_glyph * 0.90, inner_glyph * 0.65);

		float combined = max(lines, max(stars, runes));
		body_w = clamp(combined + ambient_disc, 0.0, 1.0);
		core_w = clamp(lines * 0.88 + stars * 0.78 + runes * 0.45, 0.0, 1.0);
		a = max(combined, ambient_disc) * (1.0 - smoothstep(0.95, 1.0, r));
	} else if (mode < 1.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r < 0.70 || r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float rim_a = 1.0 - smoothstep(0.014, 0.055, abs(r - 0.91));
		float rim_b = 1.0 - smoothstep(0.014, 0.052, abs(r - 0.80));
		float chevrons = smoothstep(0.35, 0.78, sin(ang * 6.0 - TIME * 4.5)) * smoothstep(0.73, 0.80, r) * (1.0 - smoothstep(0.92, 0.97, r));
		float outer_pulse = 0.65 + 0.35 * progress;
		body_w = max(rim_a, max(rim_b * 0.85, chevrons * 0.80));
		core_w = max(rim_a * 0.85, chevrons * 0.55);
		a = body_w * outer_pulse;
	} else if (mode < 2.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float spin = TIME * 6.0;
		float swirl_a = smoothstep(0.10, 0.76, sin(ang * 6.0 - r * 11.5 + spin));
		float swirl_b = smoothstep(0.18, 0.84, sin(ang * 3.0 + r * 7.0 - spin * 1.3));
		float hex_core = star_poly(r, ang - spin * 0.4, 6.0, 0.34, 0.06);
		float core_glow = 1.0 - smoothstep(0.04, 0.38, r);
		float ring_a = (1.0 - smoothstep(0.015, 0.09, abs(r - 0.82))) * (0.55 + 0.45 * swirl_b);
		float ring_b = (1.0 - smoothstep(0.015, 0.07, abs(r - 0.94))) * swirl_a;
		float vortex = swirl_a * (1.0 - smoothstep(0.35, 0.95, r));
		float density = max(max(core_glow, hex_core), max(vortex * 0.92, max(ring_a, ring_b))) * (1.0 - smoothstep(0.89, 1.0, r));
		body_w = clamp(density, 0.0, 1.0);
		core_w = clamp(core_glow * 0.95 + hex_core * 0.90 + ring_b * 0.55, 0.0, 1.0);
		a = clamp(density * 1.12, 0.0, 1.0);
	} else {
		float dist_center = abs(UV.x - 0.5) * 2.0;
		if (dist_center > progress) {
			discard;
		}
		float rail_bot = 1.0 - smoothstep(0.04, 0.16, UV.y);
		float rail_top = smoothstep(0.84, 0.96, UV.y);
		float edge_l = 1.0 - smoothstep(0.02, 0.08, UV.x);
		float edge_r = smoothstep(0.92, 0.98, UV.x);
		float wind_wave = smoothstep(0.18, 0.76, sin(UV.x * 16.0 - TIME * 9.5 + sin(UV.y * 8.0)) * 0.5 + 0.5);
		float lattice = smoothstep(0.35, 0.82, sin((UV.x * 6.0 + UV.y * 3.0) * PI - TIME * 4.5) * 0.5 + 0.5);
		float rails = max(max(rail_bot, rail_top), max(edge_l, edge_r));
		float curtain = (0.18 + 0.24 * wind_wave + 0.16 * lattice) * smoothstep(0.02, 0.22, UV.y) * (1.0 - smoothstep(0.78, 0.98, UV.y));
		body_w = clamp(max(rails, curtain * 1.35), 0.0, 1.0);
		core_w = clamp(rails * 0.92 + wind_wave * 0.35, 0.0, 1.0);
		a = clamp(max(rails * 0.95, curtain), 0.0, 1.0);
	}

	a = clamp(a * alpha_mult, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	vec3 col = mix(color_outer, color_body, clamp(body_w, 0.0, 1.0));
	col = mix(col, color_core, clamp(core_w, 0.0, 1.0));
	float glow = mode < 0.5 ? (1.15 + core_w * 0.30) : (1.18 + core_w * 0.34);
	ALBEDO = col * glow;
	ALPHA = a;
}
