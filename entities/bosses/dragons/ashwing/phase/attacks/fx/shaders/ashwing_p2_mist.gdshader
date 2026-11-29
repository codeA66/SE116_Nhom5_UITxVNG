shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Sương mỏng thoảng vài vệt gió dài, và vòng cảnh báo trông như lỗ khoét thủng xuyên qua lớp sương.
uniform vec3 arena_center = vec3(0.0);
uniform float arena_radius = 15.0;
uniform float reveal_radius = 0.0;
uniform float alpha_mult : hint_range(0.0, 1.5) = 0.0;
uniform vec4 hole_0 = vec4(0.0, 0.0, 2.2, 0.0);
uniform vec4 hole_1 = vec4(0.0, 0.0, 2.2, 0.0);
uniform vec4 hole_2 = vec4(0.0, 0.0, 2.2, 0.0);
uniform vec4 hole_3 = vec4(0.0, 0.0, 2.2, 0.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float drifting_wisp(vec2 p, float row, float phase) {
	float along = p.x - TIME * 0.65 + phase;
	float wave = sin(along * 1.15 + p.x * 0.75) * 0.036;
	float d = abs(p.y - row - wave);
	float env = 1.0 - smoothstep(0.18, 0.82, abs(p.x + cos(phase) * 0.25));
	return (1.0 - smoothstep(0.002, 0.011, d)) * env;
}

vec2 hole_punch_and_rim(vec2 xz, vec4 h) {
	if (h.w <= 0.005) {
		return vec2(1.0, 0.0);
	}
	float d = length(xz - h.xy);
	float cut = smoothstep(h.z * 0.86, h.z * 1.04, d);
	float rim = (1.0 - smoothstep(0.04, 0.42, abs(d - h.z))) * h.w;
	return vec2(mix(1.0, cut, h.w), rim);
}

void fragment() {
	if (alpha_mult <= 0.005) {
		discard;
	}
	vec2 offset = world_pos.xz - arena_center.xz;
	float dist_c = length(offset);
	if (dist_c > arena_radius || dist_c > reveal_radius) {
		discard;
	}

	vec2 h0 = hole_punch_and_rim(world_pos.xz, hole_0);
	vec2 h1 = hole_punch_and_rim(world_pos.xz, hole_1);
	vec2 h2 = hole_punch_and_rim(world_pos.xz, hole_2);
	vec2 h3 = hole_punch_and_rim(world_pos.xz, hole_3);
	float mask_holes = h0.x * h1.x * h2.x * h3.x;
	if (mask_holes < 0.02) {
		discard;
	}
	float hole_rim = max(max(h0.y, h1.y), max(h2.y, h3.y));

	float edge_fade = (1.0 - smoothstep(arena_radius - 1.2, arena_radius, dist_c)) * (1.0 - smoothstep(max(reveal_radius - 1.4, 0.0), reveal_radius, dist_c));
	vec2 p = offset / max(arena_radius, 1.0);
	p.y += 0.16 * p.x;
	// Chỉ 3 dải gió mảnh thoảng ngang nhẹ nhàng để nền đấu trường luôn rõ ràng.
	float drift = max(drifting_wisp(p, -0.45, 0.4), max(drifting_wisp(p, 0.08, 2.5), drifting_wisp(p, 0.48, 4.9)));
	float fog_soft = 0.036 + 0.024 * sin(p.x * 5.2 - TIME * 0.42) * cos(p.y * 6.0 + TIME * 0.30);
	float a = (fog_soft + drift * 0.24 + hole_rim * 0.28) * mask_holes * edge_fade * alpha_mult;
	if (a < 0.006) {
		discard;
	}
	vec3 col = mix(vec3(0.58, 0.84, 0.96), vec3(0.88, 0.99, 1.0), max(drift, hole_rim));
	ALBEDO = col;
	EMISSION = col * (0.14 + max(drift, hole_rim) * 0.35);
	ALPHA = a;
}
