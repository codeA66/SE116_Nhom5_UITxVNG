shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, blend_mix, shadows_disabled;

uniform float crack_progress : hint_range(0.0, 1.0) = 0.0;
uniform float crack_scale : hint_range(0.4, 16.0) = 2.8;
uniform float crack_width : hint_range(0.01, 0.25) = 0.075;
uniform vec4 crack_color : source_color = vec4(1.0, 0.35, 0.1, 1.0);
uniform vec4 crack_core_color : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform float glow_strength : hint_range(0.5, 6.0) = 2.4;
uniform float scorch_darkness : hint_range(0.0, 1.0) = 0.24;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed : hint_range(0.5, 14.0) = 5.5;
uniform float normal_bias : hint_range(0.0, 0.02) = 0.004;
uniform float vertex_alpha_cutoff : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;
varying float vertex_alpha;

float hash31(vec3 p) {
	vec3 q = fract(p * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Nội suy tuyến tính thuần (không smoothstep) để các đường giao cắt tạo góc gấp khúc sắc nhọn kiểu Death's Door.
float linear_noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	float c000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float c100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float c010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float c110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float c001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float c101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float c011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float c111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float c00 = mix(c000, c100, f.x);
	float c10 = mix(c010, c110, f.x);
	float c01 = mix(c001, c101, f.x);
	float c11 = mix(c011, c111, f.x);
	return mix(mix(c00, c10, f.y), mix(c01, c11, f.y), f.z);
}

void vertex() {
	// Chuẩn hóa tọa độ theo tỷ lệ MODEL_MATRIX để rig cm (0.01) hay scale lớn đều ra vân đều theo mét thật.
	vec3 model_scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	float avg_scale = max((model_scale.x + model_scale.y + model_scale.z) / 3.0, 0.0001);
	local_pos = VERTEX * model_scale;
	vertex_alpha = COLOR.a;
	VERTEX += NORMAL * (normal_bias / avg_scale);
}

void fragment() {
	if (crack_progress <= 0.001 || vertex_alpha < vertex_alpha_cutoff) {
		discard;
	}

	vec3 p = local_pos * crack_scale;
	// Bẻ góc gấp khúc tuyến tính 2 tầng cho đường nứt chạy thẳng rồi gãy nhọn như tia sét.
	vec3 warp1 = vec3(
		linear_noise3(p * 0.72 + vec3(1.7, 5.2, 2.3)),
		linear_noise3(p * 0.72 + vec3(8.3, 1.4, 6.7)),
		linear_noise3(p * 0.72 + vec3(4.1, 9.8, 0.9))
	) * 2.0 - 1.0;
	vec3 q1 = p + warp1 * 0.58;
	vec3 warp2 = vec3(
		linear_noise3(q1 * 1.45 + vec3(11.3, 2.7, 7.1)),
		linear_noise3(q1 * 1.45 + vec3(3.9, 12.1, 5.4)),
		linear_noise3(q1 * 1.45 + vec3(7.6, 4.8, 13.5))
	) * 2.0 - 1.0;
	q1 += warp2 * 0.24;

	float d1 = abs(linear_noise3(q1) * 2.0 - 1.0);
	float m1 = smoothstep(0.24, 0.76, linear_noise3(p * 0.48 + vec3(3.1, 7.4, 11.9)));
	float p1 = clamp((crack_progress * 0.92 + 0.08 - m1) / 0.34, 0.0, 1.0);

	float pulse_wave = 1.0 + pulse_amount * (0.26 * sin(TIME * pulse_speed) + 0.08);
	float w1 = crack_width * mix(0.46, 0.88, crack_progress) * p1 * (1.0 + pulse_amount * 0.12);

	// Mạch nhánh rẽ chữ Y góc ~55-65 độ chỉ bám quanh mạch chính để giữ mảng hở tự nhiên.
	const mat3 branch_rot = mat3(
		vec3(0.54, -0.78, 0.32),
		vec3(0.76, 0.62, 0.19),
		vec3(-0.35, 0.14, 0.92)
	);
	vec3 bp = branch_rot * (p * 1.85) + vec3(19.3, 5.7, 13.1);
	vec3 q2 = bp + warp1 * 0.72 + warp2 * 0.32;
	float d2 = abs(linear_noise3(q2) * 2.0 - 1.0);
	float m2 = smoothstep(0.24, 0.76, linear_noise3(p * 0.78 + vec3(23.7, 2.9, 8.3)));
	float near_main = smoothstep(0.32, 0.02, d1) * smoothstep(0.05, 0.35, p1);
	float p2 = clamp((crack_progress * 0.96 - 0.16 - m2 * 0.55) / 0.36, 0.0, 1.0) * near_main;
	float w2 = crack_width * 0.48 * mix(0.40, 0.85, crack_progress) * p2;

	float core1 = (w1 > 0.0005) ? (1.0 - smoothstep(w1 * 0.16, w1 * 0.56, d1)) : 0.0;
	float halo1 = (w1 > 0.0005) ? exp(-d1 / max(w1 * 1.45, 0.002)) * smoothstep(w1 * 5.4, w1 * 0.35, d1) * smoothstep(0.0, 0.22, p1) : 0.0;

	float core2 = (w2 > 0.0005) ? (1.0 - smoothstep(w2 * 0.16, w2 * 0.54, d2)) : 0.0;
	float halo2 = (w2 > 0.0005) ? exp(-d2 / max(w2 * 1.4, 0.002)) * smoothstep(w2 * 5.0, w2 * 0.35, d2) * smoothstep(0.0, 0.22, p2) : 0.0;

	float core = max(core1, core2 * 0.88);
	float halo = clamp(max(halo1, halo2 * 0.82), 0.0, 1.0);
	float scorch = clamp(halo * (1.0 - core) * scorch_darkness * 0.55, 0.0, 0.45);

	float alpha = clamp(max(core, max(halo * 0.94, scorch)), 0.0, 1.0);
	if (alpha <= 0.015) {
		discard;
	}

	vec3 glow_rgb = crack_color.rgb * (glow_strength * 1.08 * pulse_wave);
	vec3 core_rgb = mix(crack_color.rgb, crack_core_color.rgb, 0.72) * (glow_strength * 1.32 * pulse_wave);
	vec3 final_rgb = mix(vec3(0.025, 0.016, 0.02), glow_rgb, clamp(halo * 1.22, 0.0, 1.0));
	final_rgb = mix(final_rgb, core_rgb, core);

	ALBEDO = final_rgb;
	ALPHA = alpha;
}
