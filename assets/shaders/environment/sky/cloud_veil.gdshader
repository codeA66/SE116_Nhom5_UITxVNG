// Lớp sương mây mỏng bán trong suốt trôi ngang, cắt qua thân thành cổ tạo chiều sâu mập mờ huyền ảo.
// Không ghi depth, không bóng, chỉ 2 tầng noise siêu nhẹ cho WebGL2 & Mobile.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 mist_color : source_color = vec3(0.80, 0.90, 0.93);
uniform vec3 highlight_color : source_color = vec3(0.96, 0.97, 0.94);
uniform vec2 wind_direction = vec2(0.55, -1.0);
uniform float drift_speed : hint_range(0.0, 10.0) = 2.05;
uniform float cloud_scale : hint_range(2.0, 120.0) = 14.5;
uniform float stretch : hint_range(1.0, 6.0) = 2.35;
uniform float veil_opacity : hint_range(0.0, 0.85) = 0.28;
uniform float coverage_min : hint_range(0.0, 0.9) = 0.46;
uniform float coverage_max : hint_range(0.1, 1.0) = 0.88;

varying vec2 world_xz;

float hash2(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 dir = length(wind_direction) > 0.0001 ? normalize(wind_direction) : vec2(0.0, -1.0);
	vec2 side = vec2(-dir.y, dir.x);
	float safe_scale = max(cloud_scale, 0.5);
	vec2 p = vec2(dot(world_xz, side), dot(world_xz, dir) / stretch) / safe_scale;
	vec2 flow = vec2(0.0, TIME * drift_speed / (safe_scale * stretch));

	float n1 = value_noise(p - flow);
	float n2 = value_noise(p * 2.15 - flow * 1.45 + vec2(4.7, -2.3));
	float d = n1 * 0.68 + n2 * 0.32;
	float mask = smoothstep(coverage_min, max(coverage_max, coverage_min + 0.05), d);

	ALBEDO = mix(mist_color, highlight_color, smoothstep(0.45, 0.92, mask));
	ALPHA = mask * veil_opacity;
}
