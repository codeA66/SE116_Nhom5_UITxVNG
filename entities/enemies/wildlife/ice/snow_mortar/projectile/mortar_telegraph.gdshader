shader_type spatial;
// Vòng báo trước chỗ cầu tuyết rơi: viền sáng + lõi đầy dần theo progress (0 lúc bắn -> 1 lúc chạm đất)
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 ring_color : source_color = vec4(1.0, 0.32, 0.22, 1.0);
uniform vec4 fill_color : source_color = vec4(1.0, 0.45, 0.25, 0.4);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float ring_width : hint_range(0.01, 0.5) = 0.12;

void fragment() {
	// PlaneMesh 2x2 m: UV 0..1 -> bán kính 0..1
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) {
		discard;
	}
	float ring = smoothstep(1.0 - ring_width, 1.0 - ring_width * 0.5, r);
	float fill = step(r, progress) * fill_color.a;
	vec4 col = mix(vec4(fill_color.rgb, fill), ring_color, ring);
	ALBEDO = col.rgb;
	ALPHA = max(col.a * (0.6 + 0.4 * ring), fill);
}
