shader_type spatial;

uniform sampler2D floor_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wing_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 sweep_color : source_color = vec4(1.0, 0.32, 0.08, 1.0);
uniform float sweep_position = -0.2;
uniform float sweep_gain = 0.0;
uniform float blaze_intensity : hint_range(0.0, 1.0) = 0.0;

float _hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float _noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = _hash(i);
	float b = _hash(i + vec2(1.0, 0.0));
	float c = _hash(i + vec2(0.0, 1.0));
	float d = _hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec3 base_floor = texture(floor_texture, UV).rgb;
	float wing = texture(wing_mask, UV).r;
	vec3 emit = vec3(0.0);

	if (sweep_gain > 0.0) {
		// Cùng hệ UV chiếu sàn 38 m với bản nướng cánh.
		float distance_from_center = abs(UV.x - 0.5) * 38.0;
		float span = clamp((distance_from_center - 5.6) / 10.8, 0.0, 1.0);
		float wave = 1.0 - smoothstep(0.025, 0.18, abs(span - sweep_position));
		emit += sweep_color.rgb * wing * wave * sweep_gain;
	}

	if (blaze_intensity > 0.001 && wing > 0.01) {
		// Phase 3: logo đôi cánh trên sàn bùng cháy rực với mạch lửa mặt trời cuộn tỏa ra hai phía.
		vec2 radial_uv = vec2(abs(UV.x - 0.5), UV.y);
		float n1 = _noise(radial_uv * vec2(18.0, 14.0) - vec2(TIME * 2.1, TIME * 0.8));
		float n2 = _noise(radial_uv * vec2(34.0, 26.0) - vec2(TIME * 3.4, -TIME * 1.1));
		float flow = clamp(n1 * 0.62 + n2 * 0.38, 0.0, 1.0);
		float pulse = 0.88 + 0.12 * sin(TIME * 4.5 - abs(UV.x - 0.5) * 20.0);
		vec3 deep_red = vec3(0.92, 0.14, 0.02);
		vec3 blaze_orange = vec3(1.0, 0.45, 0.05);
		vec3 solar_gold = vec3(1.0, 0.86, 0.32);
		vec3 fire_col = mix(deep_red, blaze_orange, smoothstep(0.18, 0.56, flow));
		fire_col = mix(fire_col, solar_gold, smoothstep(0.54, 0.88, flow));
		float wing_core = smoothstep(0.08, 0.72, wing);
		base_floor = mix(base_floor, fire_col * 0.45, wing_core * blaze_intensity * 0.72);
		emit += fire_col * wing_core * (1.15 + flow * 1.25) * pulse * blaze_intensity;
	}

	ALBEDO = base_floor;
	ROUGHNESS = mix(0.88, 0.65, blaze_intensity * smoothstep(0.1, 0.6, wing));
	EMISSION = emit;
}
