// Linh hồn trong ký ức: áo choàng trong mờ phát sáng ấm, trong mũ tối chỉ còn hai mắt, ngực ôm một đốm lửa, gấu áo tan thành
// khói kéo lê phía sau. Bị gió gọi thì mực bò từ gấu áo lên tới đỉnh mũ, chỉ còn viền lạnh.
// Trôi đi chứ không bước, nên không cần xương; nhún, bay, kéo lê đều tính trong vertex.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.9, 0.62, 1.0);
uniform vec4 body_color : source_color = vec4(0.84, 0.62, 0.36, 1.0);
uniform vec4 deep_color : source_color = vec4(0.2, 0.17, 0.36, 1.0);
uniform vec4 ink_color : source_color = vec4(0.03, 0.04, 0.07, 1.0);
uniform vec4 called_color : source_color = vec4(0.35, 0.95, 0.88, 1.0);
uniform float body_alpha : hint_range(0.0, 1.0) = 0.74;
// Hướng sáng trong thế giới: từ trên và phía camera, để mặt quay về người chơi luôn đọc được
uniform vec3 light_dir = vec3(-0.35, 0.6, 0.7);
uniform float hem_height = 0.62;
uniform float sway = 0.07;
// Khói gấu áo kéo lê bao xa khi đang đi (m)
uniform float drag_length = 0.55;
// 0 = người còn tỉnh, 1 = đã bị gió gọi. Riêng từng bóng nên là instance uniform: mọi bóng dùng chung một material
instance uniform float called : hint_range(0.0, 1.0) = 0.0;
// 0 = nguyên dáng, 1 = tan hết
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float drift : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;

varying float v_height;
varying vec3 v_local;
varying vec3 v_normal;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), u.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), u.x), u.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), u.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), u.x), u.y);
	return mix(a, b, u.z);
}

void vertex() {
	v_local = VERTEX;
	v_height = VERTEX.y;
	v_normal = NORMAL;
	float t = TIME * 1.7 + phase;
	float hem = 1.0 - smoothstep(0.0, hem_height, VERTEX.y);
	VERTEX.x += sin(t + VERTEX.y * 5.0) * sway * hem;
	VERTEX.z += cos(t * 0.8 + VERTEX.x * 4.0) * sway * hem - drift * drag_length * hem * hem;
	VERTEX.y += sin(t * 0.9) * 0.04 + drift * 0.12 * hem;
}

void fragment() {
	// Khói cuộn lên trong áo
	float n = vnoise3(v_local * vec3(6.0, 3.5, 6.0) + vec3(phase, -TIME * 0.8, 0.0));
	if (n < fade * 1.05) {
		discard;
	}
	float facing = clamp(dot((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, normalize(light_dir)), 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.8);
	float up = smoothstep(0.0, 1.0, v_height);
	// Nếp vải dọc thân và dải thắt lưng: nhìn ra áo choàng chứ không phải khối trơn
	float cloth = 1.0 - smoothstep(0.95, 1.15, v_height);
	float fold = 0.5 + 0.5 * cos(atan(v_local.x, v_local.z) * 9.0 + sin(v_height * 4.0) * 0.6);
	facing *= mix(1.0, 0.6 + 0.4 * fold, cloth);
	vec3 awake = mix(deep_color.rgb, body_color.rgb, smoothstep(0.1, 0.95, facing) * mix(0.3, 1.0, up));
	awake = mix(awake, glow_color.rgb, clamp(rim * 0.6 + smoothstep(0.86, 1.0, facing) * 0.18, 0.0, 1.0));
	awake = mix(awake, deep_color.rgb, (1.0 - smoothstep(0.022, 0.034, abs(UV2.y + 0.2))) * 0.7);
	// UV gốc giữa mặt, đơn vị là bán kính mũ; UV2 gốc giữa ngực, đơn vị mét
	float front = smoothstep(0.42, 0.55, v_normal.z);
	float heart = exp(-dot(UV2, UV2) * 26.0) * smoothstep(-0.1, 0.4, v_normal.z);
	heart *= 0.85 + 0.15 * sin(TIME * 3.1 + phase * 2.0);
	awake += glow_color.rgb * heart * 0.55;
	float opening = length(UV * vec2(1.0, 0.88));
	float face = (1.0 - smoothstep(0.7, 0.78, opening)) * front;
	// Viền mũ sáng quanh mặt
	awake += glow_color.rgb * (1.0 - smoothstep(0.06, 0.12, abs(opening - 0.86))) * front * 0.35;
	vec2 eye = vec2(abs(UV.x) - 0.27, UV.y + 0.02) * vec2(1.35, 0.8);
	float eyes = (1.0 - smoothstep(0.13, 0.2, length(eye))) * front;
	awake = mix(awake, deep_color.rgb * 0.45, face);
	vec3 lost = ink_color.rgb + called_color.rgb * (rim * 0.7 + pow(facing, 4.0) * 0.14);
	// Mực bò từ gấu lên đỉnh mũ, mép mực gợn và ánh lạnh
	float front_y = called * 2.3 - 0.2 + (n - 0.5) * 0.35;
	float inked = step(0.001, called) * (1.0 - smoothstep(front_y - 0.05, front_y, v_height));
	float ink_edge = step(0.001, called) * smoothstep(front_y - 0.16, front_y, v_height) * inked;
	vec3 color = mix(awake, lost, inked) + called_color.rgb * ink_edge * 0.6;
	color = mix(color, mix(vec3(1.0, 0.95, 0.8), called_color.rgb, called), eyes);
	color += mix(glow_color.rgb, called_color.rgb, called) * smoothstep(0.14, 0.0, n - fade * 1.05) * step(0.001, fade);
	ALBEDO = color;
	float hem_alpha = smoothstep(0.02, 0.5, v_height + (n - 0.5) * 0.34);
	ALPHA = hem_alpha * mix(mix(body_alpha, 1.0, rim), 0.96, inked);
}
