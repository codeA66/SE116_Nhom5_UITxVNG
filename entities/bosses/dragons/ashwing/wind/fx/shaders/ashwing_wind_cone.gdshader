shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Shader V2 cel-shaded sắc nét cho Bite (0 = 3 tầng mũi lưỡi liềm, 1 = dải gió cong uốn lượn trong nón, 2 = luồng gió hằn sàn làm chậm)
// và Attack 3 (3 = lưỡi gió lưỡi liềm mảnh sắc lướt mặt sân, 4 = quạt tia tốc độ nối liền sau lưỡi gió).
uniform vec3 color_edge : source_color = vec3(0.30, 0.92, 1.0);
uniform vec3 color_core : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 arena_center = vec3(0.0, 0.0, 0.0);
uniform vec3 origin_world = vec3(0.0, 0.0, 0.0);
uniform float arena_radius = 15.05;
uniform float reveal_radius = 12.0;
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float mode : hint_range(0.0, 4.0) = 0.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	if (arena_radius > 0.5 && length(v_world_pos.xz - arena_center.xz) > arena_radius + 0.12) {
		discard;
	}
	float a = 0.0;
	float core = 0.5;
	float dist = length(v_world_pos.xz - origin_world.xz);

	if (mode < 0.5) {
		float side = abs(UV.x * 2.0 - 1.0);
		float horn_fade = 1.0 - smoothstep(0.76, 1.0, side);
		float inner_fill = smoothstep(0.06, 0.28, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		float white_crest = smoothstep(0.62, 0.88, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		float cel_body = max(inner_fill * 0.86, white_crest);
		a = smoothstep(0.16, 0.38, cel_body * horn_fade);
		core = clamp(white_crest * 1.12 + smoothstep(0.45, 0.68, UV.y) * 0.30, 0.0, 1.0);
	} else if (mode < 1.5) {
		if (dist > reveal_radius + 0.15 || dist < max(1.0, reveal_radius - 10.0)) {
			discard;
		}
		float side = abs(UV.x * 2.0 - 1.0);
		float border = 1.0 - smoothstep(0.84, 0.99, side);
		float border_line = smoothstep(0.86, 0.95, side) * (1.0 - smoothstep(0.96, 1.0, side));
		float u_warp = UV.x + 0.07 * sin(dist * 0.42 + UV.x * 7.0 - TIME * 4.5);
		float ribbons = smoothstep(0.45, 0.76, cos(u_warp * 15.0));
		float streak_dash = 0.42 + 0.58 * smoothstep(-0.35, 0.35, sin(dist * 0.78 - TIME * 15.0 + UV.x * 9.0));
		float trail_fade = smoothstep(0.0, 1.8, reveal_radius - dist) * (1.0 - smoothstep(5.5, 10.0, reveal_radius - dist));
		float crisp_lines = ribbons * streak_dash * border;
		a = max(crisp_lines * 0.88, border_line * 0.94) * trail_fade;
		core = clamp(ribbons * 0.82 + border_line * 0.95, 0.0, 1.0);
	} else if (mode < 2.5) {
		if (dist > reveal_radius - 0.35 || dist < 1.3) {
			discard;
		}
		float side = abs(UV.x * 2.0 - 1.0);
		float side_fade = 1.0 - smoothstep(0.72, 0.99, side);
		float u_curve = UV.x + 0.11 * sin(dist * 0.32 - TIME * 1.4 + UV.x * 5.0);
		float slip_lines = smoothstep(0.42, 0.72, cos(u_curve * 12.0));
		float long_dash = 0.35 + 0.65 * smoothstep(-0.30, 0.40, sin(dist * 0.65 - TIME * 2.4 + UV.x * 8.0));
		float head_soft = smoothstep(1.3, 2.4, dist) * (1.0 - smoothstep(reveal_radius - 1.6, reveal_radius - 0.35, dist));
		a = slip_lines * long_dash * side_fade * head_soft * 0.90;
		core = clamp(smoothstep(0.60, 0.86, cos(u_curve * 12.0)) * 0.85 + 0.20, 0.0, 1.0);
	} else if (mode < 3.5) {
		float side = abs(UV.x * 2.0 - 1.0);
		float horn_taper = 1.0 - smoothstep(0.74, 1.0, side);
		float body = smoothstep(0.08, 0.28, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		float razor_edge = smoothstep(0.64, 0.92, UV.y) * (1.0 - smoothstep(0.96, 1.0, UV.y));
		float streaks = 0.88 + 0.12 * sin(UV.x * 12.0 - TIME * 12.0);
		float cel = max(body * 0.86, razor_edge) * horn_taper * streaks;
		a = smoothstep(0.14, 0.36, cel);
		core = clamp(razor_edge * 1.12 + smoothstep(0.44, 0.66, UV.y) * 0.32, 0.0, 1.0);
	} else {
		float side = abs(UV.x * 2.0 - 1.0);
		float horn_fade = 1.0 - smoothstep(0.80, 1.0, side);
		float back_taper = smoothstep(0.0, 0.85, UV.y);
		float streaks = smoothstep(0.28, 0.76, cos((UV.x - 0.5) * 28.0) * 0.5 + 0.5);
		float flow = 0.55 + 0.45 * sin(UV.y * 14.0 + TIME * 22.0);
		float sheet = smoothstep(0.55, 0.98, UV.y) * 0.55;
		float raw = max(sheet, streaks * flow * back_taper) * horn_fade;
		a = smoothstep(0.08, 0.34, raw);
		core = clamp(streaks * back_taper * 0.85 + smoothstep(0.76, 0.98, UV.y) * 0.45, 0.0, 1.0);
	}
	a = clamp(a * alpha_mult, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	float boost = (mode > 1.5 && mode < 2.5) ? 1.15 : (1.12 + core * 0.20);
	ALBEDO = mix(color_edge, color_core, clamp(core, 0.0, 1.0)) * boost;
	ALPHA = a;
}
