shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Màn năng lượng phủ kín vòm cổng đền ở hub. Một shader, đổi họa tiết theo nguyên tố khu đích (motif).
// motif: 0 gió, 1 lửa, 2 băng, 3 sét, 4 trơn (chỉ màu).

uniform vec4 deep_color : source_color = vec4(0.07, 0.17, 0.23, 1.0);
uniform vec4 veil_color : source_color = vec4(0.25, 0.59, 0.66, 1.0);
uniform vec4 rim_color : source_color = vec4(0.62, 0.91, 0.96, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.85, 0.99, 1.0, 1.0);
uniform int motif = 0;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.30;
uniform float drift_speed : hint_range(0.0, 2.0) = 0.25;
uniform float motif_strength : hint_range(0.0, 1.5) = 1.0;
// 0 = chưa hiện, 1 = phủ kín vòm (màn dâng từ chân lên)
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
// Nhịp loé khi player chui vào, 0..1
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
// 1 = cổng khóa: chỉ còn viền rune mờ
uniform float dormant : hint_range(0.0, 1.0) = 0.0;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(83.23, 47.17))) * 3829.17);
}

// Đốm sáng bay lên theo lưới ô; mỗi ô tối đa một đốm nên chi phí cố định, không vòng lặp
float rising_sparks(vec2 uv, float t, vec2 grid, float rise, float density) {
	vec2 g = vec2(uv.x * grid.x, uv.y * grid.y + t * rise);
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float seed = grain(cell);
	vec2 offset = vec2(seed - 0.5, fract(seed * 7.31) - 0.5) * 0.55;
	offset.x += 0.16 * sin(t * 2.6 + seed * 6.28);
	float d = length((f - offset) * vec2(1.0, 0.62));
	float spark = 1.0 - smoothstep(0.035, 0.13, d);
	return spark * step(1.0 - density, seed) * (0.55 + 0.45 * sin(t * 8.0 + seed * 31.0));
}

// Gió: hai dải gió uốn lệch nhau dẫn mắt vào giữa + lõi mảnh để còn nét khi cổng nhỏ trên màn hình
vec2 wind_motif(vec2 p, float h, float t) {
	float left = -0.45 + 0.22 * sin(h * 5.8 - t * 1.6) + h * 0.11;
	float right = 0.46 + 0.24 * sin(h * 5.3 - t * 1.32 + 2.0) - h * 0.14;
	float da = abs(p.x - left);
	float db = abs(p.x - right);
	float lobe_a = 0.36 + 0.64 * smoothstep(-0.7, 0.95, sin(h * 12.0 - t * 4.5));
	float lobe_b = 0.38 + 0.62 * smoothstep(-0.6, 0.94, sin(h * 10.0 - t * 3.7 + 1.5));
	float fade = smoothstep(0.02, 0.22, h) * (1.0 - smoothstep(0.72, 0.98, h));
	float ribbon = ((1.0 - smoothstep(0.025, 0.155, da)) * lobe_a + (1.0 - smoothstep(0.021, 0.132, db)) * lobe_b) * fade;
	float thread = ((1.0 - smoothstep(0.018, 0.057, da)) * lobe_a * lobe_a
		+ (1.0 - smoothstep(0.013, 0.047, db)) * lobe_b * lobe_b) * fade;
	// Vệt gió ngắn bay chéo lên cho cảm giác luồng đang thổi vào trong
	float streak_axis = p.x * 0.55 + h * 1.3 - t * 1.1;
	float streak = smoothstep(0.86, 1.0, sin(streak_axis * 9.0)) * smoothstep(0.55, 1.0, sin(p.x * 3.1 - h * 4.0 + t * 0.7));
	return vec2(ribbon + streak * 0.35, thread + streak * 0.5);
}

// Lửa: lưỡi lửa liếm từ chân lên + gợn hơi nóng bốc lên + tàn lửa bay
vec2 fire_motif(vec2 uv, vec2 p, float h, float t) {
	float crest = 0.30 + 0.12 * sin(p.x * 6.5 + t * 2.7) + 0.07 * sin(p.x * 14.0 - t * 4.3) + 0.05 * sin(p.x * 23.0 + t * 6.1);
	float body = 1.0 - smoothstep(crest - 0.22, crest + 0.02, h);
	float tongue = (1.0 - smoothstep(0.0, 0.05, abs(h - crest))) * 0.8;
	float heat = sin((h - t * 0.85) * 26.0 + sin(p.x * 5.0 + t * 1.3) * 1.7);
	float haze = smoothstep(0.80, 1.0, heat) * smoothstep(0.15, 0.45, h) * (1.0 - smoothstep(0.80, 0.98, h));
	float embers = rising_sparks(uv, t, vec2(9.0, 7.0), 2.2, 0.42) * smoothstep(0.05, 0.25, h) * (1.0 - smoothstep(0.85, 1.0, h));
	return vec2(body * 0.75 + haze * 0.45, tongue + embers + haze * 0.35);
}

// Băng: vân tinh thể chéo lấp lánh chậm
vec2 ice_motif(vec2 p, float h, float t) {
	float a = abs(fract((p.x + h) * 4.2) - 0.5);
	float b = abs(fract((p.x - h) * 4.2 + 0.25) - 0.5);
	float facet = 1.0 - smoothstep(0.0, 0.06, min(a, b));
	float glint = smoothstep(0.92, 1.0, sin(p.x * 11.0 + h * 17.0 + t * 1.4));
	return vec2(facet * 0.35, facet * glint + glint * 0.3);
}

// Sét: tia gãy khúc chớp theo nhịp ở hai mép
vec2 thunder_motif(vec2 p, float h, float t) {
	float beat = step(0.82, fract(t * 0.9));
	float bolt_x = 0.62 * sign(sin(floor(t * 0.9) * 3.7)) + 0.08 * sin(h * 37.0 + floor(t * 6.0) * 5.1);
	float bolt = (1.0 - smoothstep(0.0, 0.025, abs(p.x - bolt_x))) * beat;
	float charge = 0.25 + 0.2 * sin(h * 9.0 - t * 3.0);
	return vec2(charge * 0.4, bolt);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float h = 1.0 - UV.y;
	float t = TIME * drift_speed;

	// Thu tròn bốn góc để màn không chồng lên trụ và sàn đá
	vec2 corner = abs(p) - vec2(0.77, 0.87);
	float shape = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - 0.106;
	float aa = max(fwidth(shape), 0.007);
	float boundary = 1.0 - smoothstep(-aa, aa, shape);
	float inset = max(-shape, 0.0);
	float border = 1.0 - smoothstep(0.004, 0.029 + aa, abs(inset - 0.022));
	float border_haze = 1.0 - smoothstep(0.016, 0.15, inset);

	// Màn dâng từ chân lên, mép trước gợn sóng và sáng hơn
	float front = reveal * 1.14 - 0.07 + 0.025 * sin(p.x * 9.0 + TIME * 3.0);
	float revealed = 1.0 - smoothstep(front - 0.05, front, h);
	float leading = (1.0 - smoothstep(0.0, 0.035, abs(h - front))) * step(0.001, reveal) * (1.0 - step(0.999, reveal));

	vec2 hollow = vec2(p.x * 0.97, (h - 0.37) * 1.30);
	float breath = sin(t * 1.7 + p.y * 2.7);
	float depth_lift = (1.0 - smoothstep(0.04, 0.83, length(hollow))) * (0.80 + breath * 0.12);
	float current = sin(p.x * 9.6 + h * 7.8 - t * 1.9 + 0.65 * sin(p.y * 5.3 + t));
	float mist = depth_lift * (0.72 + 0.24 * current);

	vec2 m = vec2(0.0);
	if (motif == 0) {
		m = wind_motif(p, h, t);
	} else if (motif == 1) {
		m = fire_motif(UV, p, h, t);
	} else if (motif == 2) {
		m = ice_motif(p, h, t);
	} else if (motif == 3) {
		m = thunder_motif(p, h, t);
	}
	m *= motif_strength;
	float body_mark = m.x;
	float bright_mark = m.y;

	// Gợn sóng loé ra từ chỗ player chạm (giữa chân cổng)
	float ring_radius = pulse * 1.9;
	float ring = exp(-abs(length(vec2(p.x, (h - 0.12) * 1.4)) - ring_radius) * 11.0) * (1.0 - pulse) * step(0.001, pulse);
	float flash = sin(clamp(pulse, 0.0, 1.0) * 3.14159);

	float crown = 0.70 + 0.28 * sin(h * 10.0 - t * 3.1 + p.x * 2.2);
	vec3 color = mix(deep_color.rgb, veil_color.rgb, clamp(mist + body_mark * 0.45, 0.0, 1.0));
	color = mix(color, rim_color.rgb, clamp(border * crown * 0.83 + border_haze * 0.23 + body_mark * 0.55, 0.0, 1.0));
	color = mix(color, highlight_color.rgb, clamp(bright_mark * 0.75 + leading + ring + border * border_haze * crown * 0.13, 0.0, 1.0));
	float glow = clamp(border * crown * 0.82 + bright_mark * 0.70 + body_mark * 0.20 + leading * 1.2 + ring, 0.0, 1.5);
	color += rim_color.rgb * glow * glow_strength + highlight_color.rgb * flash * 0.45;

	float alpha = clamp(0.62 + mist * 0.26 + body_mark * 0.18 + bright_mark * 0.20 + border * 0.26 + flash * 0.25, 0.0, 0.99);
	alpha = max(alpha * revealed, (leading + border * 0.35) * step(0.001, reveal));

	// Khóa: chỉ còn viền và vài rune mờ thở chậm, màu nhạt
	float rune = smoothstep(0.80, 1.0, sin(h * 31.0 + p.x * 3.0)) * border_haze * (0.5 + 0.5 * sin(TIME * 0.8 + h * 4.0));
	vec3 dormant_color = mix(deep_color.rgb, rim_color.rgb, 0.35 + rune * 0.4);
	float dormant_alpha = clamp(border * 0.45 + rune * 0.25, 0.0, 0.6);
	color = mix(color, dormant_color, dormant);
	alpha = mix(alpha, dormant_alpha, dormant);

	alpha *= boundary;
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = color;
	ALPHA = alpha;
}
