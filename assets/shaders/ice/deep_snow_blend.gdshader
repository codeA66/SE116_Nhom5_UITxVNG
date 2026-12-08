shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 core_color : source_color = vec4(0.86, 0.92, 0.97, 1.0);
uniform vec4 edge_color : source_color = vec4(0.62, 0.72, 0.82, 1.0);
uniform vec4 drift_shadow : source_color = vec4(0.46, 0.56, 0.68, 1.0);
uniform float max_alpha : hint_range(0.0, 1.0) = 0.88;
uniform float edge_softness : hint_range(0.05, 0.6) = 0.28;
uniform float noise_scale : hint_range(1.0, 16.0) = 4.2;
uniform float noise_strength : hint_range(0.0, 0.4) = 0.18;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.92;

varying vec2 v_world_xz;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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
		p *= 2.03;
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
	float shape_noise = fbm(UV * noise_scale + v_world_xz * 0.18) - 0.5;
	float drift_noise = fbm(v_world_xz * 1.15 + vec2(6.4, 2.9));

	float perturbed_r = base_r + shape_noise * noise_strength * 2.0;
	float outer_limit = 0.92;
	float inner_limit = max(0.05, outer_limit - edge_softness);
	float mask = smoothstep(outer_limit, inner_limit, perturbed_r);
	mask *= smoothstep(0.98, 0.85, base_r);

	// Tạo độ gợn tuyết xốp mềm ở mặt trên và viền bóng nhẹ
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(1.0 - base_r * 0.78, 0.0, 1.0));
	col = mix(drift_shadow.rgb, col, smoothstep(0.25, 0.75, drift_noise));

	ALBEDO = col;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.12;
	ALPHA = clamp(mask * max_alpha, 0.0, 1.0);
}
