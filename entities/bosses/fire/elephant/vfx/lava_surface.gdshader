shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://entities/bosses/fire/elephant/vfx/materials/lava_basalt.gdshaderinc"

// 0: vũng, 1: sóng, 2: giọt, 3: lớp dung nham trên vòi.
uniform int style = 0;
uniform float molten_mode : hint_range(0.0, 1.0) = 0.0;
uniform vec4 crust : source_color = vec4(0.32, 0.125, 0.085, 1.0);
uniform vec4 melt : source_color = vec4(1.0, 0.24, 0.018, 1.0);
uniform vec4 lava_base : source_color = vec4(1.0, 0.34, 0.02, 1.0);
uniform vec4 lava_mid : source_color = vec4(1.0, 0.68, 0.07, 1.0);
uniform vec4 lava_core : source_color = vec4(1.0, 0.96, 0.56, 1.0);
uniform float flow_speed = 1.15;
uniform float bubble_intensity = 0.9;
uniform float energy_flow_dir = 0.0;
uniform float charge_progress : hint_range(0.0, 1.0) = 0.0;
uniform float flash_boost : hint_range(0.0, 3.0) = 0.0;
uniform float wave_radius = 1.0;
uniform float wave_width = 1.28;
uniform float wave_half_angle = 0.80285;
uniform float wave_height_scale = 1.0;
uniform float wave_range = 13.0;
uniform float wave_growth = 1.0;
uniform float wave_age = 0.0;
uniform float wave_fade = 1.0;
uniform vec2 arena_center;
uniform vec2 arena_extent = vec2(18.0, 16.0);
varying vec2 wave_metres;
varying vec2 wave_world;
varying float wave_progress;
varying vec3 drop_local_pos;

vec2 jitter(vec2 cell) {
	vec2 seed = fract(cell * vec2(0.1031, 0.11369));
	seed += dot(seed, seed.yx + 19.19);
	return fract(vec2(seed.x * seed.y, seed.x * seed.x)) * 0.86 + 0.07;
}

vec3 plates(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 closest = vec2(8.0);
	float shade = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 seed = jitter(cell + offset);
			vec2 direction = offset + seed - local;
			float distance_sq = dot(direction, direction);
			if (distance_sq < closest.x) {
				closest = vec2(distance_sq, closest.x);
				shade = seed.x;
			} else {
				closest.y = min(closest.y, distance_sq);
			}
		}
	}
	return vec3(sqrt(closest.y) - sqrt(closest.x), shade, closest.x);
}

void vertex() {
	if (style == 1) {
		float angle = (2.0 * UV.x - 1.0) * wave_half_angle;
		float along = angle * wave_radius;
		if (molten_mode > 0.5) {
			// Sóng lưỡi liềm dung nham Phase 2: vút cong ở hai đầu cánh, lớn dần theo quãng đường và nổi gai lửa dọc sống sóng.
			float progress = clamp((wave_radius - 1.0) / max(wave_range, 1.0), 0.0, 1.0);
			wave_progress = progress;
			float grow = mix(0.68, wave_growth, progress);
			float taper = pow(max(0.0, sin(3.14159 * UV.x)), 0.52);
			float depth = min(wave_width * mix(0.82, 1.18, progress), wave_radius * 0.52) * taper;
			float travelled = UV.y * depth;
			float ripples = sin(along * 4.6 - wave_age * 11.0) * 0.055
				+ sin(along * 11.4 + wave_age * 16.0) * 0.025;
			float crest = sin(3.14159 * min(UV.y, 1.0)) * exp(-UV.y * 1.65);
			float horn_sweep = (1.0 - taper) * min(wave_radius * 0.24, 1.85);
			float forward_lean = crest * 0.34 * taper * grow;
			float spines = (pow(abs(sin(along * 2.5 - wave_age * 11.5)), 2.2) * 0.28 + sin(along * 6.8 + wave_age * 16.0) * 0.08) * taper;
			float edge = wave_radius - travelled - horn_sweep + forward_lean + ripples * taper;
			float curl = (1.0 - taper) * (travelled * 0.24 + 0.14);
			float height = (crest * (0.58 + ripples * 2.2) + crest * spines) * taper * wave_height_scale * grow;
			VERTEX = vec3(sin(angle + sign(angle) * curl) * edge, height, cos(angle + sign(angle) * curl) * edge);
			wave_metres = vec2(along, travelled);
			wave_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		} else {
			wave_progress = 0.0;
			float taper = pow(max(0.0, sin(3.14159 * UV.x)), 0.62);
			float depth = min(wave_width, wave_radius * 0.44) * taper;
			float travelled = UV.y * depth;
			float ripples = sin(along * 5.1 - wave_age * 8.0) * 0.055
				+ sin(along * 13.7 + wave_age * 14.0) * 0.026;
			float edge = wave_radius - travelled + ripples * taper;
			float curl = (1.0 - taper) * travelled * 0.17;
			float crest = sin(3.14159 * min(UV.y, 1.0)) * exp(-UV.y * 1.95);
			float height = crest * (0.49 + ripples * 2.45) * taper * wave_height_scale;
			VERTEX = vec3(sin(angle + sign(angle) * curl) * edge, height, cos(angle + sign(angle) * curl) * edge);
			wave_metres = vec2(along, travelled);
			wave_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		}
	} else if (style == 2 && molten_mode > 0.5) {
		// Kéo giọt dung nham P2 thành giọt nham thạch thuôn mềm theo hướng bay (+Z).
		drop_local_pos = VERTEX;
		float tip_bias = clamp(VERTEX.z + 0.5, 0.0, 1.0);
		VERTEX.xy *= mix(0.58, 1.12, tip_bias);
		VERTEX.z *= 1.55;
	}
}

vec3 molten_puddle_color(vec2 uv) {
	vec2 p = (uv - 0.5) * 2.0;
	float raw_r = length(p);
	float t = TIME * flow_speed;
	// Biến dạng rìa bằng nhiễu 2D mượt (không dùng atan/chia r để tuyệt đối tránh xoáy tụ tại tâm).
	float edge_wobble = (basalt_noise(p * 3.4 + vec2(t * 0.18, -t * 0.14)) - 0.5) * 0.16;
	float r = raw_r + edge_wobble * smoothstep(0.30, 0.92, raw_r);
	if (r > 0.985) {
		discard;
	}

	// Hai lớp dòng dung nham đối lưu tạo dải chảy vàng rực uốn lượn tự nhiên (ridge filaments).
	vec2 uv_a = p * 2.85 + vec2(t * 0.24, -t * 0.16);
	vec2 uv_b = p * 3.55 + vec2(-t * 0.19, t * 0.22);
	vec2 warp = vec2(
		basalt_noise(uv_a + vec2(1.7, 3.1)) - 0.5,
		basalt_noise(uv_b.yx + vec2(5.3, 2.4)) - 0.5
	) * 1.15;
	float fbm_a = basalt_noise(uv_a + warp);
	float fbm_b = basalt_noise(uv_b - warp * 0.85 + vec2(4.2, 7.9));
	float fine_flow = basalt_noise(p * 7.2 + warp * 1.6 + vec2(t * 0.30, -t * 0.24));
	float magma_wave = fbm_a * 0.54 + fbm_b * 0.30 + fine_flow * 0.16;
	float ridge_a = 1.0 - abs(fbm_a * 2.0 - 1.0);
	float ridge_b = 1.0 - abs(fbm_b * 2.0 - 1.0);
	float hot_vein = clamp(pow(ridge_a, 2.4) * 0.72 + pow(ridge_b, 2.6) * 0.55, 0.0, 1.0);

	// Bọt dung nham sôi nổi rải rác tự nhiên: phồng lên vàng rực rồi vỡ thành tia méo tự nhiên (không tròn đều giả).
	vec3 cell = plates(p * 3.1 + warp * 0.42 + vec2(t * 0.10, -t * 0.08));
	float d_cell = sqrt(max(cell.z, 0.0)) + (fine_flow - 0.5) * 0.075;
	float cycle = fract(t * 0.54 + cell.y * 7.13);
	float dome = smoothstep(0.24, 0.02, d_cell) * smoothstep(0.0, 0.38, cycle) * (1.0 - smoothstep(0.62, 0.88, cycle));
	float ring_r = max(cycle - 0.54, 0.0) * 1.05;
	float splash_breakup = smoothstep(0.30, 0.72, fine_flow);
	float pop_ring = (1.0 - smoothstep(0.008, 0.052, abs(d_cell - ring_r))) * splash_breakup * smoothstep(0.54, 0.70, cycle) * (1.0 - smoothstep(0.76, 0.94, cycle));
	float bubbles = clamp(dome * 0.86 + pop_ring * 0.78, 0.0, 1.0) * bubble_intensity;

	// Vảy nguội sẫm cạnh sắc vừa (~18%) quanh rìa, viền rìa vảy ánh vàng-cam rực.
	float slag_noise = basalt_noise(p * 4.4 + warp * 0.58 + vec2(9.2, 4.7));
	float slag_zone = smoothstep(0.24, 0.62, raw_r) * (1.0 - smoothstep(0.84, 0.97, raw_r));
	float slag = smoothstep(0.68, 0.76, slag_noise) * slag_zone;
	float slag_ember_rim = smoothstep(0.57, 0.68, slag_noise) * (1.0 - slag) * slag_zone;
	float perimeter_cool = smoothstep(0.76, 0.985, r);

	// Phối màu vàng-cam nóng chảy sống động: cam sẫm -> cam cháy -> dải vàng-hổ phách chảy + lõi bọt sôi sáng.
	float body_heat = clamp(0.18 + magma_wave * 0.56 + (1.0 - smoothstep(0.0, 0.88, raw_r)) * 0.16, 0.0, 1.0);
	float peak_heat = clamp(hot_vein * 0.76 + bubbles * 0.92 + slag_ember_rim * 0.44, 0.0, 1.0);

	vec3 col = mix(lava_base.rgb, lava_mid.rgb, smoothstep(0.14, 0.68, body_heat));
	col = mix(col, lava_core.rgb, smoothstep(0.32, 0.92, peak_heat));
	col = mix(col, mix(crust.rgb * 1.25, lava_base.rgb * 0.72, 0.42), perimeter_cool * 0.86);
	col = mix(col, crust.rgb * (0.78 + 0.34 * fine_flow), slag * 0.92);
	return col;
}

vec3 molten_drop_color(vec2 uv, vec3 view_norm, vec3 local_pos) {
	float t = TIME * max(flow_speed, 0.9) * 1.6;
	float swirl = basalt_noise(uv * 5.2 + vec2(t * 0.35, -t * 0.45));
	float fine = basalt_noise(uv * 11.0 - vec2(t * 0.5, t * 0.3));
	float tip = smoothstep(-0.35, 0.55, local_pos.z);
	float fresnel = pow(1.0 - abs(view_norm.z), 1.65);
	float core_heat = clamp(tip * 0.55 + swirl * 0.42 + (1.0 - fresnel) * 0.22, 0.0, 1.0);
	vec3 col = mix(lava_base.rgb, lava_mid.rgb, smoothstep(0.12, 0.62, core_heat));
	col = mix(col, lava_core.rgb, smoothstep(0.58, 0.96, core_heat + fine * 0.16));
	float speck = smoothstep(0.76, 0.88, fine) * (1.0 - tip * 0.75);
	col = mix(col, crust.rgb, speck * 0.68);
	return col;
}

vec3 molten_wave_color(vec2 uv, vec3 plate) {
	float tips = sin(3.14159 * uv.x);
	float streak = sin(wave_metres.x * 22.0 + sin(wave_metres.x * 13.0 - wave_age * 14.0) * 2.6) * 0.5 + 0.5;
	float ragged_end = mix(0.72, 1.24, streak * streak) * (0.92 + 0.08 * tips);
	float breakup = 0.77 + 0.23 * plate.y;
	vec2 wall = arena_extent - abs(wave_world - arena_center);
	float clearance = min(wall.x, wall.y);
	if (clearance < 0.18 + 0.16 * plate.y) {
		discard;
	}
	if (uv.y > ragged_end * smoothstep(0.0, 0.28, wave_fade) || wave_fade < (1.0 - breakup) * (0.45 + uv.y * 0.55)) {
		discard;
	}
	// Dòng dung nham cao tốc chảy dọc cánh cung: mép chém vàng rực -> thân cam nóng -> rìa sau có vảy nguội tương phản.
	float flow_a = basalt_noise(vec2(wave_metres.x * 2.2, wave_metres.y * 3.6 + wave_age * 6.2));
	float flow_b = basalt_noise(vec2(wave_metres.x * 4.8 + 3.1, wave_metres.y * 6.4 + wave_age * 9.5));
	float veins = clamp(flow_a * 0.62 + flow_b * 0.38, 0.0, 1.0);
	float ridge = 1.0 - abs(flow_a * 2.0 - 1.0);
	float lip = 1.0 - smoothstep(0.012, 0.115 + 0.055 * streak, wave_metres.y);
	float slag_tail = smoothstep(0.68, 0.84, flow_b) * smoothstep(0.32, 0.88, uv.y);

	vec3 col = mix(lava_base.rgb, lava_mid.rgb, smoothstep(0.18, 0.78, veins + 0.18 * (1.0 - uv.y)));
	col = mix(col, lava_core.rgb, clamp(pow(lip, 1.15) * (0.85 + 0.15 * streak) + pow(ridge, 2.8) * 0.42, 0.0, 1.0));
	col = mix(col, crust.rgb * 0.9, slag_tail * 0.78);
	col *= mix(1.0, 0.58, smoothstep(0.70, 1.2, uv.y));
	col *= mix(vec3(0.55, 0.34, 0.22), vec3(1.0), smoothstep(0.19, 0.60, clearance));
	return col;
}

void fragment() {
	if (style == 0) {
		if (molten_mode > 0.5) {
			ALBEDO = molten_puddle_color(UV);
		} else {
			vec2 p = (UV - 0.5) * 2.0;
			float smoulder = 0.94 + 0.085 * sin(TIME * 1.6 + length(p) * 9.0);
			float edge = smoothstep(0.69, 1.02, length(p));
			ALBEDO = basalt_ground(p * 0.43, smoulder, 0.0, 0.24, 0.86).rgb * mix(1.0, 0.79, edge);
		}
	} else if (style == 1 && molten_mode > 0.5) {
		float shear = sin(wave_metres.x * 4.2 - wave_age * 6.0) * 0.16;
		vec2 sample_point = (wave_metres + vec2(wave_age * 0.58 + shear, wave_age * 1.7)) * vec2(3.1, 3.9);
		ALBEDO = molten_wave_color(UV, plates(sample_point));
	} else if (style == 2 && molten_mode > 0.5) {
		ALBEDO = molten_drop_color(UV, NORMAL, drop_local_pos);
	} else {
		vec2 tile_count = vec2(5.4);
		if (style == 2) {
			tile_count = vec2(4.0, 2.6);
		} else if (style == 3) {
			tile_count = vec2(4.0, 2.5);
		}
		vec2 sample_point = UV * tile_count;
		if (style == 1) {
			float shear = sin(wave_metres.x * 4.2 - wave_age * 6.0) * 0.16;
			sample_point = (wave_metres + vec2(wave_age * 0.58 + shear, wave_age * 1.7)) * vec2(3.1, 3.9);
		} else if (style == 3 && abs(energy_flow_dir) > 0.01) {
			// Cuộn dòng năng lượng dọc thân vòi: dương chạy ra đầu vòi, âm đảo chiều hút chảy ngược vào trong.
			sample_point.y += TIME * flow_speed * energy_flow_dir * 0.95;
		}
		vec3 plate = plates(sample_point);
		float pulse = 0.93 + 0.07 * sin(TIME * 3.0 + plate.y * 15.0);
		float fissure = 1.0 - smoothstep(0.014, 0.075, plate.x);
		float heat = 1.0 - smoothstep(0.03, 0.26, plate.x);
		vec3 base_lava = mix(melt.rgb, lava_base.rgb, molten_mode);
		vec3 mid_lava = mix(vec3(1.0, 0.69, 0.13), lava_mid.rgb, molten_mode);
		vec3 hot_core = mix(vec3(1.0, 0.79, 0.28), lava_core.rgb, molten_mode);
		vec3 stone = crust.rgb * (0.63 + plate.y * 0.76 + 0.15 * smoothstep(0.1, 0.4, plate.z));
		float melt_mix = mix(0.82, 0.96, molten_mode);
		vec3 color = mix(stone, base_lava * pulse, max(heat * melt_mix, molten_mode * 0.65));
		color = mix(color, mid_lava * pulse, max(fissure * 0.94, molten_mode * 0.55 * plate.y));
		if (style == 1) {
			float tips = sin(3.14159 * UV.x);
			float streak = sin(wave_metres.x * 28.0 + sin(wave_metres.x * 19.0 - wave_age * 9.0) * 2.2) * 0.5 + 0.5;
			float ragged_end = mix(0.76, 1.21, streak * streak) * (0.90 + 0.1 * tips);
			float breakup = 0.77 + 0.23 * plate.y;
			vec2 wall = arena_extent - abs(wave_world - arena_center);
			float clearance = min(wall.x, wall.y);
			if (clearance < 0.18 + 0.16 * plate.y) {
				discard;
			}
			if (UV.y > ragged_end * smoothstep(0.0, 0.31, wave_fade) || wave_fade < (1.0 - breakup) * (0.48 + UV.y * 0.52)) {
				discard;
			}
			float lip = 1.0 - smoothstep(0.014, 0.09 + 0.042 * streak, wave_metres.y);
			float hot_shear = pow(max(0.0, sin(wave_metres.y * 33.0 + wave_metres.x * 3.2 + wave_age * 15.0)), 10.0);
			color = mix(color, base_lava, lip * 0.82 + hot_shear * 0.14);
			color = mix(color, hot_core, pow(lip, 1.35) * (0.72 + 0.28 * streak));
			color *= mix(1.0, 0.52, smoothstep(0.68, 1.2, UV.y));
			color *= mix(vec3(0.55, 0.34, 0.22), vec3(1.0), smoothstep(0.19, 0.60, clearance));
		} else {
			float edge = pow(1.0 - abs(NORMAL.z), 2.0);
			color = mix(color, mid_lava, edge * 0.72 + molten_mode * 0.28);
			color = mix(color, hot_core, edge * 0.55 + molten_mode * 0.25 * (1.0 - smoothstep(0.2, 0.8, UV.y)));
			if (style == 3) {
				if (abs(energy_flow_dir) > 0.01 || charge_progress > 0.01) {
					float wave = sin(UV.y * 12.56637 + TIME * max(flow_speed, 0.8) * 6.5 * energy_flow_dir) * 0.5 + 0.5;
					float stream_band = pow(wave, 2.2) * (0.35 + 0.65 * charge_progress) * clamp(abs(energy_flow_dir) + charge_progress * 0.4, 0.0, 1.4);
					color += hot_core * stream_band * 0.62;
				}
				if (flash_boost > 0.001) {
					float core_heat = clamp((1.0 - UV.y) * 0.65 + (1.0 - abs(NORMAL.z)) * 0.55, 0.0, 1.0);
					vec3 flash_col = mix(vec3(1.45, 0.62, 0.06), vec3(2.15, 1.82, 0.78), core_heat);
					color = mix(color, flash_col, clamp(flash_boost * 0.44, 0.0, 0.88));
				}
			}
		}
		ALBEDO = color;
	}
}
