// Vệt gió của cú lướt: vài sợi mảnh thon nhọn nằm song song hướng lướt, sợi giữa mang màu lưỡi liềm.
// UV.x ngang vệt, UV.y từ chỗ quái (0) về điểm xuất phát (1). fade 0..1: vệt bị ăn dần từ điểm xuất phát.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 wind_color : source_color = vec4(0.93, 0.95, 0.92, 1.0);
uniform vec4 blade_color : source_color = vec4(1.0, 0.5, 0.28, 1.0);
uniform float strength = 0.8;
uniform float fade = 0.0;
uniform float lanes = 7.0;

float lane_hash(float n) {
	return fract(sin(n * 91.7 + 4.3) * 4375.85);
}

void fragment() {
	float x = UV.x * lanes;
	float lane = floor(x);
	float from_center = abs(lane - floor(lanes * 0.5));
	// Sợi càng ra mép càng ngắn và bắt đầu trễ: cả vệt có hình mũi tên chỉ hướng lướt
	float start = from_center * 0.07 + lane_hash(lane) * 0.06;
	float span = mix(0.95, 0.45, lane_hash(lane + 11.0)) - from_center * 0.06;
	float y = (UV.y - start) / span;
	float inside = step(0.0, y) * step(y, 1.0);
	float width = mix(0.36, 0.16, from_center / (lanes * 0.5)) * pow(clamp(1.0 - y, 0.0, 1.0), 0.7) * smoothstep(0.0, 0.12, y);
	float across = abs(fract(x) - 0.5);
	float aa = max(fwidth(x), 0.0005);
	float line = 1.0 - smoothstep(width - aa, width + aa, across);
	float alive = 1.0 - smoothstep(0.0, 0.2, UV.y - (1.0 - fade * 1.2));
	ALBEDO = mix(wind_color.rgb, blade_color.rgb, step(from_center, 0.5));
	ALPHA = line * inside * alive * strength * step(0.001, width);
}
