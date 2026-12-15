shader_type canvas_item;
render_mode blend_add;

// Hiệu ứng viền màn hình Phase 3: các dải lửa chảy chéo dữ dội quanh mép và 4 góc màn hình
// nhưng giữ khoảng ~62% vùng trung tâm hoàn toàn trong suốt để người chơi thấy rõ đường & đòn đánh.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

float _hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float _noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_hash(i), _hash(i + vec2(1.0, 0.0)), u.x),
		mix(_hash(i + vec2(0.0, 1.0)), _hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 centered = UV - vec2(0.5);
		// Mở rộng nhẹ theo chiều dọc khung 16:9 để cả 4 cạnh và 4 góc đều bắt vệt lửa rõ.
		vec2 scaled = centered * vec2(1.02, 1.18);
		float radial = length(scaled) * 2.0;
		float edge_mask = smoothstep(0.56, 1.06, radial);
		float corner_boost = smoothstep(0.76, 1.32, radial);

		// Vệt lửa chảy chéo + cuộn lên cao theo gió xoáy lò lửa.
		float flow_main = _noise(vec2(UV.x * 11.0 + UV.y * 5.0 - TIME * 4.2, UV.y * 2.4 + TIME * 5.2));
		float flow_tongues = _noise(vec2(UV.x * 19.0 - UV.y * 4.0 + TIME * 1.4, UV.y * 6.5 + TIME * 7.0));
		float flames = smoothstep(0.24, 0.82, flow_main * 0.62 + flow_tongues * 0.38);
		float sharp_streaks = smoothstep(0.58, 0.94, flow_main * flow_tongues * 1.8);

		// Tàn lửa vàng sáng bay vút ở viền ngoài & góc màn hình.
		float sparks = smoothstep(0.80, 0.96, _noise(vec2(UV.x * 28.0 + TIME * 2.4, UV.y * 14.0 + TIME * 8.2)));
		float flicker = 0.88 + 0.12 * sin(TIME * 8.5 + UV.x * 7.0 + UV.y * 4.0);

		vec3 crimson_ember = vec3(0.95, 0.14, 0.02);
		vec3 blaze_orange = vec3(1.0, 0.46, 0.04);
		vec3 molten_gold = vec3(1.0, 0.84, 0.24);
		vec3 fire_col = mix(crimson_ember, blaze_orange, flames);
		fire_col = mix(fire_col, molten_gold, clamp(sharp_streaks * 0.85 + sparks + corner_boost * 0.35, 0.0, 1.0));

		float alpha = (edge_mask * (0.28 + flames * 0.56 + sharp_streaks * 0.42) + corner_boost * (0.20 + sparks * 0.60)) * flicker * intensity;
		COLOR = vec4(fire_col, clamp(alpha, 0.0, 0.82));
	}
}
