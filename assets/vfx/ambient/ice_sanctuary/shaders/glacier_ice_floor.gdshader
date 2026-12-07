shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mặt sàn sông băng tối màu xanh-đen đậm với khe nứt trầm và lấp lánh dịu: giúp đòn băng sáng nổi rõ.
uniform vec4 ice_tint : source_color = vec4(0.14, 0.28, 0.46, 1.0);
uniform vec4 crack_deep_color : source_color = vec4(0.03, 0.08, 0.18, 1.0);
uniform vec4 crack_glow_color : source_color = vec4(0.10, 0.32, 0.50, 1.0);
uniform vec4 sparkle_color : source_color = vec4(0.78, 0.92, 1.00, 1.0);
uniform float vertex_color_weight : hint_range(0.0, 1.0) = 0.76;
uniform float crack_scale : hint_range(0.05, 1.5) = 0.24;
uniform float crack_strength : hint_range(0.0, 1.0) = 0.42;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.035;
uniform float fresnel_strength : hint_range(0.0, 1.5) = 0.16;
uniform float sparkle_density : hint_range(2.0, 32.0) = 18.0;
uniform float sparkle_strength : hint_range(0.0, 2.5) = 0.52;
uniform float base_roughness : hint_range(0.05, 0.8) = 0.34;
// Trạng thái mặt sàn Phase 2 (lam cobalt sâu hơn, mạch băng sắc hơn) & sóng đóng băng quét lan theo sóng âm biến hình.
uniform float phase2_frost_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec3 freeze_origin = vec3(0.0, 0.0, 0.0);
uniform float freeze_wave_radius : hint_range(0.0, 60.0) = 0.0;
uniform float freeze_wave_strength : hint_range(0.0, 2.0) = 0.0;
uniform float charge_dim : hint_range(0.0, 0.85) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_color;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Trả về khoảng cách tới rãnh nối giữa 2 ô Voronoi (x) và giá trị ngẫu nhiên ô (y) trong đúng 1 lượt 3x3 duy nhất.
vec2 voronoi_plate_fast(vec2 uv) {
	vec2 n = floor(uv);
	vec2 f = fract(uv);
	float d1 = 8.0;
	float d2 = 8.0;
	float cell_id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				cell_id = o.x;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), cell_id);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_color = COLOR.rgb;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec3 base_col = mix(ice_tint.rgb, v_color * ice_tint.rgb, vertex_color_weight);

	// 1 lượt Voronoi đa giác duy nhất (giảm ~55% ALU GPU so với 2 lượt Voronoi cũ) tách cả khe sâu lẫn mép nứt sắc gọn.
	vec2 deep_uv = wp * (crack_scale * 1.15) + normalize(VIEW.xz + vec2(0.001)) * 0.14;
	vec2 plate = voronoi_plate_fast(deep_uv + vec2(1.7, -2.3));
	float edge_d = plate.x;
	float plate_shade = (plate.y - 0.5) * 0.10;

	float deep_mask = (1.0 - smoothstep(0.015, 0.13, edge_d)) * crack_strength;
	float fine_mask = (1.0 - smoothstep(0.004, 0.032, edge_d)) * (crack_strength * 0.88);
	base_col *= (1.0 + plate_shade);
	// Phase 2 chuyển nền sàn sang lam cobalt sâu để giáp băng sáng & vệt cảnh báo đòn nổi bật rõ ở camera 38m.
	base_col = mix(base_col, base_col * vec3(0.66, 0.82, 1.12), phase2_frost_blend * 0.58);

	vec3 p2_crack_col = mix(crack_glow_color.rgb, vec3(0.14, 0.62, 1.0), phase2_frost_blend * 0.65);
	vec3 albedo = mix(base_col, crack_deep_color.rgb, deep_mask * 0.62);
	albedo = mix(albedo, p2_crack_col, fine_mask * mix(0.55, 0.78, phase2_frost_blend));

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.8);

	// Lấp lánh tinh thể băng thưa và dịu theo góc nhìn, không làm rối mặt sàn chiến đấu.
	vec2 cell = floor(wp * sparkle_density);
	vec2 rnd = hash22(cell);
	float view_spark = pow(max(0.0, sin(rnd.x * 19.0 + VIEW.x * 6.5 + VIEW.z * 5.0 + TIME * 1.1)), 12.0);
	float sparkle = step(0.84, rnd.y) * view_spark * sparkle_strength * mix(1.0, 1.85, phase2_frost_blend);

	// Sóng đóng băng tinh thể quét lan trên mặt sàn đồng bộ với vòng sóng âm 22m lúc Jarl nổ biến hình.
	float freeze_front = 0.0;
	float freeze_veins = 0.0;
	if (freeze_wave_strength > 0.001) {
		float d_frz = length(wp - freeze_origin.xz);
		freeze_front = exp(-pow((d_frz - freeze_wave_radius) / 1.55, 2.0)) * freeze_wave_strength;
		float trail_band = smoothstep(freeze_wave_radius + 0.6, freeze_wave_radius - 5.5, d_frz)
			* smoothstep(max(freeze_wave_radius - 13.5, -1.0), freeze_wave_radius - 2.0, d_frz);
		freeze_veins = (fine_mask * 1.55 + deep_mask * 0.45) * trail_band * freeze_wave_strength;
	}

	float dim_mul = 1.0 - charge_dim * 0.48;
	float eff_glow = mix(glow_strength, glow_strength + 0.095, phase2_frost_blend);
	ALBEDO = clamp((albedo + sparkle_color.rgb * sparkle * 0.18 + vec3(0.45, 0.88, 1.0) * freeze_front * 0.35) * dim_mul, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(base_roughness - phase2_frost_blend * 0.06 + deep_mask * 0.14 - sparkle * 0.10, 0.10, 0.70);
	METALLIC = 0.02 + phase2_frost_blend * 0.04;
	SPECULAR = 0.28 + phase2_frost_blend * 0.14;
	EMISSION = (base_col * (eff_glow * 0.40 + fresnel * fresnel_strength * mix(0.28, 0.48, phase2_frost_blend))
		+ p2_crack_col * (fine_mask * eff_glow * mix(1.10, 1.65, phase2_frost_blend))
		+ sparkle_color.rgb * (sparkle * 0.45)) * dim_mul
		+ vec3(0.32, 0.88, 1.0) * (freeze_front * 1.45 + freeze_veins * 1.25)
		+ vec3(0.92, 0.99, 1.0) * (freeze_front * freeze_front * 0.85);
}
