// Vũng mực loang trên sàn chỗ quái sắp hiện: mép răng cưa theo nhiễu, vài giọt bắn quanh, mép hơi ánh tím.
// Mặt phẳng 1x1, script phóng theo bán kính. Unshaded + trong suốt, không ghi depth để không che bóng đổ.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 ink_color : source_color = vec4(0.03, 0.03, 0.05, 1.0);
// Viền sáng để vũng đọc được cả trên sàn tối
uniform vec4 rim_color : source_color = vec4(0.62, 0.5, 0.92, 1.0);
uniform float rim_width : hint_range(0.01, 0.4) = 0.09;
// 0 = chưa loang, 1 = loang hết cỡ
uniform float spread : hint_range(0.0, 1.0) = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// Mỗi lượt một hình vũng khác nhau
uniform float seed = 0.0;
uniform float edge_noise : hint_range(0.0, 0.6) = 0.24;
uniform float splatter : hint_range(0.0, 1.0) = 0.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1) * 0.3 + vnoise(p * 4.3) * 0.15;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// Mép vũng: bán kính gợn theo góc (lấy nhiễu trên vòng tròn để không có vết nối ở góc ±PI)
	vec2 ring = vec2(cos(ang), sin(ang)) * 1.7 + seed;
	float edge = spread * (0.66 - edge_noise * 0.5 + edge_noise * fbm(ring + TIME * 0.15));
	float blob = 1.0 - smoothstep(edge - 0.03, edge, r);
	// Giọt mực bắn ra quanh vũng, chỉ trong vành ngoài
	float dots = smoothstep(0.78 - splatter * 0.2, 0.82 - splatter * 0.2, vnoise(p * 9.0 + seed * 3.0));
	dots *= step(edge, r) * (1.0 - smoothstep(spread * 0.85, spread * 0.98, r));
	float a = max(blob, dots) * opacity * (1.0 - smoothstep(0.95, 1.0, r));
	if (a <= 0.001) {
		discard;
	}
	float rim = smoothstep(edge - rim_width, edge - rim_width * 0.25, r) * blob;
	ALBEDO = mix(ink_color.rgb, rim_color.rgb, rim);
	ALPHA = a * mix(ink_color.a, 1.0, rim);
}
