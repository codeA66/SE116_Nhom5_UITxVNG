shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader Cube Băng Pha Lê Trong Suốt Lấp Lánh cho đòn Phong Ấn Băng Phase 2 (Compatibility/WebGL-safe).
// Dùng chung cho cả 8 khối cube băng xoay 3 tầng độ cao & Khối Cube Phong Ấn bọc ngoài Foxy:
// - Lõi trong suốt thấy rõ Foxy bên trong (base_alpha), viền Fresnel cyan-trắng bén lạnh + cạnh vát sắc sáng;
// - Mạch khúc xạ Voronoi trượt theo góc nhìn tạo chiều sâu pha lê thật;
// - 2 tầng sao kim cương lấp lánh (sparkle) nhấp nháy theo góc quay của từng khối cube;
// - Vết rạn Voronoi phát sáng khi nhấn chuột trái (crack_intensity) và ánh nóng hơi nước khi bị Lửa phá (crack_heat).
uniform vec4 deep_sapphire : source_color = vec4(0.03, 0.20, 0.62, 1.0);
uniform vec4 crystal_cyan : source_color = vec4(0.24, 0.84, 1.0, 1.0);
uniform vec4 edge_white : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform float base_alpha : hint_range(0.12, 0.95) = 0.52;
uniform float fresnel_power : hint_range(0.8, 5.5) = 2.35;
uniform float edge_bevel_glow : hint_range(0.0, 2.5) = 1.15;
uniform float sparkle_strength : hint_range(0.0, 5.0) = 2.65;
uniform float emission_strength : hint_range(0.0, 4.0) = 0.68;
uniform float flash_boost : hint_range(0.0, 3.5) = 0.0;
uniform float crack_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float crack_heat : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

varying vec3 v_local_pos;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float voronoi_edge(vec2 x) {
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
}

void fragment() {
	if (fade <= 0.005) {
		discard;
	}
	vec3 nrm = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float ndotv = clamp(dot(nrm, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// Tọa độ bề mặt pha lê theo 3 chiều cục bộ của khối lập phương vát cạnh (unit cube [-0.5..0.5]).
	vec3 ap = abs(v_local_pos);
	// Phát hiện 12 cạnh vát của khối lập phương: tại cạnh thì 2 trục cùng tiến sát biên 0.5.
	float edge_xy = min(ap.x, ap.y);
	float edge_yz = min(ap.y, ap.z);
	float edge_xz = min(ap.x, ap.z);
	float edge_max = max(edge_xy, max(edge_yz, edge_xz));
	float bevel_rim = smoothstep(0.35, 0.485, edge_max);

	// Mạch khúc xạ pha lê ngầm trượt theo góc nhìn tạo cảm giác khối băng đặc trong suốt.
	vec2 crys_uv = vec2(v_local_pos.x + v_local_pos.z * 0.78, v_local_pos.y + v_local_pos.z * 0.41) * 3.4 + vec2(seed, seed * 0.63);
	vec2 parallax_uv = crys_uv * 1.25 - view_dir.xy * 0.34;
	float inner_vein = 1.0 - smoothstep(0.018, 0.14, voronoi_edge(parallax_uv));
	float ice_frost = 1.0 - smoothstep(0.05, 0.32, voronoi_edge(crys_uv * 0.95));

	// Phản chiếu sắc lạnh & 2 tầng sao kim cương 4 cánh lấp lánh liên tục khi cube xoay.
	vec3 key_ref = normalize(vec3(0.36, 0.88, 0.42));
	float spec_glint = pow(max(dot(reflect(-view_dir, nrm), key_ref), 0.0), 28.0);
	float rim_shimmer = 0.5 + 0.5 * sin(TIME * 3.4 + v_local_pos.y * 8.0 + seed * 2.1);

	vec2 sp_a = crys_uv * 3.8 + view_dir.xy * 1.45;
	vec2 cell_a = floor(sp_a);
	vec2 h_a = hash22(cell_a);
	vec2 off_a = fract(sp_a) - (0.24 + h_a * 0.52);
	// Hình thoi sao 4 cánh siêu sắc.
	float star_a = (1.0 - smoothstep(0.02, 0.22, abs(off_a.x) + abs(off_a.y)))
		* step(0.56, h_a.x)
		* pow(0.5 + 0.5 * sin(TIME * (4.2 + h_a.x * 5.0) + h_a.y * TAU), 7.0);

	vec2 sp_b = crys_uv * 6.8 + vec2(4.7, 8.3) - view_dir.zy * 1.8;
	vec2 cell_b = floor(sp_b);
	vec2 h_b = hash22(cell_b);
	vec2 off_b = fract(sp_b) - (0.22 + h_b * 0.56);
	float star_b = (1.0 - smoothstep(0.015, 0.19, length(off_b)))
		* step(0.64, h_b.y)
		* pow(0.5 + 0.5 * sin(TIME * (6.0 + h_b.y * 5.5) + h_b.x * TAU), 8.0);

	float sparkle = (star_a * 1.45 + star_b * 1.75) * sparkle_strength * (0.62 + 0.58 * fresnel + bevel_rim * 0.5);

	// Mạng vết rạn Voronoi sắc nét tăng dần theo số cú nhấn chuột trái hoặc đỏ rực hơi nóng khi bị Lửa phá.
	float crack_mask = (1.0 - smoothstep(0.012, 0.095 + crack_intensity * 0.045, voronoi_edge(crys_uv * 1.55))) * crack_intensity;
	vec3 crack_col = mix(vec3(0.88, 0.99, 1.0) * 2.6, vec3(1.0, 0.52, 0.16) * 2.9, crack_heat);

	vec3 ice_body = mix(deep_sapphire.rgb, crystal_cyan.rgb, clamp(0.32 + fresnel * 0.55 + inner_vein * 0.32 + ice_frost * 0.16, 0.0, 1.0));
	ice_body = mix(ice_body, edge_white.rgb, clamp(fresnel * 0.72 + bevel_rim * 0.58 + spec_glint * 0.65, 0.0, 1.0));

	ALBEDO = mix(ice_body, vec3(0.06, 0.24, 0.56), crack_mask * 0.45);
	ROUGHNESS = 0.06;
	METALLIC = 0.08;
	SPECULAR = 0.95;

	float glow_factor = emission_strength + flash_boost;
	vec3 rim_emit = mix(crystal_cyan.rgb, edge_white.rgb, clamp(fresnel * 0.75 + bevel_rim * 0.65, 0.0, 1.0));
	EMISSION = rim_emit * glow_factor * (0.20 + fresnel * 1.35 + bevel_rim * edge_bevel_glow + inner_vein * 0.35 + spec_glint * 1.2 + rim_shimmer * 0.15)
		+ mix(crystal_cyan.rgb, edge_white.rgb, 0.82) * sparkle
		+ crack_col * crack_mask * 1.65;

	// Trong suốt rõ ở giữa mặt cube để nhìn thấy Foxy bên trong, đặc sáng ở cạnh vát, Fresnel, vết rạn và điểm sao!
	float alpha_v = base_alpha
		+ fresnel * (0.88 - base_alpha)
		+ bevel_rim * 0.28
		+ inner_vein * 0.14
		+ crack_mask * 0.48
		+ clamp(sparkle * 0.35, 0.0, 0.35);
	ALPHA = clamp(alpha_v, 0.08, 0.96) * fade;
}
