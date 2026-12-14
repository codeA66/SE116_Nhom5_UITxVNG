shader_type canvas_item;
// Nền màn Tab kiểu Death's Door: cảnh game phía sau làm mờ (mip của screen texture, cùng cách discovery_blur đã chạy trên
// Compatibility) rồi tối dần ra mép. Phủ kín (alpha 1) để mọi thứ phía dưới không lộ nét sắc.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 shade_color : source_color = vec4(0.03, 0.035, 0.05, 1.0);
// Mức mip đọc ảnh cảnh: càng lớn càng mờ
uniform float blur_lod : hint_range(0.0, 6.0) = 3.0;
// Độ tối toàn màn và độ tối thêm ở mép
uniform float base_dim : hint_range(0.0, 1.0) = 0.55;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.7;
uniform float inner_radius : hint_range(0.0, 1.5) = 0.35;
uniform float outer_radius : hint_range(0.0, 2.0) = 1.05;
// Giảm độ đậm màu cảnh phía sau để màu của đồ vật trên menu nổi hơn
uniform float desaturate : hint_range(0.0, 1.0) = 0.45;
// Mép tối đi trước tâm, cùng một lần đọc cảnh cho toàn bộ chuyển động.
uniform float veil : hint_range(0.0, 1.0) = 0.0;
// Tâm UV, bán kính theo chiều cao màn hình và tiến độ mở Tab.
uniform vec4 focus_light = vec4(0.0);

vec3 selection_glow(vec2 point, float t) {
	float pulse = smoothstep(0.07, 0.34, t) * (1.0 - smoothstep(0.34, 0.92, t));
	vec2 tip = vec2(1.78 - 0.72 * smoothstep(0.06, 0.52, t), 0.46 - 0.92 * smoothstep(0.12, 0.88, t));
	vec2 d = abs(point * sign(point.x) - tip);
	float rays = max(1.0 - dot(d, vec2(1.65, 32.0)), 1.0 - dot(d, vec2(31.0, 4.0)));
	float star = max(0.0, rays) + 0.55 / (1.0 + 125.0 * dot(d, d));
	float halo = 1.0 - smoothstep(0.45, 2.0, length(point));
	return pulse * (vec3(1.0, 0.94, 0.78) * star + vec3(0.35, 0.27, 0.15) * halo * halo);
}

void fragment() {
	vec2 centered = (UV - 0.5) * vec2(1.6, 1.0);
	float radius = length(centered);
	float front = smoothstep(0.0, 1.0, veil + (radius - 0.46) * 2.6 * veil * (1.0 - veil));
	vec3 scene = textureLod(screen_texture, SCREEN_UV, blur_lod + 1.6 * front).rgb;
	float grey = dot(scene, vec3(0.299, 0.587, 0.114));
	scene = mix(scene, vec3(grey), mix(desaturate, 1.0, 0.42 * front));
	float edge = smoothstep(inner_radius, outer_radius, radius);
	float shade = clamp(base_dim + edge * edge_strength + (front - veil) * 0.66, 0.0, 1.0);
	// Hạ riêng vùng sáng như mặt nước để chữ trên nền tối không bị chìm.
	shade = mix(shade, 1.0, front * (0.20 + 0.45 * grey));
	vec3 background = mix(scene, shade_color.rgb, shade);
	if (focus_light.z > 0.0) {
		vec2 point = (UV - focus_light.xy) / focus_light.z;
		point.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		if (dot(point, point) < 6.25) {
			background += selection_glow(point, focus_light.w);
		}
	}
	COLOR = vec4(background, 1.0);
}
