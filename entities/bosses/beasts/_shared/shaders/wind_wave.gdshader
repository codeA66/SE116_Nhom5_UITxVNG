shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 color_primary : source_color = vec4(0.14, 0.94, 0.90, 1.0);
uniform vec4 color_core : source_color = vec4(0.92, 1.0, 0.99, 1.0);
uniform float scroll_speed = 3.2;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float glow_energy = 1.65;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV.x chạy dọc cánh cung/vòng, UV.y chạy từ mép trước (1.0) về đuôi mờ (0.0)
	float n1 = noise2(vec2(UV.x * 7.0 + TIME * scroll_speed, UV.y * 3.0 - TIME * scroll_speed * 0.7));
	float n2 = noise2(vec2(UV.x * 13.0 - TIME * scroll_speed * 1.3, UV.y * 5.0));
	float streaks = smoothstep(0.24, 0.85, n1 * 0.65 + n2 * 0.35);

	// Mép trước sắc sáng rực, đuôi phía sau tan mềm theo dải gió
	float edge_fade_x = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float lead = smoothstep(0.55, 0.96, UV.y);
	float tail = smoothstep(0.02, 0.72, UV.y);
	float mask = edge_fade_x * tail * (0.48 + 0.52 * streaks + 0.45 * lead);

	vec3 col = mix(color_primary.rgb, color_core.rgb, clamp(lead * 0.85 + streaks * 0.25, 0.0, 1.0));
	ALBEDO = col * glow_energy;
	ALPHA = clamp(mask * fade, 0.0, 0.96);
}
