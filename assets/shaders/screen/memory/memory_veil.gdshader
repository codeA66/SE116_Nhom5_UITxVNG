shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Màn mực trong khung cổng cung điện: chỗ người thứ sáu đi vào và mất hút. Che hẳn phía sau nên cổng nhìn là biết không qua được.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 ink_color : source_color = vec4(0.02, 0.026, 0.045, 1.0);
uniform vec4 wash_color : source_color = vec4(0.1, 0.17, 0.27, 1.0);
uniform vec4 rim_color : source_color = vec4(0.2, 0.5, 0.56, 1.0);
uniform float flow_speed = 0.05;
uniform float rim_width : hint_range(0.01, 0.4) = 0.1;

void fragment() {
	// Mực trôi vào giữa cổng: hai lớp lệch nhịp để không thấy lặp
	vec2 from_center = UV - 0.5;
	float drift = TIME * flow_speed;
	float a = texture(noise_tex, UV * vec2(0.5, 0.35) + from_center * 0.3 + vec2(drift, drift * 0.6)).r;
	float b = texture(noise_tex, UV * vec2(0.8, 0.5) + vec2(-drift * 0.7, drift)).r;
	float wash = smoothstep(0.35, 0.8, a * 0.6 + b * 0.4);
	float edge = min(min(UV.x, 1.0 - UV.x), 1.0 - UV.y);
	float rim = (1.0 - smoothstep(0.0, rim_width, edge + (a - 0.5) * rim_width)) * 0.7;
	ALBEDO = mix(mix(ink_color.rgb, wash_color.rgb, wash), rim_color.rgb, rim);
}
