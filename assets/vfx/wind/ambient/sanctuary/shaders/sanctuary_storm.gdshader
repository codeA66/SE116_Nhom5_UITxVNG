shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D storm_painting : source_color, filter_linear_mipmap, repeat_enable;
uniform float exposure : hint_range(0.0, 2.0) = 0.58;
uniform float drift_amount : hint_range(0.0, 0.055) = 0.024;
uniform float drift_speed_mult : hint_range(0.5, 4.0) = 1.0;
uniform float storm_darken : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 2.5) = 0.0;
uniform vec2 lightning_center = vec2(0.5, 0.35);

varying vec2 v_base_uv;

void vertex() {
	vec2 uv = vec2(fract(UV.x), clamp(UV.y, 0.001, 0.999));
	v_base_uv = uv;
	// Khóa hai cực và đường nối để ảnh mây không bị kéo hở khi nhìn sát mép sân.
	vec2 edge = min(uv, 1.0 - uv);
	float mask = smoothstep(0.025, 0.14, edge.x) * smoothstep(0.025, 0.15, edge.y);
	float flow = (TAU * TIME / 50.0) * drift_speed_mult;
	vec2 broad = vec2(sin(flow + uv.y * 4.5), 0.38 * sin(flow + uv.x * 6.0));
	vec2 fine = vec2(sin(2.0 * flow + uv.y * 13.0), cos(2.0 * flow - uv.x * 10.0));
	vec2 drift = drift_amount * mask * (broad + 0.22 * fine);
	// Tính độ cuộn trên lưới vòm để mỗi điểm ảnh chỉ cần lấy mẫu ảnh mây một lần.
	UV += drift;
}

void fragment() {
	vec3 col = texture(storm_painting, UV).rgb * exposure;
	col = mix(col, col * vec3(0.62, 0.74, 0.86), storm_darken);
	if (lightning_flash > 0.001) {
		float d = length(v_base_uv - lightning_center);
		float flash_mask = exp(-d * d * 26.0) + 0.22 * exp(-d * d * 5.0);
		col += vec3(0.68, 0.90, 1.0) * lightning_flash * flash_mask;
	}
	ALBEDO = col;
}
