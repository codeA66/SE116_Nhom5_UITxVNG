// Quầng lửa quanh cầu hồn: quad luôn quay về camera, đậm ở giữa, rìa có răng lửa xoay chậm.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.55, 0.15, 1.0, 1.0);
uniform float strength = 0.6;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float teeth = sin(angle * 7.0 + TIME * 5.0) * 0.06 + sin(angle * 11.0 - TIME * 7.0) * 0.04;
	float r = length(p) + teeth;
	ALBEDO = color.rgb;
	ALPHA = pow(clamp(1.0 - r, 0.0, 1.0), 1.6) * strength * color.a;
}
