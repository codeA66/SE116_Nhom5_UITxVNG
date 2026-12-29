// Đuôi lửa của mồi lửa đang bay: một dải nối từ ngọn lửa về phía nó vừa đi qua, luôn quay mặt về camera. Một lượt vẽ, chỉ hiện
// trong lúc bay.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 near_color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform vec4 far_color : source_color = vec4(0.9, 0.14, 0.03, 1.0);
uniform float width = 0.42;
// Vệt kéo ngược hướng bay, toạ độ thế giới, dài bao nhiêu thì đuôi dài bấy nhiêu
instance uniform vec3 trail = vec3(0.0, 0.0, 0.0);
instance uniform float amount = 1.0;

void vertex() {
	vec3 head = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 along = mat3(VIEW_MATRIX) * trail;
	vec3 side = normalize(cross(along + vec3(0.0, 1e-4, 0.0), head));
	float down = 0.5 - VERTEX.y;
	vec3 at = head + along * down + side * VERTEX.x * width * amount * (1.0 - down * 0.75);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float down = UV.y;
	float across = abs(UV.x * 2.0 - 1.0);
	float wobble = sin(down * 16.0 - TIME * 22.0) * 0.14 * down;
	float body = smoothstep(1.0, 0.0, across + wobble);
	ALBEDO = mix(near_color.rgb, far_color.rgb, sqrt(down)) * body * body * pow(1.0 - down, 1.5) * 0.85;
}
