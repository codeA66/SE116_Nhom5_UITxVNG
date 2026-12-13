// Shader cờ đỏ treo dưới các cầu vòm cổ bay phấp phới trong gió (0 ms CPU, opaque, 0 instance uniform).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 banner_lit : source_color = vec3(0.74, 0.21, 0.18);
uniform vec3 banner_shadow : source_color = vec3(0.38, 0.10, 0.14);
uniform vec3 cloud_mist_color : source_color = vec3(0.79, 0.89, 0.92);
uniform vec3 horizon_mist_color : source_color = vec3(0.64, 0.80, 0.86);
uniform float wind_speed : hint_range(0.0, 12.0) = 3.8;
uniform float flutter_amp : hint_range(0.0, 2.5) = 0.55;
uniform float billow_lean : hint_range(0.0, 3.0) = 0.85;
uniform float cloud_y = -4.0;
uniform float height_fade_span : hint_range(0.1, 80.0) = 7.5;
uniform float dist_fade_start : hint_range(1.0, 200.0) = 46.0;
uniform float dist_fade_end : hint_range(10.0, 350.0) = 175.0;
uniform float bob_speed : hint_range(0.0, 5.0) = 0.45;
uniform float base_bob_amp : hint_range(0.0, 5.0) = 0.34;

varying vec3 v_world_pos;
varying float v_fold;
varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	// INSTANCE_CUSTOM: x = phase [0..1], y = bob_scale (khớp cầu chủ), z = extra_mist [0..1], w = tier_cloud_y
	float phase = v_custom.x * 6.2831853;
	// Dùng trực tiếp toạ độ dọc cục bộ (-VERTEX.y): đỉnh trên Y=0 ghim cố định, đuôi rách Y=-5.4 bay tự do (miễn nhiễm lật UV).
	float pin = clamp(-VERTEX.y / 5.4, 0.0, 1.0);
	float bend = pin * pin;

	// Sóng vải phấp phới dọc thân cờ (đầu trên UV.y=0 ghim cố định, đuôi rách UV.y=1 bay tự do)
	float w1 = sin(TIME * wind_speed + phase + pin * 5.2);
	float w2 = sin(TIME * (wind_speed * 1.72) + phase * 1.9 + pin * 8.6 + UV.x * 2.4);
	VERTEX.z += (billow_lean + w1 * flutter_amp + w2 * flutter_amp * 0.32) * bend;
	VERTEX.x += (w2 * flutter_amp * 0.28) * bend;
	VERTEX.y += abs(w1) * 0.14 * bend + sin(TIME * bob_speed + phase) * (base_bob_amp * v_custom.y);

	v_fold = 0.5 + 0.38 * w1 + 0.12 * w2;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = mix(banner_shadow, banner_lit, clamp(v_fold, 0.0, 1.0));

	float local_cloud_y = abs(v_custom.w) > 0.001 ? v_custom.w : cloud_y;
	float height_t = 1.0 - smoothstep(local_cloud_y - 1.0, local_cloud_y + max(height_fade_span, 0.1), v_world_pos.y);
	col = mix(col, cloud_mist_color, clamp(height_t * 0.75, 0.0, 0.85));

	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float dist_t = smoothstep(dist_fade_start, max(dist_fade_end, dist_fade_start + 1.0), cam_dist);
	// Cờ đỏ giữ sắc điểm nhấn tốt hơn một chút so với đá xám để dễ nhận ra trong sương mây
	float mist = clamp(dist_t * 0.44 + clamp(v_custom.z, 0.0, 0.9) * 0.32, 0.0, 0.68);
	ALBEDO = mix(col, horizon_mist_color, mist);
}
