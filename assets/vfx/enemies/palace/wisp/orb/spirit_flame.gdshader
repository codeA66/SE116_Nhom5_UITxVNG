// Ngọn lửa hồn low-poly: quả cầu bị kéo thành giọt lửa dọc trục +Z của mesh (+Z = phía đuôi), mặt lửa bập bùng chạy về đuôi.
// Màu chia nấc rõ (lõi sáng, thân, vỏ, viền tối) để đọc được từ camera xa trên cả sàn sáng lẫn sàn tối.
// Vật đục (không trộn alpha): không lỗi thứ tự vẽ với hiệu ứng khác, đuôi lửa rách bằng discard.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 1.0, 1.0);
uniform vec4 body_color : source_color = vec4(0.8, 0.45, 1.0, 1.0);
uniform vec4 shell_color : source_color = vec4(0.5, 0.14, 0.92, 1.0);
uniform vec4 rim_color : source_color = vec4(0.2, 0.03, 0.42, 1.0);
// Bán kính cầu của mesh (m): để tính vị trí dọc đuôi
uniform float radius = 0.3;
// Đuôi dài thêm mấy lần bán kính
uniform float tail = 2.3;
uniform float wobble = 0.16;
uniform float speed = 9.0;

varying float along;
varying vec3 local;

float flame_wave(vec3 p, float t) {
	return sin(p.x * 7.0 + p.z * 5.0 - t) * 0.5 + sin(p.y * 9.0 - p.z * 7.0 - t * 1.37 + 1.7) * 0.3 + sin((p.x + p.y) * 13.0 - p.z * 9.0 - t * 1.9) * 0.2;
}

void vertex() {
	vec3 p = VERTEX / radius;
	along = clamp(p.z, 0.0, 1.0);
	float t = TIME * speed;
	float wave = flame_wave(p, t);
	float pull = along * along;
	p.xy *= 1.0 - 0.62 * pull;
	p.z += pull * tail * (0.85 + 0.25 * sin(t * 0.7));
	// Càng về đuôi càng vẫy mạnh; đầu cầu gần như tròn để hình khớp vùng trúng
	p += NORMAL * wave * wobble * (0.35 + along);
	p.xy += vec2(sin(t * 0.8 - along * 3.0), cos(t * 0.65 - along * 2.6)) * pull * 0.22;
	local = p;
	VERTEX = p * radius;
}

void fragment() {
	float t = TIME * speed;
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float wave = flame_wave(local * vec3(1.0, 1.0, 0.55), t);
	float heat = facing * 1.05 - along * 0.75 + wave * 0.16;
	if (along > 0.55 && wave * 0.5 + 0.5 < (along - 0.55) * 1.5) {
		discard;
	}
	vec3 color = rim_color.rgb;
	color = mix(color, shell_color.rgb, step(0.02, heat));
	color = mix(color, body_color.rgb, step(0.36, heat));
	color = mix(color, core_color.rgb, step(0.74, heat));
	ALBEDO = color;
}
