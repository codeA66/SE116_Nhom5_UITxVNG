shader_type spatial;
render_mode world_vertex_coords;
// Sàn đá bo tròn Voronoi vô tận (world-space) + lớp tuyết phủ có viền dày giả lập 3D (Fake Thickness) cho Tier 1 (GL Compatibility).

uniform vec4 cobble_color : source_color = vec4(0.21, 0.27, 0.34, 1.0);
uniform vec4 cobble_alt_color : source_color = vec4(0.18, 0.235, 0.30, 1.0);
uniform vec4 grout_color : source_color = vec4(0.095, 0.13, 0.18, 1.0);
uniform float cobble_scale : hint_range(0.5, 8.0, 0.1) = 2.4;
uniform float grout_width : hint_range(0.01, 0.25, 0.005) = 0.055;
uniform float corner_roundness : hint_range(0.01, 0.45, 0.01) = 0.16;
uniform float cobble_roughness : hint_range(0.05, 1.0, 0.02) = 0.84;

uniform vec4 snow_color : source_color = vec4(0.30, 0.37, 0.45, 1.0);
uniform vec4 snow_alt_color : source_color = vec4(0.26, 0.33, 0.41, 1.0);
uniform vec4 snow_rim_color : source_color = vec4(0.39, 0.47, 0.56, 1.0);
uniform vec4 snow_shadow_color : source_color = vec4(0.13, 0.185, 0.26, 1.0);
uniform float snow_coverage : hint_range(0.0, 1.0, 0.02) = 0.86;
uniform float rim_thickness : hint_range(0.02, 0.6, 0.01) = 0.22;
uniform vec2 light_dir_xz = vec2(0.7, 0.7);

uniform sampler2D trail_tex : filter_linear, repeat_disable;
uniform vec2 trail_origin = vec2(0.0, 0.0);
uniform float trail_size = 32.0;
uniform float trail_active = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash22(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(123.34, 234.34, 345.65));
	a += dot(a, a + 34.45);
	return fract(vec2(a.x * a.y, a.y * a.z));
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float smin_poly(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / max(k, 0.0001), 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// Trả về: x = khoảng cách tới rãnh đá bo tròn, y = id ngẫu nhiên của từng viên đá
vec2 rounded_voronoi(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);

	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;

	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = 0.16 + 0.68 * hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}

	float edge_dist = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = 0.16 + 0.68 * hash22(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.0001) {
				float d_bisect = dot(0.5 * (mr + r), normalize(r - mr));
				edge_dist = smin_poly(edge_dist, d_bisect, corner_roundness);
			}
		}
	}

	float cell_hash = hash21(n + mg);
	return vec2(edge_dist, cell_hash);
}

void vertex() {
	world_pos = VERTEX;
	world_nrm = NORMAL;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 vor = rounded_voronoi(p / max(cobble_scale, 0.25));
	float edge_dist = vor.x;
	float cell_hash = vor.y;

	// Đá bo tròn + mạch rãnh đậm giống mẫu (liền mạch khi duplicate sàn)
	float aa = max(fwidth(edge_dist), 0.004);
	float stone_mask = smoothstep(grout_width - aa, grout_width + aa, edge_dist);
	vec3 stone_base = mix(cobble_alt_color.rgb, cobble_color.rgb, smoothstep(0.25, 0.75, cell_hash));
	stone_base *= 0.92 + 0.16 * hash21(vec2(cell_hash * 37.0, 11.3));
	float inner_bevel = smoothstep(grout_width, grout_width + 0.09, edge_dist);
	stone_base *= 0.88 + 0.12 * inner_bevel;
	vec3 cobble_col = mix(grout_color.rgb, stone_base, stone_mask);

	// Lớp tuyết phủ nền (~86% theo snow_coverage) kèm vệt gió nhẹ
	float macro = noise2(p * 0.13);
	float detail = noise2(p * 0.41 + vec2(macro * 1.1, -macro * 0.8));
	float snow_field = macro * 0.68 + detail * 0.32;
	float base_snow_thresh = clamp(1.0 - snow_coverage, 0.02, 0.95);
	float base_snow_mask = smoothstep(base_snow_thresh - 0.10, base_snow_thresh + 0.10, snow_field);

	vec2 wind_uv = vec2(p.x * 0.84 + p.y * 0.54, -p.x * 0.54 + p.y * 0.84);
	float wind_streak = noise2(vec2(wind_uv.x * 0.18, wind_uv.y * 0.60));
	vec3 snow_surf = mix(snow_alt_color.rgb, snow_color.rgb, smoothstep(0.30, 0.72, wind_streak * 0.65 + detail * 0.35));

	// Đọc Snow Trail Mask và tạo viền dày giả lập 3D (Fake Thickness)
	float t_center = 0.0;
	float t_sun = 0.0;
	float t_opp = 0.0;
	if (trail_active > 0.5 && trail_size > 0.1) {
		vec2 tuv = (p - trail_origin) / trail_size + 0.5;
		float bounds = smoothstep(0.0, 0.05, tuv.x) * smoothstep(1.0, 0.95, tuv.x)
					 * smoothstep(0.0, 0.05, tuv.y) * smoothstep(1.0, 0.95, tuv.y);
		vec2 ldir = length(light_dir_xz) > 0.001 ? normalize(light_dir_xz) : vec2(0.7071, 0.7071);
		vec2 uv_off = ldir * (rim_thickness / trail_size);
		t_center = texture(trail_tex, tuv).r * bounds;
		t_sun = texture(trail_tex, tuv + uv_off).r * bounds;
		t_opp = texture(trail_tex, tuv - uv_off).r * bounds;
	}

	float edge_jitter = (noise2(p * 2.1) - 0.5) * 0.12;
	float carve = smoothstep(0.24, 0.60, clamp(t_center + edge_jitter * step(0.02, t_center), 0.0, 1.0));
	float final_snow_mask = clamp(base_snow_mask * (1.0 - carve), 0.0, 1.0);

	// Mép rãnh quay về phía tối -> bóng đổ thành tuyết dày hắt xuống lòng rãnh
	float inner_wall_shadow = clamp((t_center - t_sun) * 2.4, 0.0, 1.0);
	float rim_ao = smoothstep(0.16, 0.48, t_center) * (1.0 - smoothstep(0.48, 0.92, t_center));
	vec3 carved_cobble = mix(cobble_col, snow_shadow_color.rgb, clamp(inner_wall_shadow * 0.70 + rim_ao * 0.32, 0.0, 0.78));

	// Mép tuyết đùn lên phía đối diện -> viền sáng nổi khối 3D trên tuyết
	float outer_ridge = clamp((t_opp - t_center) * 2.3, 0.0, 1.0) * final_snow_mask;
	float snow_lip_collar = smoothstep(0.06, 0.26, t_center) * (1.0 - smoothstep(0.26, 0.52, t_center)) * final_snow_mask;
	vec3 thick_snow = mix(snow_surf, snow_rim_color.rgb, clamp(outer_ridge * 0.85 + snow_lip_collar * 0.45, 0.0, 1.0));
	thick_snow = mix(thick_snow, snow_shadow_color.rgb, clamp(inner_wall_shadow * 0.40 * final_snow_mask, 0.0, 0.45));

	vec3 top_col = mix(carved_cobble, thick_snow, final_snow_mask);
	float top_facing = smoothstep(0.45, 0.72, world_nrm.y);
	vec3 side_col = mix(grout_color.rgb, cobble_alt_color.rgb * 0.75, 0.75);

	ALBEDO = mix(side_col, top_col, top_facing);
	ROUGHNESS = mix(cobble_roughness, 0.92, final_snow_mask * top_facing);
	SPECULAR = 0.07;
}
