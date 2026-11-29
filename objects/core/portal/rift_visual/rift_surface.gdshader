shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 tint : source_color = vec4(0.22, 0.89, 0.75, 1.0);
uniform int phase = 2;
uniform float progress = 1.0;
uniform float motion = 1.0;
uniform int shard_count = 4;
uniform int mote_count = 5;
uniform float distortion = 0.015;

float line_distance(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

float fracture(float y) {
	float a = 1.0 - abs(fract(y * 1.94 + 0.16) * 2.0 - 1.0);
	float b = 1.0 - abs(fract(y * 3.95 + 0.58) * 2.0 - 1.0);
	return y * 0.20 + a * 0.14 - b * 0.041 - 0.035;
}

float cut_line(vec2 p, vec2 a, vec2 b, float growth, float width) {
	vec2 tip = mix(a, b, max(growth, 0.001));
	float distance_to_line = line_distance(p, a, tip);
	return (1.0 - smoothstep(width * 0.3, width, distance_to_line)) * smoothstep(0.0, 0.16, growth);
}

float hash12(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Một lớp đốm sáng trôi về tâm vết nứt; chồng 2 lớp khác tốc độ cho cảm giác có chiều sâu bên kia
float depth_stars(vec2 p, float t, float scale, float speed) {
	float r = max(length(p), 0.001);
	vec2 polar = vec2(atan(p.y, p.x) * 1.59, log(r) * 1.4 + t * speed);
	vec2 g = polar * scale;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float seed = hash12(cell);
	vec2 o = vec2(seed - 0.5, fract(seed * 9.7) - 0.5) * 0.6;
	float star = 1.0 - smoothstep(0.02, 0.11, length(f - o));
	return star * step(0.62, seed) * smoothstep(0.02, 0.25, r);
}

float pane(vec2 p, float rotation, vec2 extent) {
	float c = cos(rotation);
	float s = sin(rotation);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * p / extent;
	return max(-q.y - 0.40, abs(q.x + q.y * 0.16) + (q.y - 0.25) * 0.51 - 0.54);
}

void vertex() {
	// Chỉ xoay nhẹ khi mặt cổng gần song song hướng nhìn để giữ cửa đọc được ở góc chéo.
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(MODEL_MATRIX[2].xyz);
	vec3 eye = INV_VIEW_MATRIX[3].xyz - origin;
	vec3 facing = normalize(vec3(eye.x, 0.0001, eye.z));
	float alignment = dot(axis, facing);
	axis *= alignment < 0.0 ? -1.0 : 1.0;
	vec3 normal = normalize(mix(axis, facing, 0.68 * (1.0 - smoothstep(0.30, 0.64, abs(alignment)))));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), normal));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
		MODEL_MATRIX[1], vec4(normal, 0.0), vec4(origin, 1.0));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.50, (0.5 - UV.y) * 1.38);
	float t = mix(3.2, TIME, motion);
	float opening = phase == 0 ? 0.0 : (phase == 1 ? smoothstep(0.01, 0.92, progress) : 1.0);
	float flash = phase == 3 ? pow(sin(clamp(progress, 0.0, 1.0) * 3.14159), 1.8) : 0.0;
	float grow = phase == 0 ? progress : 1.0;
	float height = 0.52 * smoothstep(0.0, 0.63, max(grow, opening));
	float spine = fracture(p.y);
	float left_flake = 1.0 - abs(fract(p.y * 3.15 + 0.62) * 2.0 - 1.0);
	float right_flake = 1.0 - abs(fract(p.y * 2.58 + 0.12) * 2.0 - 1.0);
	float envelope = clamp(1.0 - pow(abs(p.y) / 0.53, 1.86), 0.0, 1.0);
	float l = spine - opening * envelope * (0.19 + 0.31 * left_flake);
	float r = spine + opening * envelope * (0.22 + 0.27 * right_flake);
	float boundary = max(max(l - p.x, p.x - r), abs(p.y) - height);
	float aa = clamp(fwidth(p.x) * 0.70, 0.0025, 0.015);
	float interior = (1.0 - smoothstep(-aa, aa, boundary)) * smoothstep(0.04, 0.26, opening);
	float edge = 1.0 - smoothstep(0.002, aa + 0.012, abs(boundary));
	float glint = smoothstep(0.40, 0.96, sin(p.y * 67.0 + 0.89 * t) * 0.53 + sin(p.y * 33.0 - t) * 0.47);
	float slit = (1.0 - smoothstep(0.002, aa + 0.006, abs(p.x - spine)))
		* (1.0 - smoothstep(height - 0.02, height + 0.025, abs(p.y)));
	float branches = 0.0;
	vec2 a = vec2(fracture(0.22), 0.22);
	vec2 b = vec2(fracture(-0.18), -0.18);
	branches = max(branches, cut_line(p, a, vec2(-0.49, 0.39), smoothstep(0.13, 0.72, grow), aa + 0.005));
	branches = max(branches, cut_line(p, vec2(-0.31, 0.33), vec2(-0.63, 0.47), smoothstep(0.52, 0.97, grow), aa + 0.001));
	branches = max(branches, cut_line(p, b, vec2(0.55, -0.36), smoothstep(0.20, 0.81, grow), aa + 0.005));
	branches = max(branches, cut_line(p, vec2(0.36, -0.31), vec2(0.73, -0.28), smoothstep(0.53, 1.0, grow), aa + 0.001));
	branches = max(branches, cut_line(p, vec2(fracture(0.04), 0.04), vec2(0.57, 0.27), smoothstep(0.50, 1.0, grow), aa + 0.004));
	float branch_strength = branches * mix(0.76, 0.24, opening);

	float shard = 0.0;
	float shard_edge = 0.0;
	float shard_glint = 0.0;
	float shard_wake = 0.0;
	vec2 shard_offset = vec2(0.0);
	for (int i = 0; i < 5; i++) {
		if (i >= shard_count || opening < 0.08) {
			break;
		}
		float idx = float(i);
		float side = mod(idx, 2.0) == 0.0 ? 1.0 : -1.0;
		float size = i < 2 ? 1.0 : 0.47;
		float orbit = t * (0.93 + idx * 0.13) + idx * 2.05;
		float ejection = phase == 1 ? 1.0 + 0.48 * sin(progress * 3.14159) : 1.0;
		vec2 center = vec2(side * (0.30 + opening * (0.28 + idx * 0.051) * ejection), 0.33 - mod(idx * 0.31, 0.63));
		center += vec2(side * cos(orbit) * 0.090, sin(orbit * 0.82) * 0.102) * opening;
		float roll = sin(orbit * 0.88 + side) * 0.43;
		float angle = side * (0.41 + idx * 0.19) + roll + side * (1.0 - opening) * 0.82;
		float width = 0.56 + 0.44 * abs(cos(orbit * 0.76));
		float d = pane(p - center, angle, vec2(0.18 * width, 0.26) * size * opening);
		float face = (1.0 - smoothstep(-0.018, 0.024, d)) * opening;
		float rim = face * smoothstep(-0.13, -0.02, d);
		shard = max(shard, face);
		shard_edge = max(shard_edge, rim);
		shard_glint = max(shard_glint, rim * pow(max(cos(orbit * 1.28), 0.0), 9.0) * exp(-8.0 * length(p - center + vec2(0.0, -0.11) * size)));
		shard_offset += vec2(side * (2.2 + roll), 0.5 - idx * 0.21 + width * 0.38) * face;
		if (phase == 1 && i < 2) {
			vec2 wake_end = center - vec2(side * (0.18 + 0.11 * opening), 0.08);
			float wake = cut_line(p, center, wake_end, 1.0, aa * 0.66 + 0.0015);
			shard_wake = max(shard_wake, wake * opening * (1.0 - progress) * 0.68);
		}
	}

	float mote = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= mote_count || opening < 0.65) {
			break;
		}
		float idx = float(i);
		float age = fract(t * (0.27 + idx * 0.013) + idx * 0.307);
		float a0 = idx * 2.399 + age;
		vec2 at = vec2(cos(a0), sin(a0) * 0.53) * (0.82 - age * 0.64) + vec2(spine * 0.32, 0.02);
		mote = max(mote, (1.0 - smoothstep(aa * 0.35, aa + 0.012, length(p - at))) * sin(age * 3.14159) * 0.65);
	}

	float glimmer = exp(-37.0 * length(p - vec2(0.08, 0.01))) * interior;
	float drift = sin(t * 0.18) * 0.036;
	float plane = p.x - 0.48 * p.y + abs(p.y + 0.09) * 0.72 + drift;
	float echo = interior * smoothstep(0.07, 0.20, abs(plane)) * (0.09 + 0.055 * sin(plane * 26.0));
	float cut_face = interior * smoothstep(-0.093, -0.027, boundary) * (0.13 + 0.47 * glint);
	float envelope_glow = exp(-abs(boundary) * 24.0) * (0.14 + 0.13 * glint)
		* (1.0 - smoothstep(height - 0.004, height + 0.12, abs(p.y))) * smoothstep(0.0, 0.12, grow);
	float line = max(edge * opening * (0.43 + 0.57 * glint), slit * (1.0 - opening) * grow);
	vec2 shock = p - vec2(spine, -0.11);
	float flash_core = flash * exp(-7.2 * length(vec2(shock.x * 0.95, shock.y * 1.22))) * interior;
	float refraction = max(shard * 0.88, max(branches * 0.68, envelope_glow * (1.0 - interior)));
	float alpha = max(interior, max(refraction, max(line, max(branch_strength, max(mote, max(shard_edge, max(flash_core, shard_wake)))))));
	if (alpha < 0.013) {
		discard;
	}
	vec2 offset = (shard_offset + vec2(sign(p.x - spine) * -0.90, 0.15 + p.y * 0.55)) * distortion;
	vec3 background = texture(room, clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999))).rgb;
	vec3 glass = background * mix(vec3(0.84), vec3(0.72) + tint.rgb * 0.49, shard) + tint.rgb * shard * 0.070;
	// Bên trong: đường hầm xoáy nhẹ + 2 lớp đốm trôi vào tâm, thay cho mảng tối phẳng
	vec2 inner = vec2((p.x - spine) * 1.9, (p.y + 0.02) * 1.15);
	float r_in = length(inner);
	float tunnel = (0.5 + 0.5 * sin(log(max(r_in, 0.002)) * 9.0 + t * 1.6 + atan(inner.y, inner.x) * 2.0))
		* (1.0 - smoothstep(0.05, 0.55, r_in));
	float stars = depth_stars(inner, t, 4.0, 0.55) + depth_stars(inner * 1.7, t, 6.0, 0.95) * 0.6;
	float core = exp(-r_in * 6.5);
	vec3 void_color = vec3(0.009, 0.007, 0.015) + tint.rgb * (echo + cut_face) + vec3(0.54, 0.69, 1.0) * glimmer * 0.49
		+ tint.rgb * (tunnel * 0.16 + core * 0.35) + mix(tint.rgb, vec3(1.0), 0.6) * stars * 0.85;
	vec3 flare_color = mix(tint.rgb, vec3(1.0, 0.95, 0.88), 0.18 + 0.72 * glint);
	ALBEDO = mix(glass, void_color, interior);
	ALBEDO = mix(ALBEDO, flare_color, clamp(max(line, max(branch_strength, max(shard_edge * 0.69, mote))), 0.0, 1.0));
	ALBEDO += flare_color * (line * glint * 0.74 + envelope_glow * 0.39) + vec3(1.0, 0.97, 0.91) * flash_core * 2.9;
	ALBEDO += flare_color * (shard_glint * 1.90 + shard_wake);
	EMISSION = flare_color * (line * (0.46 + glint * 0.79) + branch_strength * 0.31 + mote * 0.33 + shard_edge * 0.23)
		+ vec3(1.0, 0.94, 0.86) * flash_core * 2.7;
	ALPHA = clamp(alpha + flash_core * 0.24, 0.0, 1.0);
}
