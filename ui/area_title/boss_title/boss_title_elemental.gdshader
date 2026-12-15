shader_type canvas_item;

// 0 = WIND, 1 = FIRE, 2 = ICE
uniform int element_kind = 0;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
// Vùng chữ chuẩn hóa theo màn hình: (left, top, width, height)
uniform vec4 title_rect = vec4(0.15, 0.70, 0.70, 0.12);
uniform vec4 accent_color : source_color = vec4(0.26, 0.92, 0.80, 1.0);
uniform vec4 core_color : source_color = vec4(0.90, 1.0, 0.96, 1.0);
uniform vec4 ash_color : source_color = vec4(0.18, 0.14, 0.14, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.27);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return noise2d(p) * 0.62 + noise2d(p * 2.15 + vec2(4.7, 1.9)) * 0.38;
}

void fragment() {
	vec4 base = COLOR;
	if (base.a < 0.005) {
		discard;
	}

	vec2 uv_t = clamp((SCREEN_UV - title_rect.xy) / max(title_rect.zw, vec2(0.001)), vec2(0.0), vec2(1.0));
	float reveal_mask = 1.0;
	float dissolve_mask = 1.0;
	vec3 tint = base.rgb;

	if (element_kind == 0) {
		// WIND: Gió thổi tụ thành từng luồng ngang từ trái qua phải, khi tắt bị gió cuốn bay đi từng mảnh.
		float stream_n = fbm(vec2(uv_t.x * 5.0 - clock * 1.4, uv_t.y * 14.0));
		float front = mix(-0.22, 1.24, reveal);
		float edge = uv_t.x + (stream_n - 0.5) * 0.24 - 0.08 * sin(uv_t.y * 6.28318);
		reveal_mask = 1.0 - smoothstep(front - 0.16, front + 0.02, edge);
		float streak_glow = smoothstep(0.24, 0.0, abs(edge - front + 0.05)) * (1.0 - smoothstep(0.85, 1.0, reveal));
		tint = mix(tint, accent_color.rgb, clamp(streak_glow * 0.85, 0.0, 1.0));
		tint = mix(tint, core_color.rgb, clamp(streak_glow * 0.55, 0.0, 1.0));

		if (dissolve > 0.001) {
			float gust_cells = noise2d(vec2(uv_t.x * 16.0 - dissolve * 3.5, uv_t.y * 9.5));
			float shear = uv_t.x * 0.45 + gust_cells * 0.55;
			float sweep_d = mix(-0.12, 1.15, dissolve);
			dissolve_mask = smoothstep(sweep_d - 0.08, sweep_d + 0.10, shear);
			float blow_rim = smoothstep(0.14, 0.0, abs(shear - sweep_d)) * step(0.02, dissolve);
			tint = mix(tint, accent_color.rgb, clamp(blow_rim * 0.85, 0.0, 1.0));
			tint = mix(tint, core_color.rgb, clamp(blow_rim * 0.5, 0.0, 1.0));
		}
	} else if (element_kind == 1) {
		// FIRE: Vệt lửa quét ngang thắp sáng tên -> biến mất bằng hiệu ứng cháy thành tro từ trên xuống dưới.
		float flame_n = fbm(vec2(uv_t.x * 7.5 - clock * 2.2, uv_t.y * 5.0 + clock * 1.6));
		float front = mix(-0.20, 1.26, reveal);
		float ignite_pos = uv_t.x + (flame_n - 0.5) * 0.20;
		reveal_mask = 1.0 - smoothstep(front - 0.12, front + 0.02, ignite_pos);
		float flame_front = smoothstep(0.18, 0.0, abs(ignite_pos - front + 0.03)) * (1.0 - smoothstep(0.85, 1.0, reveal));
		tint = mix(tint, accent_color.rgb, clamp(flame_front * 0.95, 0.0, 1.0));
		tint = mix(tint, core_color.rgb, clamp(pow(flame_front, 1.6) * 0.9, 0.0, 1.0));

		if (dissolve > 0.001) {
			// Mặt cháy đi từ đỉnh chữ (uv_t.y = 0) xuống chân chữ (uv_t.y = 1)
			float char_noise = fbm(vec2(uv_t.x * 14.0, uv_t.y * 10.0 - clock * 1.5));
			float burn_line = mix(-0.22, 1.24, dissolve);
			float burn_coord = uv_t.y + (char_noise - 0.5) * 0.26;
			float unburned = smoothstep(burn_line - 0.04, burn_line + 0.14, burn_coord);
			float ash_flecks = step(0.45, noise2d(uv_t * vec2(48.0, 28.0) - vec2(0.0, clock * 3.0)));
			float ember_band = smoothstep(0.18, 0.0, abs(burn_coord - burn_line)) * step(0.02, dissolve);
			float char_zone = smoothstep(burn_line + 0.05, burn_line - 0.14, burn_coord) * (1.0 - smoothstep(burn_line - 0.14, burn_line - 0.30, burn_coord));

			tint = mix(tint, accent_color.rgb * 1.75, clamp(ember_band * 1.15, 0.0, 1.0));
			tint = mix(tint, core_color.rgb * 1.45, clamp(pow(ember_band, 1.8) * 1.1, 0.0, 1.0));
			tint = mix(tint, ash_color.rgb * 1.15, clamp(char_zone * 0.90, 0.0, 1.0));
			dissolve_mask = clamp(unburned + char_zone * ash_flecks * 0.72, 0.0, 1.0);
		}
	} else {
		// ICE: Tinh thể băng lan từ tâm ra hai đầu, khi tắt rạn nứt tan vỡ thành mảnh băng.
		float crystal = fbm(vec2(uv_t.x * 10.0, uv_t.y * 8.0));
		float dist_c = abs(uv_t.x - 0.5) * 2.0 + (crystal - 0.5) * 0.18;
		float front = mix(-0.12, 1.16, reveal);
		reveal_mask = 1.0 - smoothstep(front - 0.12, front + 0.02, dist_c);
		float frost_edge = smoothstep(0.16, 0.0, abs(dist_c - front + 0.03)) * (1.0 - smoothstep(0.86, 1.0, reveal));
		tint = mix(tint, accent_color.rgb, clamp(frost_edge * 0.9, 0.0, 1.0));
		tint = mix(tint, core_color.rgb, clamp(frost_edge * 0.65, 0.0, 1.0));

		if (dissolve > 0.001) {
			vec2 p_ice = vec2(uv_t.x * 16.0 + uv_t.y * 7.5, uv_t.y * 8.5 - uv_t.x * 4.5);
			vec2 cell_id = floor(p_ice);
			vec2 cell_f = fract(p_ice);
			float tri_side = step(1.0, cell_f.x + cell_f.y);
			float shard = hash21(cell_id * 2.0 + vec2(tri_side, tri_side * 1.7));
			float diag_dist = abs(cell_f.x + cell_f.y - 1.0);
			float edge_dist = min(min(cell_f.x, 1.0 - cell_f.x), min(cell_f.y, 1.0 - cell_f.y));
			float fracture = 1.0 - smoothstep(0.0, 0.11, min(edge_dist, diag_dist));
			float cut = mix(-0.08, 1.18, dissolve);
			float shard_val = shard * 0.78 + (1.0 - uv_t.y) * 0.22;
			dissolve_mask = smoothstep(cut - 0.06, cut + 0.06, shard_val);
			float crack_rim = smoothstep(0.14, 0.0, abs(shard_val - cut));
			float frost_vein = fracture * smoothstep(cut - 0.22, cut + 0.28, shard_val) * (1.0 - smoothstep(cut + 0.22, cut + 0.45, shard_val));
			tint = mix(tint, accent_color.rgb * 1.35, clamp(crack_rim + frost_vein * 0.85, 0.0, 1.0));
			tint = mix(tint, core_color.rgb * 1.25, clamp(pow(crack_rim, 1.8) + frost_vein * 0.55, 0.0, 1.0));
		}
	}

	float final_alpha = base.a * reveal_mask * dissolve_mask;
	if (final_alpha < 0.005) {
		discard;
	}
	COLOR = vec4(tint, final_alpha);
}
