shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Vòng cứu bạn: viền mảnh cho biết đứng ở đâu, dải dày chạy vòng theo tiến độ. Không ai cứu thì viền nhịp gọi.

uniform vec3 color : source_color = vec3(1.0, 0.62, 0.28);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float calling : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float soft = fwidth(r) * 1.2;
	float angle = fract(atan(p.x, -p.y) / TAU + 1.0);
	float pulse = mix(1.0, 0.55 + 0.45 * sin(TIME * 6.0), calling);
	float rim = smoothstep(0.93 - soft, 0.93, r) * (1.0 - smoothstep(0.99 - soft, 0.99, r));
	float band = smoothstep(0.74 - soft, 0.74, r) * (1.0 - smoothstep(0.90 - soft, 0.90, r));
	float done = step(angle, fill);
	float disc = (1.0 - smoothstep(0.90 - soft, 0.90, r)) * 0.12;
	ALBEDO = mix(color, vec3(1.0), band * done * 0.35);
	ALPHA = clamp(max(rim * pulse, max(band * mix(0.18, 0.95, done), disc)), 0.0, 1.0);
}
