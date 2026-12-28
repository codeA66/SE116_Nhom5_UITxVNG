// Linh hồn khu Lửa: thân lửa đỏ cam cuộn lên, đồ sắt đen, mắt nóng trắng. Còn bị kẹt (called = 1) thì là than nguội nứt sáng,
// viền cháy âm ỉ nên vẫn đọc được dáng trên sàn tối. Màu đỉnh chọn phần: r = đồ sắt, g = mắt, b = độ liếm của ngọn lửa.
// Cùng bộ instance uniform với MemoryShade nên dùng chung mọi cử động; cánh tay trồi lên từ đất cũng dùng shader này.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
uniform vec4 hot_color : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.27, 0.05, 1.0);
uniform vec4 deep_color : source_color = vec4(0.5, 0.04, 0.03, 1.0);
uniform vec4 coal_color : source_color = vec4(0.075, 0.045, 0.05, 1.0);
uniform vec4 crack_color : source_color = vec4(1.0, 0.24, 0.05, 1.0);
uniform vec4 eye_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform float gain = 1.3;
// Lửa bắt từ độ cao này lan ra hai đầu khi được chia lửa
uniform float heart_y = 0.95;
uniform float drag_length = 0.45;
instance uniform float called : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float drift : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;
varying vec3 v_local;
varying vec4 v_kind;
float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1,0,0)), u.x), mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), u.x), u.y);
	float b = mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), u.x), mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), u.x), u.y);
	return mix(a, b, u.z);
}
void vertex() {
	v_local = VERTEX; v_kind = COLOR;
	float awake = 1.0 - called * 0.8;
	float t = TIME * 4.0 + phase;
	VERTEX.x += sin(t + VERTEX.y * 5.0 + VERTEX.z * 3.0) * 0.09 * COLOR.b * awake;
	VERTEX.z += cos(t * 0.8 + VERTEX.y * 4.0) * 0.07 * COLOR.b * awake;
	VERTEX.y += sin(t * 0.45) * 0.03 + (0.12 * sin(t * 1.7 + VERTEX.x * 9.0) - called * 0.12) * COLOR.b;
	float low = 1.0 - smoothstep(0.0, 0.7, v_local.y);
	VERTEX.z -= drift * drag_length * low * low;
}
void fragment() {
	float n = mix(vnoise3(v_local * vec3(5.0, 2.6, 5.0) + vec3(phase, -TIME * 2.1, 0.0)), vnoise3(v_local * vec3(11.0, 6.0, 11.0) + vec3(0.0, -TIME * 3.4, phase)), 0.35);
	if (n < fade * 1.05) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.7);
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float light = 0.62 + 0.5 * clamp(dot(wn, normalize(vec3(0.3, 0.8, 0.5))), 0.0, 1.0);
	float heat = clamp(n * 1.2 + (1.0 - v_local.y / 1.9) * 0.35 - 0.3 - v_kind.b * 0.25, 0.0, 1.0);
	vec3 fire = mix(deep_color.rgb, flame_color.rgb, smoothstep(0.05, 0.42, heat));
	fire = mix(fire, hot_color.rgb, smoothstep(0.55, 0.95, heat));
	fire = mix(fire * light * 1.15, flame_color.rgb * 1.3, rim * 0.7);
	float still = vnoise3(v_local * vec3(7.0, 5.0, 7.0) + phase);
	float vein = 1.0 - smoothstep(0.0, 0.07, abs(still - 0.5));
	vec3 coal = coal_color.rgb * light + crack_color.rgb * (vein * (0.65 + 0.35 * sin(TIME * 2.2 + phase + v_local.y * 3.0)) + rim * 0.8);
	float spread = abs(v_local.y - heart_y) + (n - 0.5) * 0.3;
	float caught = smoothstep(spread - 0.08, spread + 0.02, (1.0 - called) * 1.5 - 0.12);
	vec3 col = mix(coal, fire, caught) * gain;
	// Do nghe bang sat, da: luon toi, chi hat anh lua o vien
	vec3 iron = coal_color.rgb * 1.5 * light + mix(crack_color.rgb * 0.45, flame_color.rgb, caught) * rim * 0.75;
	col = mix(col, iron, step(0.5, v_kind.r));
	col = mix(col, mix(eye_color.rgb * 1.3, crack_color.rgb * 1.6, called), step(0.5, v_kind.g));
	col += flame_color.rgb * smoothstep(0.16, 0.0, n - fade * 1.05) * step(0.001, fade) * 1.5;
	ALBEDO = col;
}
