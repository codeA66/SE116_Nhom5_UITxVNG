shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader băng tinh thể sâu đa tầng cho vũ khí & cụm gai băng của Frostguard Jarl.
// Tránh kiểu phát sáng đều gây "nhựa": lõi sapphire thẫm + mạch phản chiếu ngầm + cạnh Fresnel băng sắc + vết rạn vỡ.
uniform vec4 deep_color : source_color = vec4(0.015, 0.11, 0.38, 1.0);
uniform vec4 core_color : source_color = vec4(0.09, 0.54, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.84, 0.98, 1.0, 1.0);
uniform float vertex_color_weight : hint_range(0.0, 1.0) = 0.62;
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.8;
uniform float fresnel_strength : hint_range(0.0, 3.0) = 1.45;
uniform float emission_strength : hint_range(0.0, 8.0) = 0.42;
uniform float glow_boost : hint_range(0.0, 6.0) = 0.0;
uniform float crack_intensity : hint_range(0.0, 1.0) = 0.0;
// 0 = vết rạn trắng-xanh băng vỡ (dao/gai); 1 = vết nứt hơi nóng cam khi khiên bị lửa phá.
uniform float crack_heat : hint_range(0.0, 1.0) = 0.0;
uniform float shimmer_speed : hint_range(0.0, 5.0) = 1.8;
uniform float shimmer_amount : hint_range(0.0, 0.5) = 0.18;
// Hiệu ứng lấp lánh tinh thể kim cương theo góc nhìn & hơi tỏa sáng nhẹ (bật riêng trên Khiên / Tia băng).
uniform float sparkle_strength : hint_range(0.0, 4.0) = 0.0;
uniform float aura_pulse : hint_range(0.0, 2.0) = 0.0;
uniform float roughness_value : hint_range(0.04, 0.6) = 0.11;
uniform float metallic_value : hint_range(0.0, 0.5) = 0.06;
// Tiến trình kết tinh (0 = ẩn, 1 = hoàn chỉnh)
uniform float conjure_progress : hint_range(0.0, 1.0) = 1.0;
uniform float conjure_min_y = -0.62;
uniform float conjure_max_y = 1.60;
uniform float conjure_edge_width : hint_range(0.02, 0.4) = 0.14;
// Ngưỡng cắt theo độ cao thế giới Y (mặc định 9999 = tắt; Đại Kiếm Trời Giáng dùng để lộ mũi trồi xuống từ Pháp Trận trên không).
uniform float world_clip_max_y = 9999.0;

varying vec3 v_local_pos;
varying vec3 v_color;
varying float v_world_y;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Khoảng cách biên Voronoi 2D cho vết nứt pha lê & rìa kết tinh hữu cơ (không bị lưới ô vuông).
float voronoi_crack(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md1) {
				md2 = md1;
				md1 = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return sqrt(md2) - sqrt(md1);
}

void vertex() {
	v_local_pos = VERTEX;
	v_color = COLOR.rgb;
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (v_world_y > world_clip_max_y) {
		discard;
	}
	float portal_seam = (world_clip_max_y < 9000.0) ? (1.0 - smoothstep(0.0, 0.55, world_clip_max_y - v_world_y)) : 0.0;
	float height_span = max(conjure_max_y - conjure_min_y, 0.01);
	float height_t = clamp((v_local_pos.y - conjure_min_y) / height_span, 0.0, 1.0);

	vec2 crys_uv = vec2(v_local_pos.x + v_local_pos.z * 0.72, v_local_pos.y) * 4.2;
	float cell_edge = voronoi_crack(crys_uv);
	float reveal_limit = conjure_progress * (1.0 + conjure_edge_width) - (1.0 - clamp(cell_edge, 0.0, 1.0)) * 0.11;
	if (conjure_progress < 0.999 && height_t > reveal_limit) {
		discard;
	}

	vec3 nrm = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float ndotv = clamp(dot(nrm, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// Mạch khúc xạ ngầm trượt nhẹ theo góc camera tạo chiều sâu pha lê thay vì khối đục nhựa.
	vec2 parallax_uv = crys_uv * 1.15 - vec2(view_dir.x, view_dir.y) * 0.28;
	float inner_vein = 1.0 - smoothstep(0.02, 0.16, voronoi_crack(parallax_uv));
	float depth_core = smoothstep(0.25, 0.92, ndotv);

	// Chuyển sắc: chân/lõi sapphire thẫm -> thân xanh điện -> cạnh vát tuyết trắng.
	vec3 base_grad = mix(deep_color.rgb, core_color.rgb, clamp(height_t * 0.72 + 0.18, 0.0, 1.0));
	vec3 painted_ice = mix(base_grad, v_color, vertex_color_weight);
	// Tạo độ thẫm lõi ở góc nhìn trực diện để nổi tương phản với viền Fresnel sáng gắt.
	painted_ice = mix(painted_ice, painted_ice * vec3(0.46, 0.66, 0.92), depth_core * 0.34);
	painted_ice = mix(painted_ice, core_color.rgb * 1.25, inner_vein * (0.28 + height_t * 0.25));

	// Vệt lóe sắc trên mặt vát tinh thể (glint lạnh) + điểm sao lấp lánh kim cương nhỏ khi bật sparkle_strength.
	vec3 key_ref = normalize(vec3(0.32, 0.86, 0.40));
	float ice_glint = pow(max(dot(reflect(-view_dir, nrm), key_ref), 0.0), 22.0);
	float shimmer = 0.5 + 0.5 * sin(TIME * shimmer_speed + v_local_pos.y * 5.8 + v_local_pos.x * 3.4);
	float sparkle = 0.0;
	if (sparkle_strength > 0.001) {
		// Hai lớp điểm sao kim cương siêu mịn (tránh ô vuông cứng) lấp lánh theo góc nhìn trên mặt vát tinh thể.
		vec2 sp_coord_a = crys_uv * 5.2 + view_dir.xy * 1.3;
		vec2 sp_cell_a = floor(sp_coord_a);
		vec2 sp_h_a = hash22(sp_cell_a);
		vec2 sp_off_a = fract(sp_coord_a) - (0.22 + sp_h_a * 0.56);
		float sp_dot_a = 1.0 - smoothstep(0.03, 0.24, abs(sp_off_a.x) + abs(sp_off_a.y));
		float sp_twinkle_a = pow(0.5 + 0.5 * sin(TIME * (3.6 + sp_h_a.x * 4.5) + sp_h_a.y * TAU), 9.0);
		float sp_mask_a = step(0.68, sp_h_a.x) * sp_dot_a * sp_twinkle_a;

		vec2 sp_coord_b = crys_uv * 8.4 + vec2(3.7, 9.1) - view_dir.zy * 1.7;
		vec2 sp_cell_b = floor(sp_coord_b);
		vec2 sp_h_b = hash22(sp_cell_b);
		vec2 sp_off_b = fract(sp_coord_b) - (0.20 + sp_h_b * 0.60);
		float sp_dot_b = 1.0 - smoothstep(0.02, 0.22, length(sp_off_b));
		float sp_twinkle_b = pow(0.5 + 0.5 * sin(TIME * (5.2 + sp_h_b.y * 5.0) + sp_h_b.x * TAU), 10.0);
		float sp_mask_b = step(0.74, sp_h_b.y) * sp_dot_b * sp_twinkle_b;

		float breath = 0.72 + 0.28 * sin(TIME * 2.6 + v_local_pos.y * 2.4);
		sparkle = (sp_mask_a * 1.35 + sp_mask_b * 1.65) * sparkle_strength * (0.55 + 0.65 * fresnel + ice_glint)
			+ aura_pulse * breath * (0.12 + 0.36 * fresnel + inner_vein * 0.28);
	}

	float frontier = 0.0;
	if (conjure_progress < 0.999) {
		frontier = 1.0 - smoothstep(0.0, conjure_edge_width, max(reveal_limit - height_t, 0.0));
	}

	// Mạng vết rạn Voronoi sắc nét khi sắp vỡ băng hoặc bị lửa phá khiên.
	float crack_mask = (1.0 - smoothstep(0.015, 0.11, voronoi_crack(crys_uv * 1.65))) * crack_intensity;
	vec3 crack_col = mix(vec3(0.86, 0.98, 1.0) * 2.6, vec3(1.0, 0.56, 0.22) * 2.1, crack_heat);

	vec3 final_albedo = mix(painted_ice, edge_color.rgb, clamp(fresnel * 0.76 + ice_glint * 0.45, 0.0, 1.0));
	ALBEDO = mix(final_albedo, vec3(0.02, 0.10, 0.28), crack_mask * 0.65);
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	SPECULAR = 0.86;

	// Emission tập trung mạnh ở viền Fresnel, mạch ngầm & lưỡi sắc thay vì phủ đều toàn thân.
	float edge_emit = fresnel * fresnel_strength + inner_vein * 0.32 + ice_glint * 0.85 + shimmer * shimmer_amount;
	vec3 rim_tint = mix(core_color.rgb, edge_color.rgb, clamp(fresnel * 0.85 + ice_glint * 0.5, 0.0, 1.0));
	EMISSION = rim_tint * ((emission_strength + glow_boost) * (0.18 + edge_emit))
		+ mix(core_color.rgb, edge_color.rgb, 0.78) * sparkle
		+ edge_color.rgb * frontier * 2.8
		+ mix(core_color.rgb, edge_color.rgb, 0.85) * portal_seam * 3.4
		+ crack_col * crack_mask * 1.45;
}
