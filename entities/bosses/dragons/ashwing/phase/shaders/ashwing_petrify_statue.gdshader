shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

// Shader hóa đá tượng Ashwing ở cuối Phase 2:
// - Đá bò hữu cơ từ dưới chân lên đỉnh sừng trong lúc rồng đứng gầm bất động.
// - Khi hóa đá hoàn tất để lại vài vệt sáng Cyclone loé chạy ngẫu nhiên trên thân tượng đá.
uniform float base_y = 0.0;
uniform float top_y = 6.5;
uniform float petrify_progress : hint_range(0.0, 1.0) = 0.0;
uniform float is_glow_surface : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 bright_color : source_color = vec3(0.92, 1.0, 0.99);
uniform vec3 stone_color : source_color = vec3(0.32, 0.36, 0.40);
uniform vec3 stone_dark : source_color = vec3(0.16, 0.19, 0.22);

varying vec3 v_col;
varying vec3 v_world_pos;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

void vertex() {
	v_col = COLOR.rgb;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = clamp((v_world_pos.y - base_y) / max(top_y - base_y, 0.6), 0.0, 1.0);
	float rock_grain = noise3d(v_world_pos * 2.8);
	float fine_crack = noise3d(v_world_pos * 7.4 + vec3(2.1, -1.7, 3.3));
	float front_level = petrify_progress * 1.18 - 0.08 + (rock_grain - 0.5) * 0.14;
	float stone_mask = smoothstep(h - 0.05, h + 0.025, front_level);
	float edge_band = exp(-pow((h - front_level) / 0.042, 2.0)) * step(0.005, petrify_progress) * (1.0 - smoothstep(0.92, 1.0, petrify_progress));

	// Màu Phase 2 gốc trước khi biến thành tượng đá.
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 2.1);
	vec3 live_albedo = mix(v_col * vec3(0.95, 1.18, 1.34), rim_color, fresnel * 0.45);
	vec3 live_emit = rim_color * fresnel * 1.15;
	if (is_glow_surface > 0.5) {
		float is_eye = smoothstep(0.10, 0.30, v_col.r - v_col.b);
		vec3 eye_amber = vec3(1.0, 0.85, 0.42) * 1.75;
		vec3 cyan_g = mix(rim_color, bright_color, 0.45) * 1.25;
		live_albedo = mix(cyan_g, eye_amber, is_eye);
		live_emit = live_albedo * 0.75;
	}

	// Chất liệu đá tạc gió rạn nhẹ + vài vệt sáng Cyclone loé chạy ngẫu nhiên trên tượng đá.
	float chisel_crack = 1.0 - smoothstep(0.0, 0.075, abs(fine_crack - 0.50));
	vec3 carved_stone = mix(stone_color, stone_dark, clamp(rock_grain * 0.52 + chisel_crack * 0.58, 0.0, 1.0));
	carved_stone = mix(carved_stone, stone_color * 1.24, fresnel * 0.32);

	float vein_warp = v_world_pos.y * 1.85 + (v_world_pos.x - v_world_pos.z) * 1.25 + rock_grain * 2.4;
	float vein_line = 1.0 - smoothstep(0.0, 0.068, abs(sin(vein_warp)));
	vec3 cell = floor(v_world_pos * 0.82);
	float seed = hash31(cell);
	float spark_gate = step(0.62, seed);
	float flicker = pow(max(0.0, sin(TIME * (1.25 + seed * 1.9) + seed * 18.0 + v_world_pos.y * 0.7)), 6.0);
	float cyclone_streak = vein_line * spark_gate * flicker * stone_mask;

	ALBEDO = mix(live_albedo, carved_stone, stone_mask);
	vec3 streak_emit = mix(rim_color, bright_color, cyclone_streak * 0.7) * cyclone_streak * 1.85;
	vec3 edge_emit = mix(rim_color, bright_color, 0.65) * edge_band * 2.3;
	EMISSION = live_emit * (1.0 - stone_mask) + streak_emit + edge_emit;
	ROUGHNESS = mix(is_glow_surface > 0.5 ? 0.35 : 0.50, 0.92, stone_mask);
	SPECULAR = mix(0.35, 0.12, stone_mask);
}
