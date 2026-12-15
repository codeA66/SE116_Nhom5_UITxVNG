shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Dải cảnh báo hình quạt đặt phẳng trước mặt Voi ngay trước nhịp quật vòi Phase 2.
// Dùng tọa độ local XZ của PlaneMesh: +Z (local_xz.y > 0) luôn hướng thẳng về phía trước voi.
uniform float arc_radians = 2.87979;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float locked : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.78;
uniform float clock = 0.0;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz);
	float half_arc = max(arc_radians * 0.5, 0.05);
	// +Z là trục tiến (ang = 0); |ang| <= half_arc nằm trong tầm quét.
	float ang = atan(local_xz.x, local_xz.y);
	float abs_ang = abs(ang);

	if (r > 1.0 || r < 0.14 || abs_ang > half_arc) {
		discard;
	}

	float side_dist = half_arc - abs_ang;
	float side_edge = 1.0 - smoothstep(0.0, 0.065, side_dist);
	float outer_edge = smoothstep(0.92, 0.99, r);
	float inner_edge = 1.0 - smoothstep(0.14, 0.21, r);

	float charge_front = mix(0.20, 0.985, clamp(progress, 0.0, 1.0));
	float sweep_fill = 1.0 - smoothstep(charge_front - 0.10, charge_front + 0.02, r);
	float sweep_rim = smoothstep(0.07, 0.0, abs(r - charge_front));

	// Gợn sóng nhiệt lan ra theo tầm quét khi sắp khóa đòn.
	float ripple = sin(r * 24.0 - clock * 11.0) * 0.5 + 0.5;
	float pulse = 0.88 + 0.12 * sin(clock * 28.0) * locked;

	vec3 deep_molten = vec3(0.95, 0.16, 0.01);
	vec3 molten_amber = vec3(1.35, 0.46, 0.03);
	vec3 rim_gold = vec3(1.75, 1.08, 0.16);
	vec3 lock_edge = vec3(2.15, 1.68, 0.62);

	float border_mask = clamp(side_edge + outer_edge, 0.0, 1.0);
	vec3 col = mix(deep_molten, molten_amber, clamp(sweep_fill * 0.65 + ripple * 0.30, 0.0, 1.0));
	col = mix(col, rim_gold, clamp(sweep_rim * 0.85 + border_mask * 0.85, 0.0, 1.0));
	col = mix(col, lock_edge, clamp(locked * (border_mask * 0.85 + sweep_rim * 0.65 + outer_edge * 0.35), 0.0, 1.0));
	col *= pulse;

	float body_a = mix(0.11, 0.24, sweep_fill) + sweep_rim * 0.24 + ripple * 0.06 * sweep_fill;
	float border_a = (side_edge * 0.90 + outer_edge * 1.15 + inner_edge * 0.35) * mix(0.68, 1.0, locked);
	float alpha = clamp((body_a + border_a) * opacity, 0.0, 0.94);
	alpha *= smoothstep(1.0, 0.985, r);

	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
