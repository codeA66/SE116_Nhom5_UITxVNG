shader_type spatial;

uniform sampler2D floor_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wing_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 sweep_color : source_color = vec4(1.0, 0.32, 0.08, 1.0);
uniform float sweep_position = -0.2;
uniform float sweep_gain = 0.0;

void fragment() {
	ALBEDO = texture(floor_texture, UV).rgb;
	ROUGHNESS = 0.88;
	if (sweep_gain > 0.0) {
		// Cùng hệ UV chiếu sàn 38 m với bản nướng cánh.
		float distance_from_center = abs(UV.x - 0.5) * 38.0;
		float span = clamp((distance_from_center - 5.6) / 10.8, 0.0, 1.0);
		float wave = 1.0 - smoothstep(0.025, 0.18, abs(span - sweep_position));
		EMISSION = sweep_color.rgb * texture(wing_mask, UV).r * wave * sweep_gain;
	}
}
