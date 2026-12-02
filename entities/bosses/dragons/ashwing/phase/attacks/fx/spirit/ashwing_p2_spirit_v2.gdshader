shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Shader cách điệu P2-5 Thần Khí: phát sáng EMISSION rõ, Arc Slash chuẩn chất lượng Pyralon hệ Gió,
// lỗ khoét sương 2 tầng, tia lóe anticipation và dải năng lượng tan biến chữ S.
uniform int effect = 0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float bow_pull : hint_range(0.0, 1.0) = 0.0;
uniform float wall_press : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
// Uniform thường + material riêng mỗi vệt (ashwing_p2_spirit_projectiles): instance uniform không chạy đúng trên WebGL.
uniform float trail_fade = 1.0;

const vec3 WHITE_CORE = vec3(0.97, 1.0, 1.0);
const vec3 ICE = vec3(0.82, 0.99, 1.0);
const vec3 CYAN = vec3(0.08, 0.85, 0.96);
const vec3 AQUA = vec3(0.28, 0.95, 0.90);
const vec3 TEAL = vec3(0.03, 0.30, 0.48);

varying vec3 local_pos;
varying vec4 vertex_color;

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
	v += 0.30 * value_noise(p * 2.13 + vec2(17.3, 9.1));
	v += 0.15 * value_noise(p * 4.37 - vec2(5.7, 21.4));
	return v;
}

float line_mask(float d, float width) {
	return 1.0 - smoothstep(width, width + max(fwidth(d), 0.0015), abs(d));
}

void vertex() {
	vertex_color = COLOR;
	if (effect == 0) {
		VERTEX.z -= bow_pull * 0.28 * pow(clamp(abs(VERTEX.y) / 1.56, 0.0, 1.0), 2.0);
	} else if (effect == 5) {
		// 6 dải năng lượng chữ S tỏa lên trên & nở nhẹ khi thần khí tan biến.
		float swell = 1.0 + progress * 0.55;
		float twist = sin(VERTEX.y * 2.6 + seed + vertex_color.r * 6.283) * 0.32 * progress;
		VERTEX.xz = VERTEX.xz * swell + vec2(twist, -twist * 0.6);
		VERTEX.y += progress * (1.85 + vertex_color.g * 0.65);
	} else if (effect == 7) {
		VERTEX.xz *= mix(0.85, 1.62, progress);
		VERTEX.y += progress * (1.75 + COLOR.r * 2.45);
		VERTEX.xz += vec2(COLOR.g - 0.5, COLOR.b - 0.5) * progress * (0.85 + progress * 0.9);
	}
	local_pos = VERTEX;
}

void fragment() {
	vec3 light_color = ICE;
	float a = 1.0;
	float em_boost = 0.45;
	vec2 p = 2.0 * UV - 1.0;

	if (effect == 0) {
		// Thân thần khí: lõi trắng pha lê sắc nét + viền Fresnel + họa tiết điêu khắc hình học thoáng sạch (không vòng xoáy).
		float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float fresnel = pow(1.0 - clamp(facing, 0.0, 1.0), 1.85);
		float edge_hi = smoothstep(0.45, 0.98, vertex_color.g);
		float panel_mask = smoothstep(0.25, 0.85, vertex_color.r);

		// Rãnh sống dọc sạch + 3 nét khắc góc chevron/kim cương thưa thoáng trên bản lưỡi.
		float ax_x = abs(local_pos.x);
		float fuller = line_mask(ax_x, 0.022) * smoothstep(0.42, 0.88, local_pos.y) * (1.0 - smoothstep(2.95, 3.45, local_pos.y));
		float chev_coord = local_pos.y - ax_x * 1.35 - 0.55;
		float chev_phase = fract(chev_coord * 0.92);
		float chev_band = smoothstep(0.75, 1.20, local_pos.y) * (1.0 - smoothstep(2.75, 3.25, local_pos.y));
		float chevron = line_mask(chev_phase - 0.50, 0.036) * chev_band * smoothstep(0.05, 0.14, ax_x);
		float ridge_hi = line_mask(chev_phase - 0.55, 0.020) * chev_band * smoothstep(0.05, 0.14, ax_x);
		float carving = clamp(max(fuller * 0.90, chevron), 0.0, 1.0) * panel_mask;

		light_color = mix(CYAN * 0.92, WHITE_CORE, smoothstep(0.20, 0.70, facing));
		light_color = mix(light_color, AQUA * 1.15, fresnel * 0.65);
		light_color = mix(light_color, WHITE_CORE, max(edge_hi * 0.78, ridge_hi * panel_mask * 0.52));
		light_color = mix(light_color, TEAL * 0.88, carving * 0.78);
		float pulse = smoothstep(0.80, 1.0, sin(local_pos.y * 5.2 - TIME * 4.8));
		light_color += CYAN * pulse * max(fuller * 0.9, chevron * 0.35) * panel_mask * 0.42;
		em_boost = 0.55 + edge_hi * 0.45 + fresnel * 0.40 + fuller * panel_mask * 0.25;

		// Tan biến mượt từ dưới lên trên hóa bóng mờ xanh ngọc (không nhiễu hạt ô vuông).
		float h_norm = clamp((local_pos.y + 0.8) / 4.8, 0.0, 1.0);
		float wave_cut = smoothstep(progress * 1.25 - 0.25, progress * 1.25 + 0.10, h_norm);
		a = mix(1.0, wave_cut * (1.0 - smoothstep(0.45, 0.92, progress)), step(0.001, progress));
		light_color = mix(light_color, CYAN, smoothstep(0.15, 0.85, progress) * 0.75);
	} else if (effect == 1) {
		// Luồng gió cuộn, trail tên, jet-stream & funnel trồi lên: rực sáng & sắc nét.
		float edge = 2.0 * abs(UV.y - 0.5);
		float tip = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.80, 1.0, UV.x));
		float flow = 0.55 + 0.45 * sin(UV.x * 26.0 - TIME * 15.0 + seed);
		float n = fbm(vec2(UV.x * 10.0 - TIME * 9.0, UV.y * 4.5));
		float sharp_core = 1.0 - smoothstep(0.10, 0.42, edge);
		light_color = mix(CYAN, WHITE_CORE, clamp(sharp_core * 0.85 + n * 0.25, 0.0, 1.0));
		a = tip * (0.65 + 0.35 * flow) * (1.0 - smoothstep(0.32, 0.96, edge));
		em_boost = 0.85;
	} else if (effect == 2) {
		// Vòng cảnh báo = lỗ khoét rõ trên sương + 2 tầng xoáy gió & vòng nén đếm ngược.
		float r = length(p);
		float ang = atan(p.y, p.x + 0.0001);
		float sweep1 = sin(ang * 4.0 - TIME * 6.5 + r * 18.0 + seed);
		float sweep2 = sin(ang * 3.0 + TIME * 4.8 - r * 15.0 + seed * 1.7);
		float main_rim = line_mask(r - 0.81 - 0.035 * sweep1, 0.024);
		float inner_swirl = line_mask(r - 0.68 + 0.038 * sweep2, 0.018) * smoothstep(-0.35, 0.65, sweep2);
		float outer_aura = line_mask(r - 0.92 + 0.018 * sweep1, 0.014) * smoothstep(-0.4, 0.7, sweep1);
		float countdown = line_mask(r - mix(0.82, 0.14, progress), 0.020) * smoothstep(0.05, 0.20, progress);
		float hole_bg = (1.0 - smoothstep(0.55, 0.82, r)) * mix(0.28, 0.48, progress);
		float rim = clamp(max(max(main_rim, inner_swirl * 0.75), max(outer_aura * 0.65, countdown * 0.9)), 0.0, 1.0);
		light_color = mix(vec3(0.015, 0.05, 0.09), mix(CYAN, WHITE_CORE, main_rim * 0.62 + countdown * 0.55), clamp(rim * 2.5, 0.0, 1.0));
		a = max(rim * (0.72 + 0.28 * progress), hole_bg);
		em_boost = mix(0.15, 1.05, rim);
	} else if (effect == 3) {
		// Sóng xung kích bùng mạnh có tia gió xuyên tâm (emerge / plunge / slam / wall blast).
		float r = length(p);
		float ang = atan(p.y, p.x + 0.0001);
		float front = mix(0.14, 0.92, 1.0 - pow(1.0 - progress, 2.2));
		float crest = line_mask(r - front, 0.038);
		float inner = line_mask(r - front * 0.64, 0.024) * 0.70;
		float rays = pow(max(0.0, sin(ang * 10.0 + TIME * 4.0 + seed)), 4.0) * smoothstep(0.08, 0.28, r) * (1.0 - smoothstep(front * 0.55, front, r));
		float central = (1.0 - smoothstep(0.0, 0.38, r)) * (1.0 - smoothstep(0.04, 0.34, progress));
		light_color = mix(CYAN, WHITE_CORE, max(crest, max(central, rays * 0.7)));
		a = clamp(max(max(crest, inner), max(rays * 0.85, central)) * (1.0 - smoothstep(0.22, 1.0, progress)), 0.0, 1.0);
		em_boost = 1.05;
	} else if (effect == 4) {
		// Arc Slash Gió phong cách Pyralon (horn_taper nhọn 2 sừng + fbm tưa đuôi gió + lõi trắng chói + ép phẳng vào tường).
		float curvature = mix(1.42, 0.24, wall_press);
		float front = mix(0.84, 0.90, wall_press) - p.x * p.x * curvature;
		float back_dist = front - p.y;
		float x_ratio = clamp(abs(p.x) / 0.96, 0.0, 1.0);
		float horn_taper = pow(1.0 - x_ratio * x_ratio, 0.82);

		float flow = fbm(vec2(p.x * 4.2 - sign(p.x) * TIME * 3.8, back_dist * 3.4 - TIME * 7.5));
		float ribbon = 0.5 + 0.5 * sin((p.x * 6.8 - back_dist * 4.5) + flow * 3.5 - TIME * 9.0);
		float tail_len = mix(1.22, 0.44, wall_press) * horn_taper * (0.68 + 0.36 * flow + 0.22 * ribbon);

		float leading = smoothstep(-0.04, 0.04, back_dist);
		float body = leading * (1.0 - smoothstep(tail_len * 0.46, max(0.06, tail_len), back_dist));
		float edge_core = leading * (1.0 - smoothstep(0.05, max(0.07, 0.30 * horn_taper), back_dist));
		float tail_zone = smoothstep(0.22 * horn_taper, max(0.25, tail_len * 0.92), back_dist);
		float wisp_cut = smoothstep(0.20, 0.72, flow * 0.62 + ribbon * 0.38);
		float shaped = body * mix(1.0, wisp_cut, tail_zone * 0.68);
		float press_fade = 1.0 - smoothstep(0.38, 1.0, wall_press);

		light_color = mix(TEAL * 1.4, CYAN, smoothstep(0.0, 0.70, 1.0 - tail_zone));
		light_color = mix(light_color, AQUA, clamp(edge_core * 0.75 + ribbon * 0.25, 0.0, 1.0));
		light_color = mix(light_color, WHITE_CORE, pow(edge_core, 1.45) * (0.92 + wall_press * 0.35));
		a = clamp(shaped * press_fade, 0.0, 1.0);
		em_boost = mix(0.65, 1.55, max(edge_core, wall_press * 0.6));
	} else if (effect == 5) {
		// Dải năng lượng chữ S tan biến rực rỡ (trắng lõi + cyan viền).
		float edge = 2.0 * abs(UV.y - 0.5);
		float tip = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.74, 1.0, UV.x));
		float pulse = 0.72 + 0.28 * sin(UV.x * 16.0 - TIME * 12.0 + vertex_color.r * 10.0);
		float fade = smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.60, 1.0, progress));
		light_color = mix(CYAN, WHITE_CORE, 1.0 - smoothstep(0.08, 0.55, edge));
		a = tip * pulse * fade * (1.0 - smoothstep(0.25, 0.96, edge));
		em_boost = 1.15;
	} else if (effect == 6) {
		// Vết nứt gió sâu khi Kiếm cắm đất / Rìu bổ xuống.
		float r = length(p);
		float ang = atan(p.y, p.x + 0.0001);
		float sector = abs(sin(ang * 4.5 + sin(r * 22.0) * 0.32 + seed));
		float forks = abs(sin(ang * 9.0 - r * 11.0 + sin(r * 18.0) * 0.45));
		float fractures = max(line_mask(sector, 0.048), line_mask(forks, 0.032) * smoothstep(0.20, 0.58, r) * 0.62);
		float flash = (1.0 - smoothstep(0.0, 0.55, r)) * (1.0 - smoothstep(0.0, 0.42, progress));
		light_color = mix(vec3(0.02, 0.06, 0.10), mix(CYAN, WHITE_CORE, flash), clamp(fractures * 0.6 + flash, 0.0, 1.0));
		a = max(fractures * (1.0 - smoothstep(0.38, 0.96, r)), flash) * (1.0 - smoothstep(0.50, 1.0, progress));
		em_boost = mix(0.20, 1.10, flash);
	} else if (effect == 7) {
		// Ngôi sao 4 cánh lấp lánh bay theo dải tan biến.
		vec2 q = abs(UV - vec2(0.5)) * 2.0;
		float star = (1.0 - smoothstep(0.04, 0.24, q.x)) * (1.0 - smoothstep(0.18, 0.95, q.y))
			+ (1.0 - smoothstep(0.04, 0.24, q.y)) * (1.0 - smoothstep(0.18, 0.95, q.x));
		float core = 1.0 - smoothstep(0.05, 0.38, length(q));
		float twinkle = 0.58 + 0.42 * sin(TIME * 14.0 + vertex_color.r * 28.0);
		light_color = mix(CYAN, WHITE_CORE, core);
		a = clamp(max(star, core) * twinkle * sin(progress * 3.14159), 0.0, 1.0);
		em_boost = 1.25;
	} else if (effect == 8) {
		// Vệt chém swing smear gắn theo thần khí.
		float tail = progress - UV.x;
		float slice = smoothstep(0.0, 0.04, tail) * (1.0 - smoothstep(0.32, 0.66, tail));
		float blade = 1.0 - smoothstep(0.22, 1.0, abs(UV.y - 0.55) * 1.65);
		light_color = mix(CYAN, WHITE_CORE, blade);
		a = slice * blade * smoothstep(0.0, 0.06, UV.x);
		em_boost = 1.05;
	} else if (effect == 9) {
		// Wall Wind Splash (chuẩn Pyralon kind == 10 chuyển hệ Gió): bung bẹt áp mặt tường đá & tạt dải gió ra 2 bên + lên cao.
		float h = 1.0 - UV.y;
		float spread_x = mix(0.55, 1.0, sqrt(min(progress * 2.4, 1.0)));
		float x_n = abs(p.x) / max(0.1, spread_x);
		float n_coarse = value_noise(vec2(p.x * 3.8, h * 3.4 - TIME * 7.5));
		float n_fine = value_noise(vec2(p.x * 9.5 + n_coarse * 1.4, h * 6.5 - TIME * 12.0));
		float turb = n_coarse * 0.60 + n_fine * 0.40;
		float impact_y = mix(0.32, 0.46, progress);
		float arch = 1.0 - pow(x_n, 1.6);
		float top_reach = impact_y + mix(0.24, 0.58, sqrt(progress)) * arch * (0.48 + 0.72 * turb);
		float bot_reach = max(0.04, impact_y - mix(0.22, 0.10, progress) * arch * (0.75 + 0.35 * n_coarse));
		float horiz = 1.0 - smoothstep(0.66, 1.0, x_n);
		float vert = smoothstep(bot_reach - 0.06, bot_reach + 0.05, h) * (1.0 - smoothstep(top_reach - 0.16, top_reach + 0.03, h));
		float wisp_field = turb + (1.0 - x_n) * 0.25 + (1.0 - h) * 0.18;
		float dissolve = smoothstep(smoothstep(0.24, 0.96, progress) - 0.12, smoothstep(0.24, 0.96, progress) + 0.22, wisp_field);
		float hot_band = (1.0 - smoothstep(0.0, 0.56, x_n)) * (1.0 - smoothstep(0.03, 0.19, abs(h - impact_y))) * (1.0 - smoothstep(0.0, 0.48, progress));
		float fade = 1.0 - smoothstep(0.58, 1.0, progress);
		light_color = mix(CYAN, AQUA, 1.0 - clamp(h, 0.0, 1.0));
		light_color = mix(light_color, WHITE_CORE, clamp(hot_band * 1.15, 0.0, 1.0));
		a = clamp(horiz * vert * dissolve * fade, 0.0, 1.0);
		em_boost = mix(0.65, 1.45, hot_band);
	} else {
		// effect == 10: Tia sao 4 cánh lóe sáng ở đỉnh Anticipation.
		vec2 q = abs(p);
		float cross_arms = (1.0 - smoothstep(0.02, 0.10, q.x)) * (1.0 - smoothstep(0.18, 0.98, q.y))
			+ (1.0 - smoothstep(0.02, 0.10, q.y)) * (1.0 - smoothstep(0.18, 0.98, q.x));
		float center = 1.0 - smoothstep(0.06, 0.42, length(p));
		float pulse = sin(clamp(progress, 0.0, 1.0) * 3.14159);
		light_color = mix(CYAN, WHITE_CORE, center);
		a = clamp(max(cross_arms, center) * pulse, 0.0, 1.0);
		em_boost = 1.55;
	}

	a *= opacity * trail_fade;
	if (a < 0.012) {
		discard;
	}
	ALBEDO = light_color;
	EMISSION = light_color * em_boost;
	ALPHA = a;
}
