shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Shader tan vỡ băng tinh thể Voronoi theo chiều cao World Y cho toàn thân & 12 phụ kiện Phase 2 của Frostguard Jarl.
// - dissolve_progress 0 -> 1: cắt tan từ đỉnh sừng xuống bàn chân (Head-to-Toe Ice Shatter Vanish).
// - dissolve_progress 1 -> 0: tái kết tinh ngược từ ấn cổ tự dưới chân lên đỉnh sừng (Glacial Blink Reform).
// - material_mode: 0 = giáp/tinh thể băng sapphire, 1 = lông/thân dùng vertex color sRGB, 2 = khố hoàng gia/cổ tự dùng albedo_tint.

uniform int material_mode = 0;
uniform float dissolve_progress : hint_range(0.0, 1.0) = 0.0;
uniform float boss_origin_y = 0.0;
uniform float boss_height = 4.65;
uniform float edge_width : hint_range(0.02, 0.35) = 0.085;
uniform float frost_zone_width : hint_range(0.05, 0.65) = 0.30;
uniform float voronoi_scale : hint_range(0.8, 6.0) = 2.55;
uniform float fracture_jitter : hint_range(0.0, 0.35) = 0.17;
uniform float frontier_emission : hint_range(0.5, 10.0) = 2.15;

uniform vec4 albedo_tint : source_color = vec4(0.92, 0.96, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.22, 0.66, 1.0);
uniform vec4 core_color : source_color = vec4(0.18, 0.76, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.94, 0.99, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 4.0) = 0.72;
uniform float sparkle_strength : hint_range(0.0, 4.0) = 1.85;
uniform float roughness_value : hint_range(0.04, 0.8) = 0.09;
uniform float metallic_value : hint_range(0.0, 0.5) = 0.12;

varying vec3 v_world_pos;
varying vec3 v_local_pos;
varying vec3 v_color;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Trả về vec2(khoảng cách tới biên mảnh Voronoi, giá trị ngẫu nhiên riêng từng mảnh tinh thể).
vec2 voronoi_crystal(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float md1 = 8.0;
	float md2 = 8.0;
	float cell_hash = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md1) {
				md2 = md1;
				md1 = d;
				cell_hash = o.x * 0.62 + o.y * 0.38;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return vec2(sqrt(md2) - sqrt(md1), cell_hash);
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_color = COLOR.rgb;
}

void fragment() {
	float h = clamp((v_world_pos.y - boss_origin_y) / max(boss_height, 0.25), 0.0, 1.0);
	vec2 crys_uv = vec2(v_world_pos.x * 0.88 + v_world_pos.z * 0.68, v_world_pos.y - boss_origin_y) * voronoi_scale;
	vec2 vor = voronoi_crystal(crys_uv);
	float cell_edge = vor.x;
	float cell_id = vor.y;

	// Mảnh đa giác Voronoi vỡ lệch nhịp tự nhiên như băng pha lê nứt mảng (không tạo mặt cắt phẳng cứng).
	float shard_offset = cell_id * fracture_jitter + (1.0 - clamp(cell_edge * 2.2, 0.0, 1.0)) * 0.055;
	float cut_limit = mix(1.0 + edge_width + fracture_jitter + 0.08, -edge_width - 0.06, dissolve_progress);
	float dist_below_cut = cut_limit - (h + shard_offset);

	if (dissolve_progress > 0.001 && dist_below_cut < 0.0) {
		discard;
	}

	vec3 nrm = normalize(NORMAL);
	if (!FRONT_FACING) {
		nrm = -nrm;
	}
	vec3 view_dir = normalize(VIEW);
	float ndotv = clamp(dot(nrm, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.05);

	// Ranh giới cắt kim cương chói sắc & dải đóng băng lan trước mặt phẳng vỡ.
	float active_dissolve = smoothstep(0.0, 0.04, dissolve_progress);
	float frontier = (1.0 - smoothstep(0.0, edge_width, max(dist_below_cut, 0.0))) * active_dissolve;
	float frost_spread = (1.0 - smoothstep(0.0, frost_zone_width, max(dist_below_cut, 0.0))) * active_dissolve;
	float crack_vein = (1.0 - smoothstep(0.015, 0.13, cell_edge)) * frost_spread;

	vec3 ice_base = mix(deep_color.rgb, core_color.rgb, clamp(h * 0.65 + 0.22, 0.0, 1.0));
	ice_base = mix(ice_base, edge_color.rgb, clamp(fresnel * 0.72, 0.0, 1.0));

	vec3 base_albedo = ice_base;
	float base_rough = roughness_value;
	float base_metal = metallic_value;
	float base_emit_scale = emission_strength;

	if (material_mode == 1) {
		// Lông gấu & chi tiết hữu cơ: đọc đúng vertex color sRGB rồi đóng băng giòn dần ngay trước mặt phẳng tan vỡ.
		vec3 fur_linear = pow(max(v_color, vec3(0.0)), vec3(2.2)) * albedo_tint.rgb;
		base_albedo = mix(fur_linear, mix(ice_base, edge_color.rgb, 0.35), clamp(frost_spread * 0.86, 0.0, 1.0));
		base_rough = mix(0.68, 0.10, frost_spread);
		base_metal = mix(0.0, 0.12, frost_spread);
		base_emit_scale = mix(0.05, 0.78, frost_spread);
	} else if (material_mode == 2) {
		// Khố hoàng gia & cổ tự: giữ sắc vải/cổ tự rồi kết tinh thành pha lê sáng trước khi bung vỡ.
		base_albedo = mix(albedo_tint.rgb, ice_base, clamp(frost_spread * 0.82, 0.0, 1.0));
		base_rough = mix(0.42, 0.10, frost_spread);
		base_metal = mix(0.14, 0.12, frost_spread);
		base_emit_scale = mix(0.32, 0.92, frost_spread);
	}

	// Mặt cắt bên trong khối băng hiện lõi sapphire đậm + viền phát sáng giúp thân gấu như khối pha lê rỗng vỡ vụn.
	if (!FRONT_FACING) {
		base_albedo = mix(deep_color.rgb * 0.75, core_color.rgb, clamp(fresnel * 0.8 + frontier, 0.0, 1.0));
		base_rough = 0.08;
		base_emit_scale = max(base_emit_scale, 0.95);
	}

	// Hạt lấp lánh kim cương mảnh trên bề mặt băng & dọc mép cắt.
	vec2 sp_coord = crys_uv * 3.8 + view_dir.xy * 1.4;
	vec2 sp_cell = floor(sp_coord);
	vec2 sp_h = hash22(sp_cell);
	vec2 sp_off = fract(sp_coord) - (0.22 + sp_h * 0.56);
	float sp_dot = 1.0 - smoothstep(0.02, 0.22, abs(sp_off.x) + abs(sp_off.y));
	float sp_twinkle = pow(0.5 + 0.5 * sin(TIME * (4.2 + sp_h.x * 4.5) + sp_h.y * TAU), 8.0);
	float sparkle = step(0.66, sp_h.x) * sp_dot * sp_twinkle * sparkle_strength * (0.45 + 0.85 * fresnel + frontier * 1.6);

	ALBEDO = mix(base_albedo, edge_color.rgb, clamp(frontier * 0.75 + crack_vein * 0.45, 0.0, 1.0));
	ROUGHNESS = base_rough;
	METALLIC = base_metal;
	SPECULAR = 0.88;

	vec3 rim_col = mix(core_color.rgb, edge_color.rgb, clamp(fresnel * 0.80 + frontier * 0.50, 0.0, 1.0));
	vec3 frontier_col = mix(core_color.rgb, edge_color.rgb, clamp(frontier * 0.85, 0.0, 1.0));
	EMISSION = rim_col * (base_emit_scale * (0.18 + fresnel * 1.45))
		+ frontier_col * (frontier * frontier * frontier_emission)
		+ mix(core_color.rgb, edge_color.rgb, 0.72) * (crack_vein * 1.15 + sparkle * 0.85);
}
