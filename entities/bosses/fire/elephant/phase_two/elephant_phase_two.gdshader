shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

// Shader Voi Chiến Phase 2 — "Dung Nham Giáp Vương (Magma-Clad Juggernaut)":
// Bám sát concept art: giáp obsidian tối giàu tương phản, mạch dung nham đỏ-cam tự nhiên tập trung ở
// móng chân, vòi, ngà, tai lớn & núi lửa mọc trên lưng kèm dòng dung nham 3D đổ dọc hai bên hông.

uniform bool is_volcano = false;
uniform bool transitioning = false;
uniform float stage_legs : hint_range(0.0, 1.0) = 1.0;
uniform float stage_trunk : hint_range(0.0, 1.0) = 1.0;
uniform float stage_head : hint_range(0.0, 1.0) = 1.0;
uniform float stage_back : hint_range(0.0, 1.0) = 1.0;
uniform float volcano_grow : hint_range(0.0, 1.0) = 1.0;
uniform float lava_overflow : hint_range(0.0, 1.0) = 1.0;
uniform vec3 volcano_anchor_local = vec3(0.0, 3.84, 0.06);
uniform vec3 volcano_up_local = vec3(0.0, 1.0, 0.0);

varying vec4 v_col;
varying vec2 v_uv;
varying vec2 v_uv2;
varying vec3 v_local;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float voronoi_crack(vec3 p) {
	vec3 cell = floor(p);
	vec3 local = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 c = cell + o;
				vec3 r = vec3(
					hash31(c),
					hash31(c + vec3(17.1, 31.7, 11.3)),
					hash31(c + vec3(41.3, 13.9, 29.5))
				);
				vec3 diff = o + 0.14 + 0.72 * r - local;
				float d = dot(diff, diff);
				if (d < d1) {
					d2 = d1;
					d1 = d;
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void vertex() {
	v_col = COLOR;
	v_uv = UV;
	v_uv2 = UV2;
	float vy = 1.0 - UV.y;
	int part = int(floor(vy * 0.5 + 0.001));

	if (is_volcano) {
		if ((part == 6 || part == 7) && volcano_grow < 0.999) {
			vec3 up_n = normalize(volcano_up_local);
			vec3 rel = VERTEX - volcano_anchor_local;
			float h = max(dot(rel, up_n), 0.0);
			vec3 lat = rel - up_n * h;
			float g = smoothstep(0.0, 1.0, volcano_grow);
			float rad_g = mix(0.56, 1.0, smoothstep(0.0, 0.82, g));
			float rumble = sin(TIME * 46.0 + rel.x * 16.0 + rel.z * 14.0) * 0.024 * (1.0 - g) * smoothstep(0.0, 0.14, g);
			VERTEX = volcano_anchor_local + lat * rad_g + up_n * (h * mix(0.015, 1.0, g) + rumble);
		}
		if (part == 7 && volcano_grow > 0.1) {
			vec3 up_n = normalize(volcano_up_local);
			float boil = sin(TIME * 4.4 + VERTEX.x * 9.0 + VERTEX.z * 8.0) * 0.024 * volcano_grow;
			VERTEX += up_n * boil;
		}
	} else if (transitioning) {
		VERTEX += NORMAL * 0.004;
	}

	v_local = VERTEX;
}

float stage_for(int idx) {
	if (idx == 0) {
		return stage_legs;
	} else if (idx == 1) {
		return stage_trunk;
	} else if (idx == 2) {
		return stage_head;
	}
	return stage_back;
}

void fragment() {
	int stage_idx = int(floor(v_uv.x * 0.5 + 0.001));
	float sweep_u = clamp(v_uv.x - float(stage_idx) * 2.0, 0.0, 1.0);
	float vy = 1.0 - v_uv.y;
	int part = int(floor(vy * 0.5 + 0.001));
	float fx_t = clamp(vy - float(part) * 2.0, 0.0, 1.0);

	vec3 obsidian = vec3(0.075, 0.068, 0.082);
	vec3 deep_red = vec3(0.68, 0.06, 0.012);
	vec3 molten_orange = vec3(1.0, 0.30, 0.018);
	vec3 bright_amber = vec3(1.0, 0.62, 0.08);
	vec3 gold_core = vec3(1.0, 0.88, 0.36);

	vec3 warp = vec3(
		noise3(v_local * 2.2),
		noise3(v_local * 2.2 + vec3(7.3, 1.9, 4.1)),
		noise3(v_local * 2.2 + vec3(2.1, 8.4, 3.7))
	) * 0.42;
	float n_flow = noise3(v_local * 3.6 + vec3(0.0, TIME * 1.7, 0.0));
	float n_patch = noise3(v_local * 1.35 + vec3(3.1, 1.4, 5.2));
	float pulse = 0.92 + 0.08 * sin(TIME * 3.8 + n_flow * 4.0);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);

	float burn_edge = 0.0;

	if (is_volcano) {
		if (part == 6 || part == 7) {
			if (volcano_grow <= 0.015) { discard; }
			burn_edge = (1.0 - smoothstep(0.0, 0.32, volcano_grow)) * 0.75;
		} else if (part == 8) {
			if (lava_overflow <= 0.005) { discard; }
			float cascade_t = v_uv2.x;
			float front = lava_overflow * 1.14 - cascade_t + (n_flow - 0.5) * 0.08;
			if (front < 0.0) { discard; }
			burn_edge = 1.0 - smoothstep(0.0, 0.14, front);
		}
	} else {
		float stg = stage_for(stage_idx);
		float cut = sweep_u + (n_flow - 0.5) * 0.14;
		float front = stg * 1.24 - 0.12 - cut;
		if (stg <= 0.001 || front < 0.0) { discard; }
		if (stg < 0.999) {
			burn_edge = 1.0 - smoothstep(0.0, 0.18, front);
		}
	}

	vec3 albedo = v_col.rgb;
	vec3 emission = vec3(0.0);

	if (part == 1) {
		// 4 chân & móng: ủng dung nham cam đỏ đậm dưới móng + khe nứt basalt đỏ-cam leo dọc cẳng chân.
		float crack_d = voronoi_crack(v_local * 2.2 + warp);
		float crack = (1.0 - smoothstep(0.018, 0.075, crack_d)) * smoothstep(0.22, 0.78, fx_t + 0.20);
		float boot = smoothstep(0.56, 0.90, fx_t + (n_flow - 0.5) * 0.16);
		float heat = clamp(max(boot, crack * 0.85), 0.0, 1.0);
		vec3 lava_c = mix(deep_red, molten_orange, smoothstep(0.10, 0.52, heat));
		lava_c = mix(lava_c, bright_amber, smoothstep(0.50, 0.86, heat));
		lava_c = mix(lava_c, gold_core, smoothstep(0.84, 1.0, heat * (0.78 + 0.22 * n_flow)));
		albedo = mix(obsidian, lava_c * 0.42, heat);
		emission = lava_c * heat * (0.82 + boot * 0.52) * pulse;
	} else if (part == 2) {
		// Vòi bọc giáp & đôi ngà cong phủ dung nham đỏ-cam nóng chảy!
		float crack_d = voronoi_crack(v_local * 2.5 + warp + vec3(0.0, TIME * 0.35, 0.0));
		float vein = 1.0 - smoothstep(0.022, 0.090, crack_d);
		float tip_coat = smoothstep(0.45, 0.92, fx_t + (n_flow - 0.5) * 0.16);
		float heat = clamp(max(tip_coat * 0.88, vein * (0.45 + 0.45 * fx_t)), 0.0, 1.0);
		vec3 lava_c = mix(deep_red, molten_orange, smoothstep(0.10, 0.50, heat));
		lava_c = mix(lava_c, bright_amber, smoothstep(0.48, 0.84, heat));
		lava_c = mix(lava_c, gold_core, smoothstep(0.84, 1.0, heat));
		albedo = mix(v_col.rgb * 0.78, lava_c * 0.40, heat);
		emission = lava_c * heat * (0.78 + tip_coat * 0.58) * pulse;
	} else if (part == 3) {
		// Giáp thân, đầu & tai lớn: giữ obsidian tối sắc cạnh + khe nứt dung nham cụm tự nhiên (không dày lưới!).
		float crack_d = voronoi_crack(v_local * 1.48 + warp);
		float cluster = smoothstep(0.32, 0.68, n_patch + (fx_t - 0.38) * 0.55);
		float crack = (1.0 - smoothstep(0.014, 0.058, crack_d)) * cluster;
		vec3 magma = mix(deep_red, molten_orange, smoothstep(0.12, 0.60, crack));
		magma = mix(magma, bright_amber, smoothstep(0.62, 1.0, crack));
		albedo = mix(v_col.rgb * 0.88, magma * 0.40, crack);
		emission = magma * crack * (0.95 + 0.35 * n_flow) * pulse + deep_red * rim * 0.16;
	} else if (part == 4) {
		// Mắt, ấn trán, mạch sáng gốc trên tai & 4 chậu lửa bùng sáng cam vàng -> trắng lõi!
		vec3 glow_c = mix(molten_orange, bright_amber, smoothstep(0.45, 0.82, fx_t));
		glow_c = mix(glow_c, gold_core, smoothstep(0.82, 0.99, fx_t));
		albedo = glow_c * 0.45;
		emission = glow_c * (1.25 + fx_t * 0.65) * pulse;
	} else if (part == 5) {
		// Khung chòi chiến & vải choàng đỏ hai bên hông cháy xém mép than hồng tự nhiên!
		float char_zone = smoothstep(0.42, 0.86, fx_t + (n_flow - 0.5) * 0.22);
		float ember_rim = smoothstep(0.46, 0.68, fx_t + (n_flow - 0.5) * 0.20) * (1.0 - smoothstep(0.78, 0.98, fx_t));
		albedo = mix(v_col.rgb * 0.86, vec3(0.06, 0.045, 0.045), char_zone);
		emission = mix(deep_red, molten_orange, n_flow) * ember_rim * 1.05 * pulse;
	} else if (part == 6) {
		// Khối núi lửa basalt nứt mọc trên lưng voi: đá basalt đen sắc cạnh + khe dung nham đỏ cam nóng lên miệng!
		float crack_d = voronoi_crack(v_local * 2.4 + warp * 0.7);
		float crack = 1.0 - smoothstep(0.018, 0.075, crack_d);
		float rim_heat = smoothstep(0.58, 0.96, fx_t);
		float heat = clamp(max(crack * (0.42 + 0.55 * fx_t), rim_heat * 0.62), 0.0, 1.0);
		vec3 rock = mix(vec3(0.075, 0.058, 0.064), vec3(0.17, 0.10, 0.075), n_flow * 0.55);
		vec3 magma = mix(deep_red, molten_orange, smoothstep(0.12, 0.60, heat));
		magma = mix(magma, bright_amber, smoothstep(0.62, 1.0, heat));
		albedo = mix(rock, magma * 0.42, heat);
		emission = magma * heat * (0.95 + rim_heat * 0.55) * pulse;
	} else if (part == 7) {
		// Hồ dung nham sôi sùng sục trong miệng núi lửa trên lưng!
		float boil = noise3(v_local * 4.8 + vec3(TIME * 0.8, TIME * 1.3, -TIME * 0.6));
		float core = clamp(fx_t * 0.78 + boil * 0.36, 0.0, 1.0);
		vec3 lake = mix(molten_orange, bright_amber, smoothstep(0.20, 0.70, core));
		lake = mix(lake, gold_core, smoothstep(0.72, 1.0, core));
		albedo = lake * 0.48;
		emission = lake * (1.15 + core * 0.55) * pulse;
	} else if (part == 8) {
		// Dòng sông dung nham 3D tràn đổ qua thành chòi chảy xuống 2 bên hông (đỏ cam sâu ở rìa -> vàng cam rực giữa dòng!).
		float stream_flow = noise3(vec3(v_local.x * 4.5, v_uv2.x * 7.5 - TIME * 2.2, v_local.z * 4.5));
		float ridge = v_uv2.y;
		float heat = clamp(0.28 + ridge * 0.46 + stream_flow * 0.28, 0.0, 1.0);
		vec3 river = mix(deep_red, molten_orange, smoothstep(0.08, 0.48, heat));
		river = mix(river, bright_amber, smoothstep(0.46, 0.84, heat));
		river = mix(river, gold_core, smoothstep(0.84, 1.0, heat));
		albedo = river * 0.45;
		emission = river * (0.95 + ridge * 0.48) * pulse;
	}

	emission += mix(molten_orange, gold_core, burn_edge) * burn_edge * 1.35;
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = 0.86;
}
