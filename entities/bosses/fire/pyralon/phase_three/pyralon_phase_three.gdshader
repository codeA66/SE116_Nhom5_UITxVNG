shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

// Shader Pyralon Phase 3 — "Thái Dương Hỏa Thần (Unbound Solar Flame)":
// - burn_state == 0.0: thân trần tro obsidian (sau khi rớt sạch giáp/vải/rìu) với mũi cánh & mắt sáng rực như cuối Phase 2.
// - burn_state == 1.0: TOÀN BỘ cơ thể bùng cháy rực rỡ theo đúng bảng màu phần mũi cánh chim Phase 2
//   (đỏ than sâu -> cam rực -> vàng mặt trời -> lõi & chóp lông trắng sáng), giữ rõ từng đường nét cơ bắp, mỏ & đôi mắt!

uniform float burn_state : hint_range(0.0, 1.0) = 1.0;
uniform float ignite_flash : hint_range(0.0, 1.0) = 0.0;
uniform float flame_intensity : hint_range(0.0, 2.5) = 1.0;

varying vec4 v_col;
varying vec2 v_uv;
varying vec2 v_uv2;
varying vec3 v_local;

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 k = dot(i, vec3(127.1, 311.7, 74.7)) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 a = fract(sin(k) * 43758.5453);
	vec4 b = fract(sin(k + 74.7) * 43758.5453);
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

void vertex() {
	v_col = COLOR;
	v_uv = UV;
	v_uv2 = UV2;
	float vy = 1.0 - UV.y;
	int part = int(floor(vy * 0.5 + 0.001));
	float fx_t = clamp(vy - float(part) * 2.0, 0.0, 1.0);

	if (part == 7 && fx_t > 0.12) {
		float tip = fx_t * fx_t;
		VERTEX.x += sin(TIME * 11.0 + VERTEX.z * 14.0) * 0.028 * tip;
		VERTEX.y += cos(TIME * 9.5 + VERTEX.x * 16.0) * 0.024 * tip;
	} else if (part == 8 && fx_t > 0.35) {
		float tip = smoothstep(0.35, 1.0, fx_t);
		float flutter = sin(TIME * 9.2 + VERTEX.x * 5.2 + VERTEX.z * 6.2);
		VERTEX.y += flutter * 0.040 * tip;
		VERTEX.z += cos(TIME * 7.5 + VERTEX.y * 5.0) * 0.026 * tip;
	} else if ((part == 2 || part == 5) && burn_state > 0.1) {
		float shimmer = sin(TIME * 11.0 + VERTEX.y * 8.0 + VERTEX.x * 6.0) * 0.004 * burn_state;
		VERTEX += NORMAL * shimmer;
	}
	v_local = VERTEX;
}

void fragment() {
	float vy = 1.0 - v_uv.y;
	int part = int(floor(vy * 0.5 + 0.001));
	float fx_t = clamp(vy - float(part) * 2.0, 0.0, 1.0);

	// Giữ chính xác bảng màu phần mũi cánh Phase 2 (đỏ sâu -> cam rực -> vàng ấm -> trắng nóng ở chóp/rìa!)
	vec3 obsidian = vec3(0.08, 0.075, 0.09);
	vec3 deep_ember = vec3(0.66, 0.055, 0.012);
	vec3 ember_red = vec3(0.88, 0.13, 0.02);
	vec3 hot_orange = vec3(1.0, 0.38, 0.028);
	vec3 gold_flame = vec3(1.0, 0.76, 0.16);
	vec3 white_hot = vec3(1.0, 0.96, 0.74);

	vec3 flow_p = v_local * vec3(3.6, 2.8, 3.6) - vec3(0.0, TIME * 4.4, 0.0);
	float n1 = noise3(flow_p);
	float n2 = noise3(flow_p * 2.2 + vec3(1.7, -TIME * 2.4, 2.3));
	float flame_n = n1 * 0.62 + n2 * 0.38;
	float pulse = 0.93 + 0.07 * sin(TIME * 6.2 + n1 * 4.5);
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - ndotv, 2.2);

	vec3 albedo = obsidian;
	vec3 emission = vec3(0.0);

	if (part == 6) {
		// Mắt đại bàng trắng tinh chói gắt & mỏ vàng cam sắc nét!
		if (fx_t > 0.7) {
			albedo = vec3(1.0, 0.99, 0.95);
			emission = vec3(1.0, 0.96, 0.82) * 2.15;
		} else {
			albedo = vec3(0.96, 0.56, 0.09);
			emission = vec3(1.0, 0.48, 0.06) * mix(0.32, 0.95, burn_state);
		}
	} else if (part == 7) {
		// Vương miện mào lửa trên đỉnh đầu: đỏ cam -> vàng -> chóp trắng chói!
		float h = clamp(fx_t + (flame_n - 0.5) * 0.24, 0.0, 1.0);
		vec3 cr = mix(ember_red, hot_orange, smoothstep(0.05, 0.48, h));
		cr = mix(cr, gold_flame, smoothstep(0.45, 0.84, h));
		cr = mix(cr, white_hot, smoothstep(0.84, 1.0, h));
		albedo = cr * 0.36;
		emission = cr * (1.05 + h * 0.65) * pulse;
	} else if (part == 8) {
		// Đôi cánh: khi burn_state=0 giữ đúng kiểu Phase 2 (gốc đen tro -> mũi cháy rực);
		// khi burn_state=1 toàn bộ cánh bùng cháy đỏ cam -> vàng -> chóp lông trắng rực!
		float p2_wf = clamp(fx_t + (flame_n - 0.5) * 0.18, 0.0, 1.0);
		float p2_ign = smoothstep(0.24, 0.44, p2_wf);
		float wf = mix(p2_wf, clamp(0.18 + fx_t * 0.82 + (flame_n - 0.5) * 0.22 + rim * 0.18, 0.0, 1.0), burn_state);
		float ign = mix(p2_ign, 1.0, burn_state);
		vec3 fc = mix(ember_red, hot_orange, smoothstep(0.14, 0.52, wf));
		fc = mix(fc, gold_flame, smoothstep(0.50, 0.84, wf));
		fc = mix(fc, white_hot, smoothstep(0.84, 1.0, wf));
		albedo = mix(obsidian, fc * 0.36, ign);
		emission = fc * ign * (0.86 + smoothstep(0.58, 1.0, wf) * 0.72) * pulse;
	} else {
		// Toàn bộ cơ thể trần (ngực, lưng, vai, tay, chân) & lông đầu/cổ:
		// Khi burn_state = 0: thân tro đen obsidian (vừa lột giáp, chỉ viền rim nóng nhẹ).
		// Khi burn_state = 1: rực lửa cháy đều như phần mũi cánh Phase 2 — lõi đỏ-cam rực rỡ thấy rõ cơ bắp,
		// dải lửa vàng cam cuộn bốc hướng lên trên & viền rim cháy sáng vàng trắng!
		float licks = sin(v_local.y * 5.8 - TIME * 7.8 + n1 * 6.0) * 0.5 + 0.5;
		float heat = clamp(0.14 + fx_t * 0.34 + flame_n * 0.32 + licks * 0.18 + rim * 0.40, 0.0, 1.0);
		vec3 fc = mix(deep_ember, ember_red, smoothstep(0.05, 0.34, heat));
		fc = mix(fc, hot_orange, smoothstep(0.30, 0.64, heat));
		fc = mix(fc, gold_flame, smoothstep(0.62, 0.90, heat));
		fc = mix(fc, white_hot, smoothstep(0.90, 1.0, heat));
		// Giữ chiều sâu khối cơ bắp 3D nhờ ndotv (trung tâm bề mặt đậm đỏ-cam, viền rìa bùng vàng sáng!).
		vec3 p3_albedo = fc * mix(0.28, 0.42, rim);
		vec3 p3_emit = fc * (0.68 + smoothstep(0.42, 1.0, heat) * 0.52 + rim * 0.48) * pulse;
		albedo = mix(obsidian + vec3(0.03, 0.015, 0.01) * rim, p3_albedo, burn_state);
		emission = mix(ember_red * rim * 0.28, p3_emit, burn_state);
	}

	if (ignite_flash > 0.001) {
		albedo = mix(albedo, white_hot, ignite_flash * 0.78);
		emission = mix(emission, white_hot * 2.4, ignite_flash);
	}

	ALBEDO = albedo;
	EMISSION = emission * flame_intensity;
	ROUGHNESS = 0.84;
}
