shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, blend_mix, shadows_disabled;

uniform sampler2D crack_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D custom_mask : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform int mapping_mode = 0; // 0: TRIPLANAR_LOCAL, 1: UV_TILE, 2: CUSTOM_UV_MASK
uniform bool use_uv2 = false;
uniform bool custom_mask_is_grayscale = false;

uniform float crack_progress : hint_range(0.0, 1.0) = 0.0;
uniform float crack_scale : hint_range(0.1, 16.0) = 1.15;
uniform float crack_width : hint_range(0.25, 2.5) = 1.0;
uniform vec4 crack_color : source_color = vec4(1.0, 0.35, 0.1, 1.0);
uniform vec4 crack_core_color : source_color = vec4(1.0, 0.96, 0.92, 1.0);
uniform float glow_strength : hint_range(0.5, 8.0) = 3.2;
uniform float core_intensity : hint_range(0.5, 4.0) = 1.65;
uniform float halo_intensity : hint_range(0.2, 3.0) = 1.15;
uniform float scorch_darkness : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed : hint_range(0.5, 14.0) = 5.5;
uniform float normal_bias : hint_range(0.0, 0.02) = 0.0045;
uniform float vertex_alpha_cutoff : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec2 uv_coord;
varying float vertex_alpha;

vec2 eval_crack(vec3 sample_rgb, float progress, float width_mul) {
	float growth = sample_rgb.b;
	float p = clamp(progress, 0.0, 1.0);
	float reveal_edge = mix(0.06, 1.04, p);
	float reveal = smoothstep(growth - 0.032, growth + 0.016, reveal_edge);
	float core_thresh = clamp(0.54 - 0.22 * width_mul, 0.14, 0.70);
	float core = smoothstep(core_thresh, 0.88, sample_rgb.r) * reveal;
	float halo = pow(clamp(sample_rgb.g, 0.0, 1.0), clamp(1.30 / max(width_mul, 0.35), 0.45, 2.3)) * reveal;
	return vec2(core, halo);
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
	float n_len = length(NORMAL);
	local_normal = (n_len > 0.0001) ? (NORMAL / n_len) : vec3(0.0, 1.0, 0.0);
	uv_coord = use_uv2 ? UV2 : UV;
	vertex_alpha = COLOR.a;
	VERTEX += local_normal * (normal_bias / avg_scale);
}

void fragment() {
	if (crack_progress <= 0.001 || vertex_alpha < vertex_alpha_cutoff) {
		discard;
	}

	float pulse_wave = 1.0 + pulse_amount * (0.30 * sin(TIME * pulse_speed) + 0.10);
	float w_mul = crack_width * (1.0 + pulse_amount * 0.10);
	vec2 ch = vec2(0.0);

	if (mapping_mode == 2) {
		vec3 m = texture(custom_mask, uv_coord).rgb;
		if (custom_mask_is_grayscale) {
			float v = m.r;
			m = vec3(smoothstep(0.45, 0.88, v), v, clamp(1.0 - v * 0.85, 0.05, 0.95));
		}
		ch = eval_crack(m, crack_progress, w_mul);
	} else if (mapping_mode == 1) {
		vec3 m = texture(crack_map, uv_coord * crack_scale).rgb;
		ch = eval_crack(m, crack_progress, w_mul);
	} else {
		float uv_scale = crack_scale * 0.28;
		vec3 blend = pow(abs(local_normal), vec3(10.0));
		blend /= max(blend.x + blend.y + blend.z, 0.0001);

		vec2 ch_x = eval_crack(texture(crack_map, local_pos.zy * uv_scale).rgb, crack_progress, w_mul);
		vec2 ch_y = eval_crack(texture(crack_map, local_pos.xz * uv_scale + vec2(0.37, 0.19)).rgb, crack_progress, w_mul);
		vec2 ch_z = eval_crack(texture(crack_map, local_pos.xy * uv_scale + vec2(0.71, 0.53)).rgb, crack_progress, w_mul);

		// Giữ độ sắc cạnh ở góc 45 độ mà không bị giảm một nửa độ sáng như phép cộng mờ.
		ch = max(
			max(ch_x * smoothstep(0.08, 0.35, blend.x), ch_y * smoothstep(0.08, 0.35, blend.y)),
			ch_z * smoothstep(0.08, 0.35, blend.z)
		);
	}

	float core = clamp(ch.x * (1.0 + pulse_amount * 0.18), 0.0, 1.0);
	float halo = clamp(ch.y * (1.0 + pulse_amount * 0.15), 0.0, 1.0);
	float rim_mask = (scorch_darkness > 0.01)
		? smoothstep(0.015, 0.24, halo) * scorch_darkness
		: 0.0;

	float alpha = clamp(max(core, max(halo * 0.96, rim_mask * 0.92)), 0.0, 1.0);
	if (alpha <= 0.02) {
		discard;
	}

	float core_white_mix = (scorch_darkness > 0.4) ? mix(0.84, 0.52, scorch_darkness) : 0.84;
	float intensity_scale = mix(0.68, 1.15, smoothstep(0.12, 0.85, crack_progress));
	vec3 halo_rgb = crack_color.rgb * (glow_strength * halo_intensity * pulse_wave * intensity_scale);
	vec3 core_rgb = mix(crack_color.rgb, crack_core_color.rgb, core_white_mix) * (glow_strength * core_intensity * pulse_wave * intensity_scale);
	vec3 final_rgb = halo_rgb;
	if (rim_mask > 0.01) {
		vec3 rim_rgb = mix(vec3(0.06, 0.02, 0.03), crack_color.rgb * 0.22, 0.45);
		final_rgb = mix(rim_rgb, halo_rgb, smoothstep(0.16, 0.58, halo));
	}
	final_rgb = mix(final_rgb, core_rgb, core);

	ALBEDO = final_rgb;
	ALPHA = alpha;
}
