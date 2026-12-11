shader_type spatial;
// Chỉ báo ngắm cảm ứng vẽ trên mặt đất: vòng tầm + vạch từ chân tới đích + vòng tròn đích.
// Một mặt phẳng phóng theo tầm, toạ độ vẽ là VERTEX.xz (bán kính 1 = mép tầm; mặt phẳng rộng hơn một chút cho vòng
// đích ở mép), nên không phụ thuộc UV của mesh.
// Tắt depth test để không bị nền gồ ghề che mất (giống chỉ báo kỹ năng của game MOBA).
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix;

uniform vec2 target = vec2(0.0);
// Bán kính vòng đích theo tỉ lệ tầm
uniform float target_radius = 0.1;
uniform float line_width = 0.022;
uniform float ring_width = 0.018;
uniform vec4 ring_color : source_color = vec4(0.95, 0.93, 0.88, 0.45);
uniform vec4 fill_color : source_color = vec4(0.95, 0.93, 0.88, 0.07);
uniform vec4 aim_color : source_color = vec4(0.96, 0.66, 0.3, 0.9);
uniform vec4 cancel_color : source_color = vec4(0.86, 0.38, 0.34, 0.9);
uniform float cancel = 0.0;

varying vec2 local;

void vertex() {
	local = VERTEX.xz;
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	float r = length(local);
	float aa = max(fwidth(r), 0.001);
	float inside = 1.0 - smoothstep(1.0 - aa, 1.0, r);
	float ring = 1.0 - smoothstep(ring_width, ring_width + aa, abs(r - (1.0 - ring_width)));
	float line = 1.0 - smoothstep(line_width, line_width + aa, segment_distance(local, vec2(0.0), target));
	float target_distance = length(local - target);
	float disc = 1.0 - smoothstep(target_radius, target_radius + aa, target_distance);
	float disc_edge = 1.0 - smoothstep(ring_width * 1.4, ring_width * 1.4 + aa, abs(target_distance - target_radius));

	vec4 aim = mix(aim_color, cancel_color, cancel);
	vec4 color = vec4(fill_color.rgb, fill_color.a * inside);
	color = mix(color, vec4(ring_color.rgb, ring_color.a), ring * inside);
	color = mix(color, vec4(aim.rgb, aim.a * 0.25), disc);
	color = mix(color, aim, max(line, disc_edge));
	if (color.a < 0.004) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
