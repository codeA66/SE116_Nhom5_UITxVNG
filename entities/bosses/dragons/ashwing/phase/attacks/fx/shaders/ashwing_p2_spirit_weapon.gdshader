shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled;

// Shader dùng chung P2-5 & P2-6:
// mode 0 = Thần khí gió trắng tinh lõi xoáy gió cyan cách điệu;
// mode 1 = Vết nứt mặt đất sau tia laser đuôi;
// mode 2 = Vòng xoáy Rasenshuriken trắng chói viền cyan.
uniform vec3 color_outer : source_color = vec3(0.08, 0.84, 0.92);
uniform vec3 color_body : source_color = vec3(0.45, 0.96, 1.0);
uniform vec3 color_core : source_color = vec3(0.98, 1.0, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float spin_speed = 4.2;
uniform float mode : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	if (mode < 0.5) {
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float rim = pow(max(1.0 - ndotv, 0.0001), 1.65);
		float swirl = smoothstep(0.32, 0.78, sin(UV.y * 16.0 + sin(UV.x * 10.0) * 1.4 - TIME * spin_speed) * 0.5 + 0.5);
		vec3 col = mix(color_core, color_body, swirl * 0.48 + rim * 0.35);
		col = mix(col, color_core, 0.45 * (1.0 - swirl));
		float a = clamp(alpha_mult, 0.0, 1.0);
		if (a < 0.02) {
			discard;
		}
		ALBEDO = col * (1.16 + rim * 0.25);
		ALPHA = a;
	} else if (mode < 1.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float jagged = sin(ang * 7.0 + sin(r * 14.0) * 1.35) * 0.5 + 0.5;
		float sub_jagged = sin(ang * 13.0 - r * 18.0) * 0.5 + 0.5;
		float crack_lines = smoothstep(0.68, 0.92, jagged) * (1.0 - smoothstep(0.25, 0.95, r));
		float thin_branches = smoothstep(0.76, 0.96, sub_jagged) * smoothstep(0.18, 0.55, r) * (1.0 - smoothstep(0.60, 0.98, r));
		float pit = 1.0 - smoothstep(0.06, 0.26, r);
		float glow = max(pit, max(crack_lines, thin_branches * 0.85));
		float a = clamp(glow * alpha_mult, 0.0, 1.0);
		if (a < 0.02) {
			discard;
		}
		vec3 dark_scar = vec3(0.06, 0.14, 0.18);
		vec3 cyan_seam = mix(color_outer, color_core, clamp(pit + crack_lines * 0.5, 0.0, 1.0)) * 1.25;
		ALBEDO = mix(dark_scar, cyan_seam, smoothstep(0.25, 0.85, glow));
		ALPHA = a;
	} else {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y + 0.0001, p.x);
		float spin = TIME * spin_speed;
		float shear_a = smoothstep(0.12, 0.78, sin(ang * 5.0 - r * 14.0 + spin) * 0.5 + 0.5);
		float shear_b = smoothstep(0.20, 0.85, sin(ang * 8.0 + r * 10.0 - spin * 1.4) * 0.5 + 0.5);
		float core_ball = 1.0 - smoothstep(0.12, 0.52, r);
		float wind_rings = (1.0 - smoothstep(0.02, 0.12, abs(r - 0.72))) * (0.55 + 0.45 * shear_b);
		float rim_ring = (1.0 - smoothstep(0.015, 0.09, abs(r - 0.92))) * (0.65 + 0.35 * shear_a);
		float body = max(core_ball, max(shear_a * (1.0 - smoothstep(0.45, 0.98, r)), max(wind_rings, rim_ring)));
		float a = clamp(body * (1.0 - smoothstep(0.90, 1.0, r)) * alpha_mult, 0.0, 1.0);
		if (a < 0.02) {
			discard;
		}
		vec3 col = mix(color_outer, color_body, clamp(body * 0.85, 0.0, 1.0));
		col = mix(col, color_core, clamp(core_ball * 1.15 + shear_a * 0.55 + rim_ring * 0.4, 0.0, 1.0));
		ALBEDO = col * (1.25 + core_ball * 0.45);
		ALPHA = a;
	}
}
