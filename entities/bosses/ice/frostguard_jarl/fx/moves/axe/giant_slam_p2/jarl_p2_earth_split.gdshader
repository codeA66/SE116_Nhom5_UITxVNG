shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Shader Chẻ Đôi Mặt Đất Cực Đại Phase 2 (Compatibility/WebGL-safe):
// mode = 0: Khe vực băng sâu thẳm rạch đôi đấu trường (lõi vực vũ trụ có sao + mép băng rạn Voronoi + tia nứt tỏa 2 bên).
// mode = 1: Vệt chém dọc stylized 2 tầng giáng thẳng từ trên cao (layer_role=0 lõi vực tối + mép plasma, layer_role=1 sương xé gió).
// mode = 2: Ấn hoa băng 8 cánh Bắc Âu + sóng âm bùng tại hố đập Đại Rìu.
uniform int mode = 0;
uniform float layer_role = 0.0;
uniform vec4 void_color : source_color = vec4(0.004, 0.010, 0.048, 1.0);
uniform vec4 nebula_indigo : source_color = vec4(0.05, 0.10, 0.44, 1.0);
uniform vec4 deep_cobalt : source_color = vec4(0.04, 0.30, 0.92, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.18, 0.88, 1.0, 1.0);
uniform vec4 white_core : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.2) = 1.0;
uniform float close_progress : hint_range(0.0, 1.0) = 0.0;
uniform float split_length = 24.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.2, 3.0) = 1.42;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.55 * vnoise(p);
	v += 0.28 * vnoise(p * 2.15 + vec2(9.3, 4.7));
	v += 0.17 * vnoise(p * 4.30 - vec2(5.1, 13.4));
	return v;
}

float voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md1) {
				md2 = md1;
				md1 = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return sqrt(md2) - sqrt(md1);
}

float star_flecks(vec2 uv, float scale) {
	vec2 gv = fract(uv * scale) - 0.5;
	vec2 id = floor(uv * scale);
	float rnd = hash21(id + vec2(seed, 7.3));
	if (rnd < 0.68) {
		return 0.0;
	}
	vec2 jit = vec2(hash21(id + 14.1) - 0.5, hash21(id + 29.7) - 0.5) * 0.55;
	float d = length(gv - jit);
	float tw = 0.45 + 0.55 * sin(TIME * (3.8 + rnd * 5.8) + rnd * 28.0);
	return smoothstep(0.11, 0.0, d) * tw * smoothstep(0.68, 0.96, rnd);
}

void fragment() {
	if (fade <= 0.005) {
		discard;
	}

	if (mode == 0) {
		// === MODE 0: KHE VỰC BĂNG CHẺ ĐÔI MẶT ĐẤT ===
		// UV.y chạy từ 0 (dưới chân gấu) -> 1 (cuối đường chẻ); UV.x chạy ngang [0..1].
		float along = clamp(UV.y, 0.0, 1.0);
		float reveal = 1.0 - smoothstep(progress - 0.07, progress + 0.02, along);
		if (reveal <= 0.005) {
			discard;
		}
		float x = UV.x * 2.0 - 1.0;
		float len_tile = max(split_length * 0.28, 2.0);
		vec2 world_uv = vec2(x * 1.45, along * len_tile) + vec2(seed, seed * 0.4);
		float n_jag = (fbm(vec2(along * len_tile * 1.35 + seed, x * 2.4)) - 0.5) * 0.24;
		float vor = voronoi_edge(world_uv * 1.65);

		// Khép tan mượt bằng Voronoi erosion ở cuối thời gian tồn tại khe chẻ.
		float alive = (close_progress <= 0.005) ? 1.0 : smoothstep(close_progress - 0.14, close_progress + 0.08, vor * 1.45 + fbm(world_uv) * 0.42);
		if (alive <= 0.02) {
			discard;
		}

		// Dáng khe chẻ: mở toạc rộng ở gần điểm đập rìu và vuốt nhọn sắc như vết rìu chẻ ở đầu xa!
		float taper = smoothstep(0.0, 0.05, along) * (1.0 - smoothstep(0.84, 1.0, along) * 0.68);
		float trench_hw = mix(0.42, 0.10, close_progress) * taper;
		float d_edge = abs(x + n_jag) - trench_hw;

		float trench = 1.0 - smoothstep(-0.04, 0.03, d_edge);
		float cliff_lip = exp(-pow(d_edge / 0.072, 2.0)) * taper;
		float razor_lip = exp(-pow(d_edge / 0.026, 2.0)) * taper;
		// Mạng rạn băng Voronoi lan rộng ra 2 bên bờ khe chẻ (đến tận mép quad).
		float side_cracks = (1.0 - smoothstep(0.015, 0.13, vor))
			* (1.0 - smoothstep(0.0, 0.58, max(d_edge, 0.0)))
			* taper;
		float side_frost = (1.0 - smoothstep(0.0, 0.62, max(d_edge, 0.0))) * fbm(world_uv * 2.0) * 0.42 * taper;
		float front_flare = exp(-pow((along - progress) / 0.055, 2.0)) * (1.0 - smoothstep(0.0, 0.65, abs(x))) * step(progress, 0.99);
		float stars = star_flecks(vec2(x * 1.2, along * len_tile * 0.45) + vec2(0.0, -TIME * 0.08), 5.4) * trench;
		float edge_fade = (1.0 - smoothstep(0.88, 1.0, abs(x))) * (1.0 - smoothstep(0.95, 1.0, along));

		float alpha = clamp(max(trench * 0.96, max(cliff_lip * 0.95, max(side_cracks * 0.85, side_frost + front_flare))) * edge_fade * reveal * alive * fade, 0.0, 0.97);
		if (alpha < 0.018) {
			discard;
		}
		vec3 void_col = void_color.rgb + nebula_indigo.rgb * smoothstep(0.28, 0.85, fbm(world_uv * 1.4 - vec2(0.0, TIME * 1.2))) * 0.72 + white_core.rgb * stars * 1.3;
		vec3 frost_col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(cliff_lip + side_cracks * 0.85, 0.0, 1.0));
		vec3 col = mix(frost_col * (side_cracks * 1.05 + side_frost), void_col, trench);
		col += mix(cyan_color.rgb, white_core.rgb, clamp(razor_lip * 0.92, 0.0, 0.98)) * cliff_lip * 1.25;
		col += mix(cyan_color.rgb, white_core.rgb, 0.75) * front_flare * 1.65;
		float hdr = mix(1.0, intensity * 1.32, clamp(razor_lip + front_flare * 0.8 + side_cracks * 0.35, 0.0, 1.0));
		ALBEDO = col * hdr;
		ALPHA = alpha;
	} else if (mode == 1) {
		// === MODE 1: VẾT CHÉM DỌC CỰC ĐẠI 2 TẦNG KHI ĐẠI RÌU GIÁNG XUỐNG ===
		float u = clamp(UV.x, 0.0, 1.0);
		float reveal = 1.0 - smoothstep(progress - 0.12, progress + 0.04, u);
		if (reveal <= 0.005) {
			discard;
		}
		float y_abs = abs(UV.y * 2.0 - 1.0);
		float n = fbm(vec2(u * 9.0 - TIME * 4.5 + seed, UV.y * 5.0));
		float arch = pow(sin(u * 3.14159), 0.65);
		float ends = smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.94, 1.0, u));
		float alive = (close_progress <= 0.005) ? 1.0 : (1.0 - smoothstep(max(close_progress - 0.15, -0.05), close_progress + 0.08, n));
		if (alive <= 0.02) {
			discard;
		}

		if (layer_role < 0.5) {
			float hw = arch * 0.82;
			float d_v = y_abs - hw * 0.42 + (n - 0.5) * 0.12;
			float void_split = (1.0 - smoothstep(-0.04, 0.03, d_v)) * ends;
			float lip = exp(-pow(abs(d_v) / 0.11, 2.0)) * ends;
			float razor = exp(-pow(abs(d_v) / 0.042, 2.0)) * ends;
			float alpha = clamp(max(void_split * 0.94, lip * 0.96) * reveal * alive * fade, 0.0, 0.96);
			if (alpha < 0.02) {
				discard;
			}
			vec3 col = mix(mix(deep_cobalt.rgb, cyan_color.rgb, lip), void_color.rgb + nebula_indigo.rgb * 0.55, void_split);
			col += mix(cyan_color.rgb, white_core.rgb, razor) * lip * 1.3;
			ALBEDO = col * mix(1.0, intensity * 1.35, razor);
			ALPHA = alpha;
		} else {
			float hw2 = arch * 0.96;
			float env = (1.0 - smoothstep(0.16, hw2, y_abs)) * ends;
			float wisps = smoothstep(0.28, 0.80, n + (1.0 - y_abs) * 0.24);
			float hairline = exp(-pow((y_abs - hw2 * 0.68) / 0.035, 2.0)) * ends;
			float alpha2 = clamp((env * wisps * 0.55 + hairline * 0.82) * reveal * alive * fade, 0.0, 0.86);
			if (alpha2 < 0.018) {
				discard;
			}
			vec3 col2 = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(hairline + wisps * 0.48, 0.0, 1.0));
			col2 = mix(col2, white_core.rgb, clamp(hairline * 0.55, 0.0, 0.92));
			ALBEDO = col2 * (intensity * 0.95);
			ALPHA = alpha2;
		}
	} else {
		// === MODE 2: ẤN HOA BĂNG 8 CÁNH BẮC ÂU & SÓNG CHẤN ĐỘNG TẠI HỐ ĐẬP ĐẠI RÌU ===
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		float r_out = exp(-pow((r - mix(0.24, 0.92, progress)) / 0.032, 2.0));
		float r_in = exp(-pow((r - mix(0.12, 0.64, progress)) / 0.022, 2.0)) * 0.72;
		float petals = exp(-pow((abs(sin(ang * 4.0)) * r) / 0.022, 2.0)) * smoothstep(0.14, 0.24, r) * (1.0 - smoothstep(0.72, 0.94, r));
		float alpha = clamp((r_out * 0.94 + r_in * 0.68 + petals * 0.82) * (1.0 - smoothstep(0.93, 1.0, r)) * fade, 0.0, 0.92);
		if (alpha < 0.02) {
			discard;
		}
		vec3 col = mix(deep_cobalt.rgb, cyan_color.rgb, clamp(r_out + petals * 0.8, 0.0, 1.0));
		col = mix(col, white_core.rgb, clamp(r_out * 0.72 + petals * 0.45, 0.0, 0.95));
		ALBEDO = col * (intensity * 1.15);
		ALPHA = alpha;
	}
}
