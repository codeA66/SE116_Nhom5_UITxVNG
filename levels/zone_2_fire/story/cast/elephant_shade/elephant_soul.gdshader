// Bóng con voi kéo quặng ngày xưa: thân than hồng, viền lửa đỏ cam. Khi lửa lò trói lên người (bound) thì từ chân trở lên hoá
// thành lớp vỏ đen nứt sáng, đúng con voi chiến người chơi gặp ở đấu trường. Màu đỉnh của model giữ lại nếp yên và đai.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

uniform vec4 hot_color : source_color = vec4(1.0, 0.56, 0.26, 1.0);
uniform vec4 flame_color : source_color = vec4(0.95, 0.25, 0.06, 1.0);
uniform vec4 deep_color : source_color = vec4(0.34, 0.045, 0.035, 1.0);
uniform vec4 crust_color : source_color = vec4(0.05, 0.035, 0.04, 1.0);
uniform vec4 crack_color : source_color = vec4(1.0, 0.3, 0.05, 1.0);
uniform float gain = 1.0;
uniform float body_height = 4.4;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float bound : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;

varying vec3 v_world;
varying float v_height;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1,0,0)), u.x), mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), u.x), u.y);
	float b = mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), u.x), mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), u.x), u.y);
	return mix(a, b, u.z);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Trừ gốc node: nhiễu bám theo con voi khi nó đi, chiều cao tính từ bàn chân
	v_world = world - MODEL_MATRIX[3].xyz;
	v_height = v_world.y / body_height;
}

void fragment() {
	float n = mix(vnoise3(v_world * vec3(1.6, 0.9, 1.6) + vec3(phase, -TIME * 0.9, 0.0)), vnoise3(v_world * vec3(4.2, 2.4, 4.2) + vec3(0.0, -TIME * 1.6, phase)), 0.4);
	if (n < fade * 1.05) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float light = 0.5 + 0.6 * clamp(dot(wn, normalize(vec3(0.35, 0.85, 0.4))), 0.0, 1.0);
	float paint = clamp(dot(COLOR.rgb, vec3(0.5, 0.35, 0.15)) * 2.2, 0.0, 1.0);
	float heat = clamp(paint * 0.55 + n * 0.55 - 0.18, 0.0, 1.0);
	vec3 soul = mix(deep_color.rgb, flame_color.rgb, smoothstep(0.08, 0.62, heat));
	soul = mix(soul, hot_color.rgb, smoothstep(0.62, 1.0, heat));
	soul = soul * light * 1.25 + flame_color.rgb * rim * 0.75;
	float still = vnoise3(v_world * 2.3 + phase);
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(still - 0.5));
	vec3 war = crust_color.rgb * (0.6 + light) + crack_color.rgb * (vein * (0.8 + 0.3 * sin(TIME * 2.4 + v_world.y)) + rim * 0.5);
	// Lửa trói bò lên theo chiều cao, mép cháy sáng nhất
	// Mép răng cưa vươn lên thành lưỡi lửa, chạy theo thời gian chứ không phẳng như mực nước
	float lick = vnoise3(vec3(v_world.xz * 3.4, 0.0).xzy + vec3(0.0, v_world.y * 0.9 - TIME * 3.2, phase));
	float front = bound * 1.45 - 0.16 + (n - 0.5) * 0.16 + pow(lick, 2.0) * 0.2 * step(0.001, bound);
	float caught = smoothstep(v_height - 0.02, v_height + 0.02, front);
	float edge = smoothstep(0.16, 0.0, abs(front - v_height)) * step(0.001, bound) * step(bound, 0.999);
	// Vừa bị lửa liếm qua thì vỏ còn đỏ, nguội dần xuống dưới chân
	float ember_glow = smoothstep(0.5, 0.0, front - v_height) * caught * step(0.001, bound) * step(bound, 0.999);
	vec3 col = mix(soul, war, caught) + flame_color.rgb * ember_glow * 0.45 + mix(flame_color.rgb, hot_color.rgb, edge) * edge * 1.35;
	col += flame_color.rgb * smoothstep(0.16, 0.0, n - fade * 1.05) * step(0.001, fade) * 1.5;
	ALBEDO = col * gain;
}
