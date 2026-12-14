// Biển mây Worley cumulus nhiều tầng parallax nổi khối 3D theo bảng màu FOXY. Opaque, unshaded, 0 CPU: siêu nhẹ WebGL2 & Mobile.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D cloud_noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color_deep : source_color = vec3(0.32, 0.54, 0.69);
uniform vec3 color_mid : source_color = vec3(0.52, 0.72, 0.82);
uniform vec3 color_top : source_color = vec3(0.81, 0.89, 0.91);
uniform vec3 color_sun : source_color = vec3(0.97, 0.96, 0.91);
uniform vec3 color_horizon : source_color = vec3(0.72, 0.87, 0.90);
// Khoảng cách bắt đầu / hoàn tất hòa vào đường chân trời (m)
uniform float horizon_fade_start : hint_range(50.0, 900.0) = 240.0;
uniform float horizon_fade_end : hint_range(100.0, 1500.0) = 620.0;
// Hướng gió và hướng nắng trên mặt XZ
uniform vec2 wind_direction = vec2(0.55, -1.0);
uniform vec2 sun_direction_xz = vec2(0.55, 0.72);
uniform float drift_speed : hint_range(0.0, 10.0) = 1.35;
// Một tile Worley (chứa 4x4 cụm bông) trải rộng 34m -> mỗi cụm ~8.5m, cuộn rõ khối không vụn
uniform float cloud_scale : hint_range(1.0, 200.0) = 34.0;
// Độ lệch parallax (m) giữa tầng đáy và tầng mây nổi trên
uniform float parallax_depth : hint_range(0.0, 25.0) = 9.0;
// Ngưỡng phủ mây và độ mềm bờ mây
uniform float mid_threshold : hint_range(0.0, 1.0) = 0.30;
uniform float top_threshold : hint_range(0.0, 1.0) = 0.44;
uniform float sun_threshold : hint_range(0.0, 1.0) = 0.64;
uniform float edge_softness : hint_range(0.001, 0.25) = 0.090;
// Độ kéo dài cụm mây theo hướng gió
uniform float stretch : hint_range(1.0, 6.0) = 1.18;

varying vec2 world_xz;
varying vec3 world_pos;

vec2 to_wind_uv(vec2 xz, vec2 dir, vec2 side, float scale) {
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

	float safe_scale = max(cloud_scale, 0.5);
	vec2 uv_top = to_wind_uv(world_xz, dir, side, safe_scale);
	vec2 uv_deep = to_wind_uv(deep_xz, dir, side, safe_scale * 1.48);
	vec2 flow = vec2(0.0, TIME * drift_speed / (safe_scale * stretch));

	// 1. Tầng nền sâu (R: Worley lớn, B: mảng mây rộng) tạo thung lũng mây lam-ngọc dịu
	vec4 deep_tex = texture(cloud_noise_tex, uv_deep - flow * 0.38 + vec2(0.23, 0.41));
	float deep_d = deep_tex.r * 0.62 + deep_tex.b * 0.38;
	float deep_band = smoothstep(mid_threshold - edge_softness, mid_threshold + edge_softness + 0.16, deep_d);
	vec3 col_bg = mix(color_deep, color_mid, deep_band);
	col_bg = mix(col_bg, color_top, smoothstep(0.56, 0.88, deep_d) * 0.46);

	// 2. Tầng cumulus chính: lấy mẫu Worley R + chi tiết rìa G, uốn nhẹ bằng kênh B/G
	vec4 warp_tex = texture(cloud_noise_tex, uv_top * 0.75 - flow * 0.65 + vec2(0.17, 0.63));
	vec2 sample_uv = uv_top - flow + (warp_tex.bg - 0.5) * 0.065;
	vec4 top_tex = texture(cloud_noise_tex, sample_uv);
	float top_d = clamp(top_tex.r * 0.68 + top_tex.g * 0.32, 0.0, 1.0);

	// 3. Chiếu sáng 3D giả lập: lấy mẫu lệch về hướng mặt trời để tách đỉnh sáng kem & bụng mây râm xanh
	vec2 sun_offset = vec2(dot(sun_xz, side), dot(sun_xz, dir) / stretch) * 0.022;
	vec4 sun_tex = texture(cloud_noise_tex, sample_uv + sun_offset);
	float sun_d = sun_tex.r * 0.68 + sun_tex.g * 0.32;
	float relief = clamp((top_d - sun_d) * 3.2 + 0.50, 0.0, 1.0);

	float aa = max(fwidth(top_d), edge_softness);
	float puff_alpha = smoothstep(top_threshold - aa * 1.25, top_threshold + aa * 1.15, top_d);
	float crest = smoothstep(sun_threshold - aa, sun_threshold + aa * 0.85, top_d * 0.64 + relief * 0.44);

	vec3 puff_belly = mix(color_deep, color_mid, 0.55);
	vec3 puff_col = mix(puff_belly, color_top, clamp(relief * 0.80 + 0.22, 0.0, 1.0));
	puff_col = mix(puff_col, color_sun, crest * 0.86);

	// 4. Cụm chóp mây nhỏ sắc nét + vệt gió mảnh (kênh G & A)
	vec4 crown_tex = texture(cloud_noise_tex, uv_top * 1.45 - flow * 1.35 + (warp_tex.rg - 0.5) * 0.04);
	float crown_mask = smoothstep(0.56, 0.82, crown_tex.g) * smoothstep(0.38, 0.68, top_d);
	float wisp_mask = smoothstep(0.68, 0.92, crown_tex.a) * 0.16;

	vec3 final_col = mix(col_bg, puff_col, puff_alpha * 0.94);
	final_col = mix(final_col, color_sun, crown_mask * 0.44);
	final_col = mix(final_col, color_sun, wisp_mask);

	// Hòa mượt biên biển mây vào đường chân trời
	float horiz_dist = length(world_xz - CAMERA_POSITION_WORLD.xz);
	float horiz_t = smoothstep(horizon_fade_start, max(horizon_fade_end, horizon_fade_start + 10.0), horiz_dist);
	ALBEDO = mix(final_col, color_horizon, horiz_t);
}
