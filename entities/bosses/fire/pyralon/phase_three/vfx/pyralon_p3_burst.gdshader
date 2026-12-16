shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

// Sóng năng lượng mặt trời dạng vành hào quang có răng cưa lửa xé tỏa tròn khi Pyralon bung sức mạnh Phase 3:
// viền ngoài nhấp nhô răng lửa, phía trong kéo vệt tia nắng, mở rỗng ở tâm để giữ rõ hình hài boss.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float energy_boost : hint_range(0.5, 3.0) = 1.25;

float _hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float _noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_hash2(i), _hash2(i + vec2(1.0, 0.0)), u.x),
		mix(_hash2(i + vec2(0.0, 1.0)), _hash2(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float ang = UV.x * 6.2831853;
	vec2 dir = vec2(cos(ang), sin(ang));
	float rt = UV.y;

	// Nhiễu liên tục theo vòng tròn không lộ mí nối (seam-free).
	float n_jagged = _noise2(dir * 5.2 + vec2(TIME * 1.6, -progress * 3.8));
	float n_streaks = _noise2(dir * 13.0 + vec2(rt * 3.5 - progress * 5.5, TIME * 2.2));
	float rays = n_jagged * 0.56 + n_streaks * 0.44;

	// Xén rìa ngoài theo răng lửa bất đối xứng, rồi làm mềm sạch cả mép trong & mép ngoài (alpha = 0 ở 0.0 và 1.0).
	float eroded_rt = rt + (rays - 0.5) * 0.24;
	float outer_feather = 1.0 - smoothstep(0.76, 0.99, rt);
	float inner_feather = smoothstep(0.04, 0.42, eroded_rt);
	float shock_crest = exp(-pow((eroded_rt - 0.72) / 0.13, 2.0));
	float tail_streaks = smoothstep(0.18, 0.72, eroded_rt) * smoothstep(0.26, 0.86, n_streaks) * 0.78;

	float body = clamp(shock_crest * 1.1 + tail_streaks, 0.0, 1.0) * outer_feather * inner_feather;
	float life_fade = (1.0 - smoothstep(0.36, 1.0, progress)) * smoothstep(0.0, 0.08, progress + 0.04);

	vec3 solar_amber = vec3(1.0, 0.36, 0.03);
	vec3 solar_gold = vec3(1.0, 0.78, 0.16);
	vec3 crest_white = vec3(1.0, 0.96, 0.72);
	vec3 col = mix(solar_amber, solar_gold, clamp(tail_streaks + shock_crest * 0.55, 0.0, 1.0));
	col = mix(col, crest_white, clamp(shock_crest * (1.05 - progress * 0.35), 0.0, 1.0));

	ALBEDO = col * energy_boost;
	ALPHA = clamp(body * life_fade * 0.82, 0.0, 0.88);
}
