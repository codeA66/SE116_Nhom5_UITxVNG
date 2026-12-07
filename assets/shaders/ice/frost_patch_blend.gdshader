shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 core_color : source_color = vec4(0.76, 0.93, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.42, 0.72, 0.92, 1.0);
uniform vec4 frost_vein_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float max_alpha : hint_range(0.0, 1.0) = 0.78;
uniform float edge_softness : hint_range(0.05, 0.6) = 0.22;
uniform float noise_scale : hint_range(1.0, 16.0) = 5.5;
uniform float noise_strength : hint_range(0.0, 0.4) = 0.16;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.14;
uniform float emission_strength : hint_range(0.0, 2.0) = 0.16;

varying vec2 v_world_xz;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float base_r = length(centered);
	float shape_noise = fbm(UV * noise_scale + vec2(3.1, 7.4)) - 0.5;
	float detail_noise = fbm(v_world_xz * 1.65 + vec2(11.3, 5.7));

	// Biến mép thành hình loang răng cưa tự nhiên nhưng giữ alpha = 0 trước biên hình vuông
	float perturbed_r = base_r + shape_noise * noise_strength * 2.0;
	float outer_limit = 0.90;
	float inner_limit = max(0.05, outer_limit - edge_softness);
	float mask = smoothstep(outer_limit, inner_limit, perturbed_r);
	mask *= smoothstep(0.98, 0.84, base_r);

	// Vân tinh thể băng nhẹ ở tâm và viền mỏng gần rìa
	float vein = smoothstep(0.60, 0.82, detail_noise);
	float rim = smoothstep(inner_limit - 0.12, inner_limit + 0.04, perturbed_r) * (1.0 - smoothstep(inner_limit + 0.04, outer_limit, perturbed_r));
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(1.0 - base_r * 0.85, 0.0, 1.0));
	col = mix(col, frost_vein_color.rgb, clamp(vein * 0.45 + rim * 0.35, 0.0, 1.0));

	ALBEDO = col;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.85;
	EMISSION = col * emission_strength;
	ALPHA = clamp(mask * max_alpha, 0.0, 1.0);
}
