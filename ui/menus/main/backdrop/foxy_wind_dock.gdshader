shader_type canvas_item;
// Nền menu "bến gió": sương trôi + ánh sáng sống. Ba nhịp chồng nhau để mắt thấy tự nhiên, không lặp đều:
// nhanh và nhẹ (ngọn lửa run), vừa (cơn gió làm lửa chao, khớp chu kỳ gió của cờ / khăn / hạt cỏ),
// chậm và rộng (nắng quanh lâu đài thở, bóng mây trôi qua). Mọi dao động biên độ nhỏ, không chớp gắt.
// Toạ độ đo bằng điểm ảnh trên tranh gốc 1672x941 (UV = px / cỡ tranh).
// Tất cả trong một lượt vẽ có sẵn: không thêm node, không script mỗi frame.

uniform float fog_strength : hint_range(0.0, 0.2) = 0.11;
uniform float fog_speed : hint_range(0.0, 0.15) = 0.04;

group_uniforms lantern;
uniform vec2 lantern_center = vec2(0.597, 0.322);
uniform float lantern_strength : hint_range(0.0, 0.3) = 0.085;
// Ngọn lửa run: biên độ quanh mức trung bình (0.1 = ±10%)
uniform float flicker_amount : hint_range(0.0, 0.4) = 0.11;
uniform float flicker_speed : hint_range(0.1, 3.0) = 1.0;
// Ánh hắt: chỉ chỗ tranh đã vẽ sáng ấm (cột đá, vòm, nền bến, lưng Foxy) sáng tối theo đèn
uniform vec2 spill_radius = vec2(0.30, 0.56);
uniform float spill_strength : hint_range(0.0, 1.0) = 0.4;
// Độ ấm (đỏ trừ lam) của điểm ảnh bắt đầu / đủ để tính là chỗ được đèn rọi
uniform vec2 spill_warmth = vec2(0.06, 0.3);

group_uniforms gust;
// Phải bằng gust_interval của cloth_wave để lửa chao đúng lúc vải bị thổi
uniform float gust_interval : hint_range(1.0, 12.0) = 5.2;
uniform float gust_delay : hint_range(0.0, 3.0) = 0.3;
// Lửa tối đi bấy nhiêu ở đỉnh cơn gió rồi bùng lại
uniform float gust_dip : hint_range(0.0, 0.6) = 0.25;

group_uniforms sky;
uniform vec2 rays_center = vec2(0.88, 0.14);
uniform vec2 rays_radius = vec2(0.17, 0.2);
uniform float rays_breath : hint_range(0.0, 0.3) = 0.1;
uniform float rays_period : hint_range(4.0, 40.0) = 16.0;
// Bóng mây trôi ngang qua lâu đài
uniform float cloud_shadow : hint_range(0.0, 0.2) = 0.06;
uniform float cloud_period : hint_range(8.0, 60.0) = 25.0;

group_uniforms windows;
// Ô cửa sổ sáng trong thành xa (xy = tâm UV, z = bán kính UV, w = lệch pha)
uniform vec4 window_a = vec4(0.9689, 0.4911, 0.012, 0.0);
uniform vec4 window_b = vec4(0.9396, 0.5250, 0.010, 2.3);
uniform float window_twinkle : hint_range(0.0, 0.6) = 0.25;

group_uniforms launch;
// Hiệu ứng vào game (DockBackdrop.play_launch đặt): đèn bùng sáng; tối dần do script làm trên cả node
uniform float launch_flare : hint_range(0.0, 1.0) = 0.0;

float ellipse_mask(vec2 uv, vec2 center, vec2 radius) {
	vec2 scaled = (uv - center) / radius;
	return 1.0 - smoothstep(0.18, 1.0, dot(scaled, scaled));
}

// Cùng hình dạng cơn gió với cloth_wave
float gust(float time) {
	float p = fract(time / gust_interval);
	return smoothstep(0.02, 0.26, p) * (1.0 - smoothstep(0.30, 0.74, p));
}

// Lửa run: các sóng có tần số không chia hết cho nhau nên không bao giờ lặp đều; trả về -1..1
float flame_noise(float t) {
	return 0.45 * sin(t * 7.3) + 0.3 * sin(t * 12.7 + 1.7) + 0.25 * sin(t * 3.1 + 0.4) * sin(t * 0.83);
}

// Modulate của node (và node cha) đi qua màu đỉnh; fragment ghi đè COLOR nên phải giữ lại để tối dần khi vào game
varying vec4 node_modulate;

void vertex() {
	node_modulate = COLOR;
}

void fragment() {
	vec2 uv = UV;
	vec3 art = texture(TEXTURE, uv).rgb;
	vec3 base = art;

	// Sương: hai dải trôi lệch tốc độ sau bến
	float drift = uv.x - TIME * fog_speed;
	float upper_band = ellipse_mask(uv, vec2(0.842, 0.518), vec2(0.218, 0.069));
	float lower_band = ellipse_mask(uv, vec2(0.901, 0.646), vec2(0.199, 0.070));
	float upper_wisp = smoothstep(-0.65, 0.95, sin(drift * 26.0 + uv.y * 22.0) + 0.35 * sin(drift * 55.0 - uv.y * 34.0));
	float lower_wisp = smoothstep(-0.65, 0.95, sin((uv.x - TIME * fog_speed * 1.65) * 34.0 - uv.y * 20.0));
	float behind_foxy = smoothstep(0.83, 1.18, length((uv - vec2(0.700, 0.644)) / vec2(0.087, 0.154)));
	float mist = max(upper_band * upper_wisp, lower_band * lower_wisp) * behind_foxy;
	art = mix(art, vec3(0.69, 0.82, 0.84), mist * fog_strength);

	// Độ sáng ngọn lửa: 1 = trung bình; run nhanh, chao theo gió, bùng khi vào game
	float t = TIME * flicker_speed;
	float light = 1.0 + flicker_amount * flame_noise(t) - gust_dip * gust(TIME - gust_delay);
	light += launch_flare * 1.6;

	// Ánh hắt: nhân lên chỗ tranh đã vẽ được đèn rọi, nên lệch khỏi mức trung bình mới thấy sáng / tối
	float warmth = smoothstep(spill_warmth.x, spill_warmth.y, base.r - base.b);
	float reach = ellipse_mask(uv, lantern_center + vec2(0.0, spill_radius.y * 0.5), spill_radius);
	art *= 1.0 + (light - 1.0) * spill_strength * warmth * reach;

	// Quầng quanh chính chiếc đèn
	float lamp = ellipse_mask(uv, lantern_center, vec2(0.074, 0.108));
	art += vec3(1.0, 0.56, 0.22) * lamp * lamp * lantern_strength * (0.6 * light);

	// Nắng lâu đài thở chậm, bóng mây trôi qua theo chiều ngang
	float sun = ellipse_mask(uv, rays_center, rays_radius);
	float breath = sin(TIME * TAU / rays_period);
	float cloud_x = fract(TIME / cloud_period) * 1.6 - 0.3;
	float cloud = ellipse_mask(uv, vec2(cloud_x, 0.25), vec2(0.18, 0.3));
	float sky_mask = smoothstep(0.55, 0.85, uv.x);
	art *= 1.0 + sun * rays_breath * breath - cloud * sky_mask * cloud_shadow;

	// Cửa sổ xa: mỗi ô một nhịp riêng
	float wa = ellipse_mask(uv, window_a.xy, vec2(window_a.z, window_a.z * 1.78));
	float wb = ellipse_mask(uv, window_b.xy, vec2(window_b.z, window_b.z * 1.78));
	float ta = 0.5 + 0.5 * sin(TIME * 0.71 + window_a.w) * sin(TIME * 1.13);
	float tb = 0.5 + 0.5 * sin(TIME * 0.53 + window_b.w) * sin(TIME * 0.97);
	art += vec3(1.0, 0.7, 0.4) * (wa * ta + wb * tb) * window_twinkle * warmth;

	COLOR = vec4(art, 1.0) * node_modulate;
}
