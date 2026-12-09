shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader lưỡi sóng băng đa lớp chuẩn hiệu ứng boss (FBM hữu cơ + horn_taper 2 sừng nhọn + wall_press ép tường).
// mode 0 = Lưỡi liềm sóng băng bay (1H_slash / 2H_attack); mode 1 = Vệt chém swing smear gắn theo nhát vung dao.
uniform int mode = 0;
uniform vec4 deep_color : source_color = vec4(0.02, 0.20, 0.58, 1.0);
uniform vec4 body_color : source_color = vec4(0.11, 0.66, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 6.0) = 1.85;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float wall_press : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float streak_speed : hint_range(0.0, 14.0) = 6.5;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.55 * value_noise(p);
	v += 0.30 * value_noise(p * 2.17 + vec2(13.7, 7.3));
	v += 0.15 * value_noise(p * 4.41 - vec2(5.1, 19.2));
	return v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 col = body_color.rgb;
	float alpha = 0.0;
	float hdr = intensity;

	if (mode == 0) {
		// Lưỡi liềm băng cong 2 sừng sắc nét: p.y = +1 là mũi bay tới, p.y = -1 là đuôi gió lạnh.
		float curvature = mix(1.44, 0.20, wall_press);
		float front = mix(0.86, 0.94, wall_press) - p.x * p.x * curvature;
		float back_dist = front - p.y;
		float x_ratio = clamp(abs(p.x) / 0.96, 0.0, 1.0);
		float horn_taper = pow(max(1.0 - x_ratio * x_ratio, 0.0), 0.76);

		float flow = fbm(vec2(p.x * 4.6 - sign(p.x) * TIME * 3.4 + seed, back_dist * 3.8 - TIME * streak_speed));
		float ribbon = 0.5 + 0.5 * sin((p.x * 7.2 - back_dist * 5.2) + flow * 3.8 - TIME * (streak_speed * 1.35));
		float tail_len = mix(1.26, 0.42, wall_press) * horn_taper * (0.64 + 0.40 * flow + 0.24 * ribbon);

		float leading = smoothstep(-0.045, 0.038, back_dist);
		float body = leading * (1.0 - smoothstep(tail_len * 0.44, max(0.06, tail_len), back_dist));
		float edge_core = leading * (1.0 - smoothstep(0.035, max(0.065, 0.28 * horn_taper), back_dist));
		float tail_zone = smoothstep(0.18 * horn_taper, max(0.22, tail_len * 0.92), back_dist);
		float wisp_cut = smoothstep(0.22, 0.76, flow * 0.62 + ribbon * 0.38);

		// Hạt tinh thể tuyết li ti văng theo phần đuôi gió lạnh.
		float crystal_spark = smoothstep(0.76, 0.92, value_noise(vec2(p.x * 16.0, back_dist * 14.0 - TIME * 12.0))) * tail_zone * body;
		float shaped = body * mix(1.0, wisp_cut, tail_zone * 0.68);
		float press_fade = 1.0 - smoothstep(0.42, 1.0, wall_press);
		float diss_fade = 1.0 - dissolve;

		col = mix(deep_color.rgb, body_color.rgb, smoothstep(0.0, 0.72, 1.0 - tail_zone));
		col = mix(col, mix(body_color.rgb, core_color.rgb, 0.55), clamp(ribbon * 0.42 + edge_core * 0.65, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(pow(edge_core, 1.35) * (0.95 + wall_press * 0.35) + crystal_spark * 0.9, 0.0, 1.0));
		alpha = clamp((shaped + crystal_spark * 0.55) * press_fade * diss_fade, 0.0, 1.0);
		hdr = intensity * mix(0.82, 1.65, max(edge_core, wall_press * 0.7));
	} else {
		// mode 1: Vệt chém cận chiến swing smear gắn quanh vòng vung dao (UV.x = tiến độ vòng chém, UV.y = bề ngang lưỡi).
		float tail = progress * 1.32 - UV.x;
		float slice = smoothstep(0.0, 0.045, tail) * (1.0 - smoothstep(0.32, 0.76, tail));
		float n = fbm(vec2(UV.x * 9.0 - TIME * 8.0 + seed, UV.y * 5.0));
		float outer_edge = smoothstep(0.54, 0.94, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
		float blade_width = smoothstep(0.06, 0.42, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));
		float start_end = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
		float wisp = smoothstep(0.24, 0.76, n + outer_edge * 0.55);

		col = mix(deep_color.rgb, body_color.rgb, clamp(UV.y * 0.9 + n * 0.35, 0.0, 1.0));
		col = mix(col, core_color.rgb, clamp(outer_edge * 0.95 + pow(slice, 1.6) * 0.42, 0.0, 1.0));
		alpha = clamp(slice * blade_width * start_end * mix(0.55, 1.0, wisp) * (1.0 - smoothstep(0.72, 1.0, progress)), 0.0, 1.0);
		hdr = intensity * mix(0.95, 1.55, outer_edge);
	}

	if (alpha < 0.015) {
		discard;
	}
	// Trong chế độ unshaded, nhân trực tiếp ALBEDO > 1.0 để Compatibility/WebGL nhận HDR bloom sắc nét.
	ALBEDO = col * hdr;
	ALPHA = alpha;
}
