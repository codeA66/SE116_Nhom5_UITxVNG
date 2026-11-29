shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// 40 dải gió bám xương (40 * 5 = 200 vec4 < 256 limit của GLES3) bò nối tiếp từ ngực qua cổ, cánh, chân và đuôi.
uniform vec4 guides[200];
uniform float crawl_progress : hint_range(0.0, 1.5) = 0.0;
uniform float surge : hint_range(0.0, 1.5) = 0.0;
uniform float flight_boost : hint_range(0.0, 1.5) = 0.0;
uniform float opacity_mult : hint_range(0.0, 1.0) = 1.0;
uniform vec3 outer_color : source_color = vec3(0.08, 0.84, 0.92);
uniform vec3 body_color : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 core_color : source_color = vec3(0.92, 1.0, 0.99);

varying float v_delay;
varying float v_duration;
varying float v_is_trail;
varying float v_seed;

vec3 curve_at(int offset, float t) {
	float progress = clamp(t, 0.0, 1.0) * 4.0;
	int segment = min(int(progress), 3);
	float u = progress - float(segment);
	vec3 a = guides[offset + max(segment - 1, 0)].xyz;
	vec3 b = guides[offset + segment].xyz;
	vec3 c = guides[offset + segment + 1].xyz;
	vec3 d = guides[offset + min(segment + 2, 4)].xyz;
	return 0.5 * (2.0 * b + (c - a) * u + (2.0 * a - 5.0 * b + 4.0 * c - d) * u * u + (d - a + 3.0 * (b - c)) * u * u * u);
}

void vertex() {
	int offset = int(UV2.x + 0.5) * 5;
	v_delay = COLOR.r;
	v_duration = COLOR.g;
	v_is_trail = COLOR.b;
	v_seed = COLOR.a * 12.0;

	float t = UV.x;
	vec3 point = curve_at(offset, t);
	vec3 tangent = normalize(curve_at(offset, min(t + 0.015, 1.0)) - curve_at(offset, max(t - 0.015, 0.0)) + vec3(0.0, 0.0001, 0.0));
	float flutter = pow(t, 1.55) * v_is_trail;
	float phase = TIME * (4.4 + flight_boost * 3.8) - t * 7.2 + v_seed;
	point += vec3(cos(phase) * 0.28, sin(phase * 1.15) * 0.34, sin(phase * 0.65) * 0.22) * flutter * (1.0 + flight_boost * 0.45);

	vec3 eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX[3]).xyz;
	vec3 wide = cross(tangent, normalize(eye - point));
	if (length(wide) < 0.01) {
		wide = cross(tangent, vec3(0.001, 1.0, 0.0));
	}
	float body_taper = 0.48 + 0.52 * sin(t * 3.14159);
	float trail_taper = pow(max(1.0 - t, 0.0), 0.72) + 0.04;
	float taper = mix(body_taper, trail_taper, v_is_trail);
	float wave_width = 0.82 + 0.14 * sin(phase * 0.8);
	VERTEX = point + normalize(wide) * (UV.y * 2.0 - 1.0) * (guides[offset].w * 0.80) * taper * wave_width;
}

void fragment() {
	float growth = clamp((crawl_progress - v_delay) / max(v_duration, 0.05), 0.0, 1.0);
	if (growth <= 0.005) {
		discard;
	}
	float head_u = growth * 1.14;
	float visible_u = smoothstep(0.0, 0.08, growth) * (1.0 - smoothstep(head_u - 0.14, head_u + 0.03, UV.x));
	float front_flash = (1.0 - smoothstep(0.01, 0.15, abs(head_u - 0.05 - UV.x))) * (1.0 - smoothstep(0.86, 1.0, growth));

	float x = abs(UV.y * 2.0 - 1.0);
	float filament_wave = 0.5 + 0.5 * sin(UV.x * 24.0 - TIME * (9.0 + flight_boost * 10.0) + v_seed);
	float filament_wave2 = 0.5 + 0.5 * cos(UV.x * 13.0 - TIME * 6.0 - v_seed * 0.5);
	float edge_mask = 1.0 - smoothstep(0.45, 0.92, x);
	float mid_mask = 1.0 - smoothstep(0.14, 0.62, x);
	float core_mask = exp(-x * x * 13.5) * (0.60 + 0.40 * filament_wave);

	float alpha = clamp((edge_mask * 0.64 + core_mask * 0.50) * visible_u * mix(0.92, 0.86 + flight_boost * 0.12, v_is_trail), 0.0, 1.0) * opacity_mult;
	if (alpha < 0.025) {
		discard;
	}
	vec3 col = mix(outer_color, body_color, clamp(mid_mask + filament_wave2 * 0.25, 0.0, 1.0));
	col = mix(col, core_color, clamp(core_mask * 1.05 + front_flash * 0.90 + flight_boost * v_is_trail * 0.28, 0.0, 1.0));
	col += vec3(0.24, 0.40, 0.42) * (core_mask * 0.52 + front_flash * 0.95 + surge * 0.35);
	ALBEDO = col;
	ALPHA = alpha;
}
