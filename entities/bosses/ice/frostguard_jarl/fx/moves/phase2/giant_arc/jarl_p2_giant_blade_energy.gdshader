shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Lớp năng lượng băng Lam Cobalt tuôn trào xoáy chảy xung quanh lưỡi Đại Kiếm Băng (Phase 2)
// và hỗ trợ pha HÚT TỤ NĂNG LƯỢNG VÀO LÕI KIẾM (condense_progress: 0 -> 1) ngay sau cú lướt dư ảnh.
// UV.x = vòng quanh chu vi lưỡi kiếm [0..1], UV.y = từ chân lưỡi tới mũi kiếm [0..1].
uniform vec4 cobalt_color : source_color = vec4(0.02, 0.14, 0.72, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.10, 0.78, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform float charge_level : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_flash : hint_range(0.0, 2.0) = 0.0;
uniform float condense_progress : hint_range(0.0, 1.0) = 0.0;
uniform float flow_speed : hint_range(0.5, 10.0) = 4.6;
uniform float layer_role : hint_range(0.0, 1.0) = 0.0; // 0 = mạch năng lượng sát thân lưỡi, 1 = dải lụa năng lượng xoắn ngoài

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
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
	v += 0.56 * vnoise(p);
	v += 0.29 * vnoise(p * 2.13 + vec2(7.3, 11.9));
	v += 0.15 * vnoise(p * 4.27 - vec2(5.1, 3.7));
	return v;
}

void vertex() {
	float tip_mask = smoothstep(0.06, 0.85, UV.y);
	float wave = sin(UV.y * 14.0 - TIME * (flow_speed * 2.6) + UV.x * TAU * 2.0);
	float amp = (0.012 + 0.026 * charge_level + 0.018 * pulse_flash) * tip_mask * mix(0.85, 1.65, layer_role) * (1.0 - condense_progress * 0.75);
	// Trong pha condense_progress: kéo rút mạnh toàn bộ dải năng lượng ngoài co sát vào lõi sống kiếm!
	float pull = mix(1.0, mix(0.42, 0.18, layer_role), condense_progress * condense_progress);
	VERTEX.x *= pull;
	VERTEX.z *= pull;
	VERTEX += NORMAL * (wave * amp);
}

void fragment() {
	if (charge_level <= 0.005 && pulse_flash <= 0.005) {
		discard;
	}
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - ndotv, 1.85);
	float speed_now = flow_speed * mix(0.8, 1.85, charge_level) * (1.0 + condense_progress * 1.45);
	float t = TIME * speed_now;

	vec2 uv_a = vec2(UV.x * 5.0 + UV.y * 1.6, UV.y * 4.4 - t);
	vec2 uv_b = vec2(UV.x * 7.0 - UV.y * 2.4, UV.y * 6.2 - t * 1.55);
	float stream_a = fbm(uv_a);
	float stream_b = fbm(uv_b);

	float veins = smoothstep(0.50, 0.80, stream_a * 0.60 + stream_b * 0.55);
	float razor_bolt = smoothstep(0.74, 0.90, stream_b) * smoothstep(0.45, 0.78, stream_a);
	float end_mask = smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));

	float body_alpha = 0.0;
	if (layer_role < 0.5) {
		float rim_flow = fresnel * (0.55 + 0.45 * veins) + veins * 0.34 + razor_bolt * 0.72;
		body_alpha = rim_flow * end_mask * clamp(charge_level * 0.62 + pulse_flash * 0.32 + condense_progress * 0.35, 0.0, 0.86);
	} else {
		float spiral = abs(sin(UV.x * TAU * 2.0 + UV.y * 9.5 - t * 2.3));
		float ribbon_line = smoothstep(0.76, 0.94, spiral);
		float edge_fade = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
		// Tầng lụa xoắn ngoài thu hẹp và hút gọn tan vào thân lưỡi ở 25% cuối của pha condense.
		float condense_fade = 1.0 - smoothstep(0.72, 1.0, condense_progress);
		body_alpha = ribbon_line * (0.45 + 0.55 * stream_a) * edge_fade * condense_fade * clamp((charge_level - 0.12) * 0.85 + pulse_flash * 0.35, 0.0, 0.84);
	}

	if (body_alpha < 0.025) {
		discard;
	}

	vec3 col = mix(cobalt_color.rgb, cyan_color.rgb, clamp(veins * 0.78 + fresnel * 0.38 + condense_progress * 0.35, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(razor_bolt * 0.82 + pulse_flash * 0.28 + condense_progress * 0.48, 0.0, 0.96));
	float hdr = (0.78 + charge_level * 0.42 + pulse_flash * 0.45 + condense_progress * 0.55) * mix(1.0, 1.12, layer_role);
	ALBEDO = col * hdr;
	ALPHA = clamp(body_alpha, 0.0, 0.88);
}
