// Shader cụm mây 3D khối bông cumulus (0 ms CPU, 100% opaque, không dùng instance uniform - an toàn WebGL2 & Mobile).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec3 shadow_color : source_color = vec3(0.40, 0.61, 0.76);
uniform vec3 mid_color : source_color = vec3(0.65, 0.80, 0.88);
uniform vec3 lit_color : source_color = vec3(0.90, 0.92, 0.89);
uniform vec3 rim_color : source_color = vec3(0.97, 0.96, 0.91);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.87, 0.90);
uniform vec3 sun_direction = vec3(0.45, 0.78, 0.44);

// Mực biển mây nền (world Y) khi INSTANCE_CUSTOM.w == 0
uniform float cloud_y = -4.0;
uniform float base_blend_span : hint_range(0.1, 20.0) = 3.2;
// Nhịp thở & trôi nhẹ theo gió trên GPU
uniform float drift_speed : hint_range(0.0, 4.0) = 0.42;
uniform float bob_amp : hint_range(0.0, 2.0) = 0.35;
uniform float sway_amp : hint_range(0.0, 3.0) = 0.85;
uniform float horizon_fade_start : hint_range(40.0, 400.0) = 155.0;
uniform float horizon_fade_end : hint_range(80.0, 600.0) = 340.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_color;
varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;
	// INSTANCE_CUSTOM: x = phase [0..1], y = motion_scale, z = mist_tint [0..1], w = tier_cloud_y
	float phase = v_custom.x * 6.2831853;
	float mscale = v_custom.y;
	float breath = 1.0 + sin(TIME * drift_speed * 0.9 + phase) * 0.035 * mscale;
	VERTEX *= breath;
	VERTEX.x += sin(TIME * drift_speed + phase) * sway_amp * mscale;
	VERTEX.z += cos(TIME * drift_speed * 0.8 + phase) * (sway_amp * 0.65) * mscale;
	VERTEX.y += cos(TIME * drift_speed * 1.15 + phase) * bob_amp * mscale;

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 sun_dir = length(sun_direction) > 0.0001 ? normalize(sun_direction) : vec3(0.45, 0.78, 0.44);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);

	// Shading mây 3 tầng màu họa tiết Ghibli/FOXY: kết hợp hướng nắng và AO kẽ múi mây từ vertex color
	float ndl = clamp(dot(n, sun_dir) * 0.56 + 0.44 + n.y * 0.14, 0.0, 1.0);
	float shade = clamp(ndl * 0.65 + v_color.r * 0.42 + (v_color.g - 0.5) * 0.12 - 0.04, 0.0, 1.0);

	vec3 col = mix(shadow_color, mid_color, smoothstep(0.14, 0.54, shade));
	col = mix(col, lit_color, smoothstep(0.50, 0.92, shade));

	// Viền nắng sáng dịu ở chóp múi mây đón sáng (giữ khối cầu múi mây không bị bệt trắng)
	float fresnel = pow(clamp(1.0 - max(dot(n, view_dir), 0.0), 0.0, 1.0), 2.5);
	float rim_mask = fresnel * smoothstep(0.12, 0.82, dot(n, sun_dir) + n.y * 0.25);
	col = mix(col, rim_color, rim_mask * 0.28);

	// Làm mềm chân cụm mây nơi tiếp giáp mặt biển mây nền
	float local_cloud_y = abs(v_custom.w) > 0.001 ? v_custom.w : cloud_y;
	float base_t = 1.0 - smoothstep(local_cloud_y - 0.8, local_cloud_y + max(base_blend_span, 0.1), v_world_pos.y);
	col = mix(col, mix(shadow_color, mid_color, 0.72), clamp(base_t * 0.48, 0.0, 0.55));

	// Hòa mù dần về đường chân trời
	float cam_dist = length(v_world_pos.xz - CAMERA_POSITION_WORLD.xz);
	float horiz_t = smoothstep(horizon_fade_start, max(horizon_fade_end, horizon_fade_start + 1.0), cam_dist);
	float mist = clamp(horiz_t * 0.65 + clamp(v_custom.z, 0.0, 0.9) * 0.35, 0.0, 0.82);
	ALBEDO = mix(col, horizon_color, mist);
}
