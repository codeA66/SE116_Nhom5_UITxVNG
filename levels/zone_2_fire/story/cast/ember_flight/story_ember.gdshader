// Mồi lửa của cốt truyện khu Lửa: một tấm quay về camera, giữa là ngọn lửa giọt nước, quanh là quầng ấm. Một lượt vẽ mỗi mồi.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.72, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.56, 0.16, 1.0);
uniform vec4 halo_color : source_color = vec4(1.0, 0.45, 0.13, 1.0);
uniform float halo_strength : hint_range(0.0, 2.0) = 0.5;
uniform float sway = 0.09;
instance uniform float phase = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float t = TIME * 6.0 + phase;
	float flicker = 1.0 + 0.1 * sin(t * 1.3) + 0.06 * sin(t * 2.9);
	// Giọt nước: phình ở dưới, nhọn và lay ở trên
	float up = clamp((p.y + 0.3) / 0.85, 0.0, 1.0);
	vec2 q = p - vec2(sin(t + up * 3.0) * sway * up, 0.0);
	float width = 0.25 * sqrt(clamp((q.y + 0.34) * 5.0, 0.0, 1.0)) * (1.0 - pow(up, 1.35));
	float flame = smoothstep(0.0, 0.05, width - abs(q.x));
	float heart = smoothstep(0.0, 0.09, width * 0.62 - abs(q.x)) * (1.0 - smoothstep(0.35, 0.75, up));
	float halo = pow(max(1.0 - length(p), 0.0), 2.4) * halo_strength * flicker;
	vec3 lit = mix(flame_color.rgb, core_color.rgb, heart) * 1.15;
	ALBEDO = halo_color.rgb * halo * (1.0 - flame) + lit * flame;
	ALPHA = flame;
}
