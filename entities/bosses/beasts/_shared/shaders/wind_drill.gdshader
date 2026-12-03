shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Shader mũi khoan lốc gió xoắn ốc: UV.y = 0 tại mũi nhọn trước, UV.y = 1 tại miệng rộng phía sau.
uniform vec4 color_primary : source_color = vec4(0.12, 0.90, 0.94, 1.0);
uniform vec4 color_core : source_color = vec4(0.94, 1.0, 1.0, 1.0);
uniform float spiral_turns = 4.2;
uniform float scroll_speed = 9.0;
uniform float glow_energy = 2.1;
uniform float alpha_scale : hint_range(0.0, 1.5) = 0.92;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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
	// Gân gió xoắn ốc chạy ngược từ mũi nhọn (UV.y = 0) về miệng sau (UV.y = 1)
	float spiral_phase = (UV.x * 2.0 + UV.y * spiral_turns) * 6.2831853 - TIME * scroll_speed;
	float band_main = 0.5 + 0.5 * sin(spiral_phase);
	float band_sharp = pow(band_main, 2.2);

	float n1 = noise2(vec2(UV.x * 8.0 + TIME * 2.5, UV.y * 5.0 - TIME * scroll_speed * 0.45));
	float n2 = noise2(vec2(UV.x * 16.0 - TIME * 3.8, UV.y * 9.0 - TIME * scroll_speed * 0.65));
	float wisps = smoothstep(0.28, 0.86, n1 * 0.6 + n2 * 0.4);

	// Mũi nhọn sáng rực, miệng sau tan mềm thành dải khí xoáy
	float tip_mask = smoothstep(0.0, 0.14, UV.y);
	float tip_hot = 1.0 - smoothstep(0.04, 0.46, UV.y);
	float rear_fade = 1.0 - smoothstep(0.56, 1.0, UV.y);

	// Nhấn sáng nhẹ theo góc nhìn (fresnel) để hình khối nón đọc rõ từ góc camera chéo
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 1.35);

	float density = tip_mask * rear_fade * (0.24 + 0.54 * band_sharp + 0.34 * wisps + 0.40 * tip_hot + 0.32 * fresnel);
	vec3 col = mix(color_primary.rgb, color_core.rgb, clamp(tip_hot * 0.85 + band_sharp * 0.42 + fresnel * 0.25, 0.0, 1.0));

	ALBEDO = col * glow_energy;
	ALPHA = clamp(density * alpha_scale * fade, 0.0, 0.96);
}
