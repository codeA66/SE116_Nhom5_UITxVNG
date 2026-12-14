shader_type spatial;
// Chỉ báo ngắm cảm ứng vẽ trên mặt đất (kiểu Liên Quân): vòng tầm mờ sáng dần ra mép, dải chiêu có vạch chạy về phía
// trước + mũi tên, vòng tròn điểm rơi / vùng quanh người có nhịp lan. Mọi kích thước tính bằng mét quanh chân cáo
// (VERTEX.xz * extent), nên một mặt phẳng phóng theo extent vẽ được mọi hình. Hình nào không dùng thì độ dài / bán kính 0.
// Tắt depth test để nền gồ ghề không che mất chỉ báo.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix;

uniform float extent = 1.0;
uniform vec4 tint : source_color = vec4(0.98, 0.9, 0.72, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
// Vòng tầm dùng màu trung tính (không nhuộm theo chiêu) để nền không bị đục, chỉ hình chiêu mang màu kỹ năng
uniform vec4 range_color : source_color = vec4(0.86, 0.94, 1.0, 1.0);
// Viền hình chiêu: màu kỹ năng pha trắng bấy nhiêu
uniform float rim_whiten = 0.55;
uniform vec4 cancel_color : source_color = vec4(0.92, 0.3, 0.27, 1.0);
uniform float cancel = 0.0;

// Vòng tầm
uniform float range_radius = 0.0;
uniform float range_fill_center = 0.02;
uniform float range_fill_edge = 0.18;
uniform float range_rim_alpha = 0.6;

// Dải chiêu: từ band_origin theo band_dir, đoạn [band_start, band_start + band_length], rộng band_w0 -> band_w1
uniform vec2 band_origin = vec2(0.0);
uniform vec2 band_dir = vec2(0.0, -1.0);
uniform float band_start = 0.0;
uniform float band_length = 0.0;
uniform float band_w0 = 1.0;
uniform float band_w1 = 1.0;
uniform float arrow = 0.0;
uniform float band_fill_near = 0.22;
uniform float band_fill_far = 0.55;

// Vòng tròn: điểm rơi / vòng nổ / vùng quanh người
uniform vec2 disc_center = vec2(0.0);
uniform float disc_radius = 0.0;
uniform float disc_fill = 0.32;

// Viền (m), vạch chạy và nhịp lan
uniform float rim_width = 0.1;
uniform float flow_speed = 2.6;
uniform float flow_spacing = 1.3;
uniform float flow_alpha = 0.3;
uniform float pulse_speed = 0.8;
uniform float pulse_alpha = 0.45;

varying vec2 local;

void vertex() {
	local = VERTEX.xz;
}

// Phủ lớp màu (c, a) lên trên kết quả hiện có
vec4 over(vec4 base, vec3 c, float a) {
	float out_a = a + base.a * (1.0 - a);
	if (out_a < 0.0001) {
		return vec4(0.0);
	}
	return vec4((c * a + base.rgb * base.a * (1.0 - a)) / out_a, out_a);
}

// Viền nằm phía trong hình, sd < 0 là bên trong
float rim(float sd, float aa) {
	return 1.0 - smoothstep(rim_width, rim_width + aa, abs(sd + rim_width));
}

void fragment() {
	vec2 p = local * extent;
	float aa = max(length(fwidth(p)), 0.002);
	vec3 base = mix(tint.rgb, cancel_color.rgb, cancel);
	vec3 edge = mix(mix(tint.rgb, rim_color.rgb, rim_whiten), mix(cancel_color.rgb, vec3(1.0), 0.25), cancel);
	vec3 range_base = mix(range_color.rgb, cancel_color.rgb, cancel);
	vec3 range_edge = mix(rim_color.rgb, mix(cancel_color.rgb, vec3(1.0), 0.25), cancel);
	vec4 color = vec4(0.0);

	if (range_radius > 0.0) {
		float r = length(p);
		float sd = r - range_radius;
		float inside = 1.0 - smoothstep(0.0, aa, sd);
		float k = clamp(r / range_radius, 0.0, 1.0);
		color = over(color, range_base, mix(range_fill_center, range_fill_edge, k * k * k) * inside);
		color = over(color, range_edge, range_rim_alpha * rim(sd, aa) * inside);
	}

	if (band_length > 0.0) {
		vec2 q = p - band_origin;
		vec2 side_axis = vec2(-band_dir.y, band_dir.x);
		float along = dot(q, band_dir) - band_start;
		float across = abs(dot(q, side_axis));
		float t = clamp(along / band_length, 0.0, 1.0);
		float head = arrow > 0.5 ? min(band_w1 * 0.9, band_length * 0.4) : 0.0;
		float body_end = band_length - head;
		float half_w = mix(band_w0, band_w1, clamp(along / max(body_end, 0.001), 0.0, 1.0)) * 0.5;
		float sd = max(max(-along, along - body_end), across - half_w);
		if (head > 0.0) {
			// Mũi tên rộng hơn thân, thu nhọn tới đầu dải
			float head_half = band_w1 * 0.75;
			float s = along - body_end;
			float slope = head_half / head;
			float sd_head = max(max(-s, s - head), (across - head_half + s * slope) / sqrt(1.0 + slope * slope));
			sd = min(sd, sd_head);
		}
		float inside = 1.0 - smoothstep(0.0, aa, sd);
		// Gần chân nhạt, ra xa đậm dần như Liên Quân; vạch chữ V chạy về phía trước
		float fill = mix(band_fill_near, band_fill_far, t) * smoothstep(0.0, min(0.5, band_length * 0.3), along);
		float c = fract((along - across * 0.7 - TIME * flow_speed) / flow_spacing);
		float stripe = smoothstep(0.0, 0.12, c) * (1.0 - smoothstep(0.22, 0.38, c));
		color = over(color, base, (fill + flow_alpha * stripe * t) * inside);
		color = over(color, edge, 0.85 * rim(sd, aa) * inside);
	}

	if (disc_radius > 0.0) {
		float d = length(p - disc_center);
		float sd = d - disc_radius;
		float inside = 1.0 - smoothstep(0.0, aa, sd);
		float k = clamp(d / disc_radius, 0.0, 1.0);
		color = over(color, base, disc_fill * (0.45 + 0.55 * k * k) * inside);
		// Vòng lan từ tâm ra mép, mờ dần khi tới mép
		float phase = fract(TIME * pulse_speed);
		float pulse = 1.0 - smoothstep(rim_width, rim_width + aa, abs(d - phase * disc_radius));
		color = over(color, base, pulse_alpha * (1.0 - phase) * pulse * inside);
		color = over(color, edge, 0.9 * rim(sd, aa) * inside);
	}

	if (color.a < 0.004) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
