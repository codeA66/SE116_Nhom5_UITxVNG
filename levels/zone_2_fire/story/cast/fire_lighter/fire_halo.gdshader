// Lửa bao quanh linh hồn khu Lửa: một tấm quay về camera, các lưỡi lửa cuộn lên quanh dáng người. Dưới lớp lửa là một viền tối
// mềm, tách linh hồn khỏi dung nham và sàn đỏ phía sau (cùng tông nên nếu chỉ cộng sáng thì bị chìm).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 flame_color : source_color = vec4(1.0, 0.3, 0.05, 1.0);
uniform vec4 tip_color : source_color = vec4(0.62, 0.05, 0.03, 1.0);
uniform vec4 shade_color : source_color = vec4(0.04, 0.0, 0.01, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 0.9;
uniform float shade_strength : hint_range(0.0, 1.0) = 0.55;
instance uniform float called : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), u.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	float n = vnoise2(vec2(p.x * 7.0 + phase, p.y * 2.6 - TIME * 2.6)) * 0.6 + vnoise2(vec2(p.x * 13.0, p.y * 5.5 - TIME * 4.4 + phase)) * 0.4;
	// Dáng giọt lửa: phình ngang hông, thuôn lên trên đầu
	float up = clamp((p.y + 0.5) / 1.35, 0.0, 1.0);
	float base = sqrt(clamp((p.y + 0.56) * 3.2, 0.0, 1.0));
	float lean = sin(TIME * 2.6 + phase + p.y * 3.0) * 0.07 * up;
	float edge = mix(0.4, 0.02, pow(up, 0.9)) * base + (n - 0.5) * mix(0.1, 0.6, up) - abs(p.x - lean);
	float tongue = smoothstep(0.0, 0.06, edge) * smoothstep(0.92, 0.62, p.y) * step(-0.56, p.y);
	float glow = pow(max(1.0 - length(p * vec2(1.15, 1.0)), 0.0), 2.0);
	float lit = (1.0 - called) * (1.0 - fade);
	float flame = tongue * lit * mix(1.0, 0.55, up);
	float shade = smoothstep(0.95, 0.35, length(p * vec2(1.35, 1.0))) * shade_strength * (1.0 - fade);
	vec3 fire = mix(flame_color.rgb, tip_color.rgb, clamp(up * 1.1 - n * 0.35, 0.0, 1.0)) * strength;
	vec3 ember = flame_color.rgb * glow * mix(0.16, 0.3, lit) * (1.0 - fade);
	ALBEDO = shade_color.rgb * shade * (1.0 - flame) + fire * flame + ember;
	ALPHA = max(shade, flame * 0.8);
}
