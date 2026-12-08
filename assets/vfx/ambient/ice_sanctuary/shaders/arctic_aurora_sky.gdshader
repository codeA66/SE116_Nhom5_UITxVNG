shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Bầu trời Cực Quang Bắc Cực cách điệu cho Đấu Trường Điện Băng Hùng Vương.
uniform sampler2D aurora_painting : source_color, filter_linear_mipmap, repeat_enable;
uniform float exposure : hint_range(0.0, 2.5) = 0.92;
uniform float drift_amount : hint_range(0.0, 0.05) = 0.018;
uniform float drift_speed_mult : hint_range(0.2, 4.0) = 1.0;
uniform float aurora_intensity : hint_range(0.0, 1.5) = 0.28;
uniform float aurora_speed : hint_range(0.1, 3.0) = 0.55;
uniform float frost_darken : hint_range(0.0, 1.0) = 0.0;
// Pha chuyển sắc cực quang Phase 2 sang Lam Cobalt Bắc Cực đậm & dìm sáng khi boss tụ lực nén trước lúc nổ.
uniform float cobalt_shift : hint_range(0.0, 1.0) = 0.0;
uniform float charge_dim : hint_range(0.0, 0.85) = 0.0;
uniform vec4 aurora_color_a : source_color = vec4(0.12, 0.92, 0.72, 1.0);
uniform vec4 aurora_color_b : source_color = vec4(0.18, 0.66, 1.00, 1.0);
uniform vec4 phase2_cobalt_a : source_color = vec4(0.05, 0.42, 0.98, 1.0);
uniform vec4 phase2_cobalt_b : source_color = vec4(0.32, 0.86, 1.00, 1.0);

varying vec2 v_base_uv;

void vertex() {
	vec2 uv = vec2(fract(UV.x), clamp(UV.y, 0.002, 0.998));
	v_base_uv = uv;
	// Khóa cực đỉnh và đường nối để bức họa vòm trời không bị kéo rách ở mép.
	vec2 edge = min(uv, 1.0 - uv);
	float mask = smoothstep(0.02, 0.14, edge.x) * smoothstep(0.03, 0.16, edge.y);
	float flow = (TAU * TIME / 56.0) * drift_speed_mult;
	vec2 broad = vec2(sin(flow + uv.y * 4.2), 0.32 * sin(flow + uv.x * 6.0));
	vec2 fine = vec2(cos(2.0 * flow + uv.y * 11.0), sin(2.0 * flow - uv.x * 8.0));
	UV = vec2(uv.x + drift_amount * mask * (broad.x + 0.2 * fine.x),
	          clamp(uv.y + drift_amount * mask * (broad.y + 0.2 * fine.y), 0.002, 0.998));
}

void fragment() {
	vec3 sky = texture(aurora_painting, UV).rgb * exposure;

	// Dải cực quang chuyển động nhẹ hòa vào lớp tranh chính (không che sao hay mây chân trời).
	float seam_safe = smoothstep(0.04, 0.16, v_base_uv.x) * smoothstep(0.04, 0.16, 1.0 - v_base_uv.x);
	float band = smoothstep(0.18, 0.42, v_base_uv.y) * (1.0 - smoothstep(0.56, 0.78, v_base_uv.y));
	float t = TIME * aurora_speed;
	float w1 = sin(v_base_uv.x * TAU * 2.0 + t * 0.65 + sin(v_base_uv.y * 6.0) * 1.4);
	float w2 = cos(v_base_uv.x * TAU * 3.0 - t * 0.45 + v_base_uv.y * 9.0);
	float curtain = smoothstep(-0.2, 0.95, 0.55 * w1 + 0.45 * w2) * band * seam_safe;
	vec3 col_a = mix(aurora_color_a.rgb, phase2_cobalt_a.rgb, cobalt_shift);
	vec3 col_b = mix(aurora_color_b.rgb, phase2_cobalt_b.rgb, cobalt_shift);
	vec3 aurora_glow = mix(col_a, col_b, 0.5 + 0.5 * sin(v_base_uv.x * TAU + t * 0.3));
	sky += aurora_glow * curtain * aurora_intensity;

	// Lấp lánh nhẹ các chấm sao ở vùng trời cao.
	float zenith = smoothstep(0.58, 0.85, v_base_uv.y);
	float lum = dot(sky, vec3(0.299, 0.587, 0.114));
	float star_twinkle = 0.86 + 0.14 * sin(TIME * 2.4 + v_base_uv.x * 97.0 + v_base_uv.y * 53.0);
	sky += sky * zenith * smoothstep(0.28, 0.65, lum) * (star_twinkle - 0.86) * 1.4;

	vec3 darken_tint = mix(vec3(0.58, 0.72, 0.88), vec3(0.40, 0.62, 0.98), cobalt_shift);
	sky = mix(sky, sky * darken_tint, frost_darken);
	sky *= (1.0 - charge_dim * 0.68);
	ALBEDO = sky;
}
