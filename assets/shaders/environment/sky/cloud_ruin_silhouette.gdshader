// Shader dùng chung cho cụm thành cổ silhouette trôi nổi giữa biển mây.
// Opaque, unshaded, không nhận bóng và không dùng instance uniform để an toàn tuyệt đối trên WebGL2 & Mobile.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec3 shadow_color : source_color = vec3(0.20, 0.35, 0.46);
uniform vec3 lit_color : source_color = vec3(0.41, 0.58, 0.67);
uniform vec3 sun_rim_color : source_color = vec3(0.90, 0.95, 0.90);
uniform vec3 cloud_mist_color : source_color = vec3(0.79, 0.89, 0.92);
uniform vec3 horizon_mist_color : source_color = vec3(0.64, 0.80, 0.86);
uniform vec3 sun_direction = vec3(0.45, 0.74, 0.50);

// Mực mây mặc định (world Y) khi INSTANCE_CUSTOM.w == 0, và bề dày dải sương quấn quanh chân công trình
uniform float cloud_y = -4.0;
uniform float height_fade_span : hint_range(0.1, 80.0) = 9.0;
// Mờ dần theo khoảng cách từ camera để tạo độ mập mờ huyền ảo trong mây
uniform float dist_fade_start : hint_range(1.0, 200.0) = 46.0;
uniform float dist_fade_end : hint_range(10.0, 350.0) = 185.0;
// Nhấp nhô nhẹ bằng vertex shader (0 ms CPU), điều chỉnh riêng qua INSTANCE_CUSTOM
uniform float bob_speed : hint_range(0.0, 5.0) = 0.45;
uniform float base_bob_amp : hint_range(0.0, 5.0) = 0.34;
uniform float mist_wave_speed : hint_range(0.0, 4.0) = 0.45;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	// INSTANCE_CUSTOM: x = phase [0..1], y = bob_scale, z = extra_mist [0..1], w = tier_cloud_y (nếu != 0)
	float phase = v_custom.x * 6.2831853;
	float amp = base_bob_amp * v_custom.y;
	VERTEX.y += sin(TIME * bob_speed + phase) * amp;

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 sun_dir = length(sun_direction) > 0.0001 ? normalize(sun_direction) : vec3(0.45, 0.74, 0.50);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);

	// Shading low-poly tranh vẽ FOXY: đá xanh lam-ngọc nổi khối rõ trên nền mây sáng + viền nắng kem
	float ndl = clamp(dot(n, sun_dir) * 0.52 + 0.48 + n.y * 0.14, 0.0, 1.0);
	vec3 base = mix(shadow_color, lit_color, smoothstep(0.18, 0.86, ndl));
	float rim = pow(clamp(1.0 - max(dot(n, view_dir), 0.0), 0.0, 1.0), 2.3) * smoothstep(0.08, 0.78, dot(n, sun_dir) + n.y * 0.35);
	base = mix(base, sun_rim_color, rim * 0.42);

	// Mực mây riêng theo từng tier + dải sương mây ôm chân công trình (thân trên và chóp tháp vẫn sắc nét khối đá)
	float local_cloud_y = abs(v_custom.w) > 0.001 ? v_custom.w : cloud_y;
	float mist_wave = sin(v_world_pos.x * 0.075 - v_world_pos.z * 0.055 + TIME * mist_wave_speed) * 1.4
		+ cos(v_world_pos.z * 0.095 + TIME * mist_wave_speed * 0.7) * 0.85;
	float span = max(height_fade_span, 0.1);
	float raw_h = 1.0 - smoothstep(local_cloud_y - 1.2, local_cloud_y + span + mist_wave, v_world_pos.y);
	float height_t = pow(clamp(raw_h, 0.0, 1.0), 1.55);
	// Dải sương mỏng ôm lưng chừng thân tháp để tạo cảm giác chìm giữa làn mây
	float band_t = exp(-pow((v_world_pos.y - (local_cloud_y + span * 0.88 + mist_wave * 0.6)) / max(span * 0.25, 0.5), 2.0)) * 0.22;
	vec3 col = mix(base, cloud_mist_color, clamp(height_t * 0.90 + band_t, 0.0, 0.90));

	// Hòa mù theo khoảng cách và độ sâu từng cụm (extra_mist) để thành cổ mập mờ huyền ảo mà không bị cháy trắng
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float dist_t = smoothstep(dist_fade_start, max(dist_fade_end, dist_fade_start + 1.0), cam_dist);
	float mist = clamp(dist_t * 0.52 + clamp(v_custom.z, 0.0, 0.9) * 0.36, 0.0, 0.72);
	ALBEDO = mix(col, horizon_mist_color, mist);
}
