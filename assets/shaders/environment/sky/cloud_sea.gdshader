// Biển mây nhiều tầng cumulus bồng bềnh có ánh nắng tạo khối 3D giả lập, bảng màu sáng trong hợp tranh loading FOXY.
// Toạ độ theo world XZ để kích cỡ cụm mây ổn định trên mọi kích thước mặt phẳng. Opaque, unshaded: siêu nhẹ trên WebGL2 & Mobile.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color_deep : source_color = vec3(0.42, 0.62, 0.74);
uniform vec3 color_mid : source_color = vec3(0.60, 0.77, 0.85);
uniform vec3 color_top : source_color = vec3(0.84, 0.91, 0.92);
uniform vec3 color_sun : source_color = vec3(0.97, 0.97, 0.92);
uniform vec3 color_horizon : source_color = vec3(0.72, 0.87, 0.90);
// Khoảng cách bắt đầu / hoàn tất hòa vào đường chân trời (m) để không bao giờ lộ mép mặt phẳng
uniform float horizon_fade_start : hint_range(50.0, 900.0) = 240.0;
uniform float horizon_fade_end : hint_range(100.0, 1500.0) = 620.0;
// Hướng gió và hướng nắng trên mặt XZ (không cần chuẩn hoá)
uniform vec2 wind_direction = vec2(0.55, -1.0);
uniform vec2 sun_direction_xz = vec2(0.55, 0.72);
uniform float drift_speed : hint_range(0.0, 10.0) = 1.35;
// Cỡ cụm mây (m) — giữ ~13-16m để khung hình camera gameplay 38m thấy rõ nhiều cụm cumulus bồng bềnh
uniform float cloud_scale : hint_range(1.0, 200.0) = 14.0;
// Độ lệch parallax (m) giữa tầng đáy và tầng mây nổi trên
uniform float parallax_depth : hint_range(0.0, 25.0) = 8.5;
// Ngưỡng phủ mây và độ mềm bờ mây
uniform float mid_threshold : hint_range(0.0, 1.0) = 0.30;
uniform float top_threshold : hint_range(0.0, 1.0) = 0.44;
uniform float sun_threshold : hint_range(0.0, 1.0) = 0.66;
uniform float edge_softness : hint_range(0.001, 0.25) = 0.135;
// Độ kéo dài cụm mây theo hướng gió (1 = tròn bồng bềnh)
uniform float stretch : hint_range(1.0, 6.0) = 1.28;

varying vec2 world_xz;
varying vec3 world_pos;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Tạo cụm mây cumulus tròn đầy mềm mại (pillowy domes) thay vì mảng sọc phẳng hay chấm tương phản gắt
float cloud_billow(vec2 p) {
	float n0 = value_noise(p);
	float n1 = value_noise(p * 2.12 + vec2(11.3, 5.7));
	float n2 = value_noise(p * 4.35 + vec2(-6.4, 14.9));
	// Bẻ cong nhẹ tạo đỉnh tròn mềm kiểu mây cuộn tranh vẽ (billow lobes)
	float b0 = 1.0 - abs(n0 * 2.0 - 1.0);
	float b1 = 1.0 - abs(n1 * 2.0 - 1.0);
	float raw = mix(n0, b0, 0.42) * 0.56 + mix(n1, b1, 0.35) * 0.30 + n2 * 0.14;
	return smoothstep(0.18, 0.84, raw);
}

vec2 to_wind_space(vec2 xz, vec2 dir, vec2 side, float scale) {
	return vec2(dot(xz, side), dot(xz, dir) / stretch) / scale;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	world_xz = wp.xz;
}

void fragment() {
	vec2 dir = length(wind_direction) > 0.0001 ? normalize(wind_direction) : vec2(0.0, -1.0);
	vec2 side = vec2(-dir.y, dir.x);
	vec2 sun_xz = length(sun_direction_xz) > 0.0001 ? normalize(sun_direction_xz) : vec2(0.55, 0.72);
	vec3 view_dir = normalize(world_pos - CAMERA_POSITION_WORLD);
	vec2 deep_xz = world_xz + view_dir.xz / max(abs(view_dir.y), 0.32) * parallax_depth;

	float safe_scale = max(cloud_scale, 0.1);
	vec2 p_top = to_wind_space(world_xz, dir, side, safe_scale);
	vec2 p_deep = to_wind_space(deep_xz, dir, side, safe_scale * 1.48);
	vec2 flow = vec2(0.0, TIME * drift_speed / (safe_scale * stretch));

	// Tầng biển mây nền sâu phía dưới (thung lũng mây lam-ngọc dịu, trôi chậm tạo chiều sâu parallax)
	float deep_d = cloud_billow(p_deep - flow * 0.42 + vec2(3.7, 2.1));
	float deep_band = smoothstep(mid_threshold - edge_softness, mid_threshold + edge_softness + 0.18, deep_d);
	vec3 col_bg = mix(color_deep, color_mid, deep_band);
	col_bg = mix(col_bg, color_top, smoothstep(0.56, 0.90, deep_d) * 0.48);

	// Uốn nhẹ toạ độ tầng giữa để cụm cumulus cuộn tròn mềm mại như tranh vẽ
	vec2 warp = vec2(
		value_noise(p_top * 1.15 - flow * 0.72 + vec2(1.9, 6.2)) - 0.5,
		value_noise(p_top * 1.15 - flow * 0.72 + vec2(8.4, 2.7)) - 0.5
	) * 0.52;
	vec2 sample_top = p_top - flow + warp;
	float top_d = cloud_billow(sample_top);

	// Chiếu sáng giả lập 3D theo hướng nắng (mặt đón nắng sáng kem, bụng mây râm xanh dịu)
	vec2 sun_offset = vec2(dot(sun_xz, side), dot(sun_xz, dir) / stretch) * 0.24;
	float sun_d = cloud_billow(sample_top + sun_offset);
	float relief = clamp((top_d - sun_d) * 2.1 + 0.50, 0.0, 1.0);

	// Chuyển tiếp mượt mà giữ cảm giác biển mây dày bồng bềnh (không hở mảng xanh gắt)
	float aa = max(fwidth(top_d), edge_softness);
	float puff_alpha = smoothstep(top_threshold - aa * 1.4, top_threshold + aa * 1.4, top_d);
	float crest = smoothstep(sun_threshold - aa * 1.1, sun_threshold + aa * 1.0, top_d * 0.66 + relief * 0.42);

	vec3 puff_shadow = mix(color_deep, color_mid, 0.68);
	vec3 puff_col = mix(puff_shadow, color_top, clamp(relief * 0.78 + 0.24, 0.0, 1.0));
	puff_col = mix(puff_col, color_sun, crest * 0.78);

	// Tầng chóp mây nhỏ bồng bềnh (scale ~8.5m) để camera gameplay 38m thấy chi tiết mây cuộn sống động
	vec2 p_crown = to_wind_space(world_xz, dir, side, safe_scale * 0.62) - flow * 1.25 + warp * 0.65;
	float crown_d = value_noise(p_crown) * 0.65 + value_noise(p_crown * 2.2 + vec2(-3.1, 7.4)) * 0.35;
	float crown_sun = value_noise(p_crown + sun_offset * 0.85) * 0.65 + value_noise((p_crown + sun_offset * 0.85) * 2.2 + vec2(-3.1, 7.4)) * 0.35;
	float crown_relief = clamp((crown_d - crown_sun) * 2.5 + 0.52, 0.0, 1.0);
	float crown_mask = smoothstep(0.50, 0.78, crown_d) * smoothstep(0.32, 0.65, top_d);
	vec3 crown_col = mix(color_top, color_sun, clamp(crown_relief * 0.85, 0.0, 1.0));

	// Vệt mây gió mảnh lướt nhẹ
	float wisp = value_noise(vec2(p_top.x * 2.6, p_top.y * 0.78) - flow * 1.75 + vec2(5.1, -3.3));
	float wisp_mask = smoothstep(0.68, 0.93, wisp) * 0.18;

	vec3 final_col = mix(col_bg, puff_col, puff_alpha * 0.92);
	final_col = mix(final_col, crown_col, crown_mask * 0.58);
	final_col = mix(final_col, color_sun, wisp_mask);

	// Hòa mượt biên biển mây vào đường chân trời để không bao giờ thấy cạnh hình vuông của PlaneMesh
	float horiz_dist = length(world_xz - CAMERA_POSITION_WORLD.xz);
	float horiz_t = smoothstep(horizon_fade_start, max(horizon_fade_end, horizon_fade_start + 10.0), horiz_dist);
	ALBEDO = mix(final_col, color_horizon, horiz_t);
}
