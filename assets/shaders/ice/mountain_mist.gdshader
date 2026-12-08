shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 mist_color : source_color = vec4(0.76, 0.87, 0.97, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.48, 0.64, 0.80, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.55;
uniform float noise_scale : hint_range(0.005, 0.08) = 0.022;
uniform vec2 wind_speed = vec2(0.014, 0.008);
uniform float threshold : hint_range(0.1, 0.8) = 0.36;
uniform float softness : hint_range(0.05, 0.6) = 0.34;
uniform vec2 clear_center = vec2(30.0, -18.0);
uniform float clear_radius : hint_range(0.0, 140.0) = 28.0;
uniform float outer_fade_radius : hint_range(120.0, 320.0) = 250.0;

varying vec2 v_world_xz;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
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
		p *= 2.05;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv1 = v_world_xz * noise_scale + TIME * wind_speed;
	vec2 uv2 = v_world_xz * (noise_scale * 1.75) - TIME * (wind_speed * 0.65) + vec2(9.4, 3.7);
	float n = fbm(uv1) * 0.65 + fbm(uv2) * 0.35;

	float dist = length(v_world_xz - clear_center);
	float inner_mask = mix(0.28, 1.0, smoothstep(clear_radius, clear_radius + 70.0, dist));
	float outer_mask = 1.0 - smoothstep(outer_fade_radius - 50.0, outer_fade_radius, dist);
	float cloud = smoothstep(threshold, threshold + softness, n);

	ALBEDO = mix(shadow_tint.rgb, mist_color.rgb, smoothstep(0.3, 0.8, n));
	ALPHA = clamp(cloud * density * inner_mask * outer_mask, 0.0, 0.92);
}
