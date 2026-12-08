shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled, fog_disabled;

// Shader dư ảnh pha lê băng lam Cobalt (Frozen Crystal Afterimage) cho Frostguard Jarl Phase 2.
// Giữ hình khối sắc nét bằng Fresnel viền sáng + mạch băng Voronoi ngầm, rồi tan thành tinh thể khi fade -> 0.
// Dùng chung cho cả bước né (Dodge) và các đòn lướt Phase 2 sau này.

uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float hdr_boost : hint_range(0.5, 4.0) = 1.65;
uniform vec4 deep_color : source_color = vec4(0.03, 0.24, 0.78, 1.0);
uniform vec4 body_color : source_color = vec4(0.18, 0.78, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.90, 0.99, 1.0, 1.0);
uniform float base_alpha : hint_range(0.05, 0.8) = 0.16;
uniform float rim_alpha : hint_range(0.1, 1.0) = 0.86;
uniform float seed = 0.0;

varying vec3 v_world_pos;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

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
				cell_hash = o.x * 0.6 + o.y * 0.4;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return vec2(sqrt(md2) - sqrt(md1), cell_hash);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_c = vec2(v_world_pos.x + v_world_pos.z * 0.72, v_world_pos.y) * 2.6 + vec2(seed, seed * 0.37);
	vec2 vor = voronoi_crystal(uv_c);
	float cell_edge = vor.x;
	float cell_id = vor.y;

	// Trong nửa cuối vòng đời dư ảnh, các mảnh pha lê Voronoi vỡ tan dần thay vì chỉ mờ đều nhàm chán.
	float shatter_t = 1.0 - smoothstep(0.0, 0.68, fade);
	float cell_cut = cell_id * 0.85 + (1.0 - clamp(cell_edge * 2.0, 0.0, 1.0)) * 0.15;
	if (shatter_t > 0.001 && cell_cut < shatter_t) {
		discard;
	}
	float shatter_edge = (1.0 - smoothstep(0.0, 0.14, max(cell_cut - shatter_t, 0.0))) * step(0.01, shatter_t);

	vec3 nrm = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float ndotv = clamp(dot(nrm, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 1.85);

	float vein = 1.0 - smoothstep(0.02, 0.16, cell_edge);
	float scan = 0.85 + 0.15 * sin(v_world_pos.y * 9.0 - TIME * 8.5);

	vec3 col = mix(deep_color.rgb, body_color.rgb, clamp(fresnel * 0.72 + vein * 0.35, 0.0, 1.0));
	col = mix(col, rim_color.rgb, clamp(fresnel * fresnel * 0.92 + shatter_edge * 0.9, 0.0, 1.0));

	float alpha = mix(base_alpha, rim_alpha, clamp(fresnel * 0.95 + vein * 0.28 + shatter_edge * 0.7, 0.0, 1.0));
	alpha *= smoothstep(0.0, 0.18, fade) * scan;
	if (alpha < 0.015) {
		discard;
	}

	ALBEDO = col * (hdr_boost * (0.85 + fresnel * 0.65 + shatter_edge * 1.15));
	ALPHA = clamp(alpha, 0.0, 0.94);
}
