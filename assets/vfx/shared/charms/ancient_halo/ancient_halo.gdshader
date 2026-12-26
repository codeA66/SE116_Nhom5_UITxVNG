shader_type spatial;
// Vòng Cổ Thần: năm lớp vẽ gộp trong một tấm phẳng để chỉ tốn một lần vẽ. ancient_halo_vfx.gd cấp giờ và độ nghiêng.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 hot : source_color = vec4(1.0, 0.97, 0.84, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.80, 0.34, 1.0);
uniform vec4 flame : source_color = vec4(1.0, 0.47, 0.10, 1.0);
uniform vec4 amber : source_color = vec4(0.42, 0.17, 0.04, 1.0);
uniform vec4 nebula_out : source_color = vec4(0.16, 0.66, 1.0, 1.0);
uniform vec4 nebula_in : source_color = vec4(0.56, 0.20, 0.86, 1.0);
uniform vec4 void_color : source_color = vec4(0.035, 0.015, 0.06, 1.0);
uniform int star_points = 7;
uniform float star_inner = 0.36;
uniform float line_width = 0.013;
uniform float time_s = 0.0;
/// Vẽ dần quanh vòng lúc mới đeo
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
/// 1 = vừa né trúng đòn: lửa liếm sâu, lõi trắng dày, quầng tỏa rộng
uniform float awake : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.0;
uniform float void_alpha : hint_range(0.0, 1.0) = 0.62;
/// Nửa cạnh tấm so với vành ngoài (vành ngoài = 1)
uniform float extent = 1.55;
/// Độ nghiêng của vòng so với mắt nhìn: các lớp trượt lệch nhau theo hướng này nên thấy chiều sâu
uniform vec2 parallax = vec2(0.0);
/// Độ cao sàn dưới chân cáo: quầng sáng tan dần trước khi chạm sàn, không bị sàn cắt thành mép thẳng
uniform float floor_y = 0.0;
/// 1 = cáo quay lưng về camera, vòng nằm trước cáo: lòng vòng trong đi để không che cáo
uniform float see_through : hint_range(0.0, 1.0) = 0.0;

varying float above_floor;

void vertex() {
	above_floor = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - floor_y;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Nhiễu lặp theo trục x (góc) nên không có đường nối ở -PI / PI
float wrap_noise(vec2 p, float period) {
	vec2 c = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	float x0 = mod(c.x, period);
	float x1 = mod(c.x + 1.0, period);
	return mix(mix(hash(vec2(x0, c.y)), hash(vec2(x1, c.y)), t.x), mix(hash(vec2(x0, c.y + 1.0)), hash(vec2(x1, c.y + 1.0)), t.x), t.y);
}

float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w, w + aa, d);
}

void fragment() {
	vec2 base = (UV * 2.0 - 1.0) * extent;
	float aa = max(fwidth(length(base)), 0.004) * 1.3;
	float t = time_s;
	float power = brightness * (1.0 + awake * 0.6);

	// Năm lớp xếp từ xa tới gần: lõi, tinh vân, quầng lửa, hai vành, sao
	vec2 p_void = base - parallax * 0.17;
	vec2 p_neb = base - parallax * 0.10;
	vec2 p_fire = base;
	vec2 p_ring = base + parallax * 0.05;
	vec2 p_star = base + parallax * 0.11;
	float r = length(p_fire);
	float turn = atan(p_fire.y, p_fire.x) / TAU;
	float rn = length(p_neb);
	float tn = atan(p_neb.y, p_neb.x) / TAU;
	float rr = length(p_ring);

	vec3 light = vec3(0.0);
	float disc = 1.0 - smoothstep(0.985, 0.985 + aa, rr);

	// Tinh vân cuộn xoắn: phần trong trôi nhanh hơn phần ngoài nên trông như khói, không như đĩa quay
	float swirl = tn + 0.16 / (rn + 0.35) + t * 0.018;
	float c1 = wrap_noise(vec2(swirl * 9.0, rn * 5.5 - t * 0.16), 9.0);
	float c2 = wrap_noise(vec2(swirl * 23.0, rn * 12.0 - t * 0.30), 23.0);
	float smoke = c1 * 0.62 + c2 * 0.38;
	float hole = smoothstep(0.36, 0.50, length(p_void) + (smoke - 0.5) * 0.26);
	// Ba mảng màu mép gọn (tím sẫm, tím, xanh) thay cho khói li ti: hợp nét vẽ của game
	float tone = rn + (smoke - 0.5) * 0.52;
	vec3 nebula = nebula_in.rgb * 0.30;
	nebula = mix(nebula, nebula_in.rgb * 0.95, smoothstep(0.50, 0.54, tone));
	nebula = mix(nebula, nebula_out.rgb * 0.62, smoothstep(0.64, 0.68, tone));
	nebula = mix(nebula, nebula_out.rgb, smoothstep(0.76, 0.80, tone));
	vec3 body = mix(void_color.rgb, nebula * (1.0 + 0.7 * awake), hole);
	float solid = disc * mix(void_alpha, 0.96, hole);

	// Khe tối giữa quầng lửa và vành ngoài: tách hai lớp ra khỏi nhau
	float band = smoothstep(0.838, 0.848, r) * disc;
	float ember = wrap_noise(vec2(turn * 30.0 - t * 0.25, r * 9.0), 30.0);
	body = mix(body, amber.rgb * (0.55 + 1.1 * ember), band);
	// Viền mực ôm ngoài cùng cho vòng nổi trên mọi nền
	float ink = line(abs(rr - 1.012), 0.022, aa);
	body = mix(body, void_color.rgb, ink * (1.0 - disc));
	solid = max(solid, ink * 0.85);

	// Quầng lửa ba tông: cam ngoài, vàng giữa, lõi trắng nóng. Gai liếm vào trong, hai dải nóng chạy chậm dọc vành
	float tongue = wrap_noise(vec2(turn * 34.0 + t * 0.12, r * 3.0 + t * 0.85), 34.0);
	float lick = wrap_noise(vec2(turn * 11.0 - t * 0.10, t * 0.35), 11.0);
	float run_a = pow(0.5 + 0.5 * cos(TAU * (turn - t * 0.055)), 3.0);
	float run_b = pow(0.5 + 0.5 * cos(TAU * (turn + 0.46 - t * 0.080)), 4.0);
	float heat = 0.62 + 0.25 * lick + 0.50 * max(run_a, run_b);
	float reach = 0.05 + 0.24 * tongue * tongue * (0.45 + lick) + 0.03 * heat + 0.10 * awake;
	float rim_in = 0.795;
	float fall = 1.0 - smoothstep(0.850, 0.850 + aa, r);
	float lit_flame = smoothstep(rim_in - reach - aa, rim_in - reach + aa, r) * fall;
	float lit_gold = smoothstep(rim_in - reach * 0.42 - aa, rim_in - reach * 0.42 + aa, r) * (1.0 - smoothstep(0.832, 0.832 + aa, r));
	float hot_half = 0.006 + 0.026 * awake + 0.017 * smoothstep(0.6, 1.15, heat);
	float lit_hot = 1.0 - smoothstep(hot_half, hot_half + aa, abs(r - 0.806));
	// Mép xanh sáng nơi lửa chạm tinh vân
	light += vec3(0.25, 0.85, 1.0) * exp(-max(rim_in - reach - r, 0.0) * 24.0) * step(r, rim_in) * (1.0 - lit_flame) * 0.55 * heat;
	light = mix(light, flame.rgb * (1.0 + 0.35 * heat), lit_flame);
	light = mix(light, gold.rgb * (1.0 + 0.45 * heat), lit_gold);
	light = mix(light, hot.rgb * 1.6, lit_hot);

	// Hai vành mảnh đứng yên, ánh sáng chạy qua thì lóe
	float gleam = 0.85 + 0.75 * max(run_a, run_b);
	light += mix(gold.rgb, hot.rgb, 0.35) * line(abs(rr - 0.972), line_width * 1.5, aa) * gleam * 1.6;

	// Sao bảy cánh, đỉnh chạm vành ngoài, xoay thật chậm
	float star = 10.0;
	for (int k = 0; k < star_points; k++) {
		float a = t * 0.045 + TAU * float(k) / float(star_points);
		star = min(star, abs(dot(p_star, vec2(cos(a), sin(a))) - star_inner));
	}
	light += mix(gold.rgb, hot.rgb, 0.5) * line(star, line_width * 0.45, aa) * disc * 1.15;
	light += gold.rgb * exp(-star * 30.0) * disc * 0.10;

	// Ánh cam tràn ra ngoài vành
	float spill = exp(-max(rr - 0.975, 0.0) * mix(5.2, 3.8, awake)) * smoothstep(0.93, 0.975, rr);
	spill *= (1.0 - smoothstep(1.05, extent * 0.97, rr)) * smoothstep(0.0, 0.45, above_floor);
	light += mix(flame.rgb, gold.rgb, 0.25) * spill * (0.36 + 0.44 * heat + 0.30 * awake);

	// Vệt lửa vàng cuộn quanh vòng: bung ra, mảnh dần rồi tắt
	for (int i = 0; i < 3; i++) {
		float seed = float(i);
		float life = fract(t * (0.11 + 0.017 * seed) + seed * 0.37);
		float head = seed * 0.31 + 0.12 + t * 0.03;
		float along = fract(turn - head);
		float len = 0.17 + 0.05 * seed;
		float u = along / len;
		float path = 1.05 + 0.27 * u * u + 0.07 * life + 0.02 * sin(u * 9.0 + seed * 2.0);
		float w = 0.060 * sin(PI * clamp(u, 0.0, 1.0)) * (0.6 + 0.8 * ember);
		float wisp = (1.0 - smoothstep(w * 0.2, w + aa, abs(r - path))) * step(u, 1.0) * sin(PI * life);
		light += mix(gold.rgb, flame.rgb, u) * wisp * 1.5;
		solid = max(solid, wisp * 0.45);
	}

	// Hai quả cầu đen viền vàng lơ lửng hai bên, chỉ nhấp nhô
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? 1.0 : -1.0;
		vec2 at = vec2(side * 1.30, 0.02 + 0.05 * sin(t * 0.9 + float(i) * 2.1));
		float o = length(base + parallax * 0.16 - at);
		float ball = 1.0 - smoothstep(0.105, 0.105 + aa, o);
		light = mix(light, gold.rgb * smoothstep(0.066, 0.090, o) * 0.95, ball);
		body = mix(body, void_color.rgb, ball);
		solid = max(solid, ball);
		light += flame.rgb * exp(-max(o - 0.10, 0.0) * 26.0) * (1.0 - ball) * 0.25;
	}

	float drawn = smoothstep(-0.02, 0.0, reveal * 1.04 - fract(turn + 0.25));
	float edge = 1.0 - smoothstep(extent * 0.93, extent, length(base));
	float veil = 1.0 - see_through * 0.88 * (1.0 - smoothstep(0.74, 0.80, r));
	light *= power * drawn * edge * veil;
	solid *= drawn * veil;
	// Kéo về 1 theo kênh lớn nhất để giữ đúng màu lửa, không nén từng kênh (nén từng kênh làm vàng bạc thành kem)
	float peak = max(light.r, max(light.g, light.b));
	light /= max(1.0, peak * 0.80);
	float cover = clamp(max(light.r, light.b), 0.0, 1.0);
	ALBEDO = body * solid * (1.0 - cover) + light;
	ALPHA = clamp(max(solid, cover * 0.80), 0.0, 1.0);
}
