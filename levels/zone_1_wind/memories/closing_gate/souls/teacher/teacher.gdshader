// Người Mang Đèn trong ký ức: màu lấy từ đỉnh (COLOR), mảng sáng tối phẳng như Foxy, viền ấm của linh hồn, gấu áo tan dần.
// Khác bóng linh hồn thường: rõ mặt, rõ áo, để người chơi nhận ra người trong tranh mở đầu.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.38, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.55, 0.53, 0.68, 1.0);
uniform vec4 called_color : source_color = vec4(0.35, 0.95, 0.88, 1.0);
uniform vec3 light_dir = vec3(-0.35, 0.6, 0.7);
// Chỗ chiếc đèn treo trên tay, toạ độ của thân: phía gần đèn ấm hơn
uniform vec3 lamp_at = vec3(0.62, 0.75, 0.42);
uniform float lamp_reach = 1.5;
uniform float sway = 0.05;
// Áo bay ra sau bao xa khi đang đi và khi đứng giữa bão (m)
uniform float drag_length = 0.18;
uniform float gale_length = 0.95;
instance uniform float called : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float drift : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;
// 0 = trời lặng, 1 = bão thổi thẳng vào mặt
instance uniform float gale : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local;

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
	// UV.x = vải nhẹ tới đâu: 0 đứng yên (đầu, tay), 1 bay hết cỡ (gấu áo)
	float loose = UV.x * UV.x;
	float t = TIME * 1.6 + phase;
	float beat = sin(TIME * 9.0 + VERTEX.y * 5.0 + VERTEX.x * 4.0) * gale;
	VERTEX.x += (sin(t + VERTEX.y * 4.0) * sway + beat * 0.06) * loose;
	VERTEX.z -= (drift * drag_length + gale * (gale_length + beat * 0.12)) * loose;
	VERTEX.y += (drift * 0.05 + gale * (0.34 + beat * 0.08)) * loose;
	VERTEX.y += sin(t * 0.8) * 0.012 * (1.0 - UV.x);
}

void fragment() {
	float n = vnoise3(v_local * vec3(7.0, 4.5, 7.0) + vec3(phase, -TIME * 0.5, 0.0));
	// Gấu áo tan thành khói: còn chân áo là còn thấy đây là ký ức, không phải người đang sống
	float hem = smoothstep(0.78, 1.0, UV.x);
	if (n < max(fade * 1.05, hem * 0.5)) {
		discard;
	}
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz;
	float facing = dot(world_normal, normalize(light_dir));
	float lit = smoothstep(-0.08, 0.06, facing);
	vec3 color = COLOR.rgb * mix(shade_tint.rgb, vec3(1.0), lit);
	float near_lamp = 1.0 - smoothstep(0.15, lamp_reach, distance(v_local, lamp_at));
	color += COLOR.rgb * glow_color.rgb * near_lamp * 0.4;
	float rim = pow(1.0 - clamp(dot(normal, VIEW), 0.0, 1.0), 2.6);
	color += glow_color.rgb * rim * 0.42 * (0.35 + 0.65 * lit);
	color = mix(color, called_color.rgb * (0.08 + rim * 0.6), called);
	color += glow_color.rgb * smoothstep(0.14, 0.0, n - fade * 1.05) * step(0.001, fade);
	ALBEDO = color;
}
