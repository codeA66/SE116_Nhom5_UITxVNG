shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
// Sàn băng của chiêu Băng Giá trên một PlaneMesh 2x2 (scale = bán kính): mặt băng lan từ tâm theo progress,
// vết nứt kiểu tinh thể (voronoi), mép sóng sáng chạy ở rìa vùng đã lan; fade làm cả mặt tan dần.

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ice_color : source_color = vec4(0.72, 0.9, 1.0, 0.42);
uniform vec4 crack_color : source_color = vec4(0.95, 0.99, 1.0, 0.85);
uniform vec4 wave_color : source_color = vec4(0.85, 0.97, 1.0, 1.0);
uniform float crack_scale = 5.0;
uniform float crack_width : hint_range(0.0, 0.3) = 0.06;
uniform float wave_width : hint_range(0.01, 0.5) = 0.12;
uniform float edge_soft : hint_range(0.01, 0.5) = 0.18;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Khoảng cách tới đường biên giữa hai ô voronoi gần nhất: nhỏ = đang trên vết nứt
float voronoi_edge(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + hash2(cell + o) - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p);
	// Vùng đã lan (progress) và mép ngoài mềm tại bán kính 1
	float front = progress;
	float inside = 1.0 - smoothstep(front - 0.02, front, dist);
	float rim = 1.0 - smoothstep(1.0 - edge_soft, 1.0, dist);
	float crack = 1.0 - smoothstep(0.0, crack_width, voronoi_edge(p * crack_scale));
	// Mép sóng: dải sáng ngay sau tuyến đầu, tắt khi lan xong
	float wave = (1.0 - smoothstep(0.0, wave_width, abs(dist - front))) * (1.0 - step(0.999, progress));
	vec4 col = mix(ice_color, crack_color, crack * 0.8);
	col = mix(col, wave_color, wave);
	float alpha = max(col.a * inside * rim, wave * rim);
	ALBEDO = col.rgb;
	ALPHA = alpha * (1.0 - fade);
}
