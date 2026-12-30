shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Mọi hình sáng của mưa tiền dùng chung một shader (chọn bằng shape) để web chỉ phải dịch một chương trình.
// 0 quầng tròn, 1 vòng sóng, 2 chùm tia, 3 vệt đuôi (đầu ở UV.x = 1), 4 cột sáng, 5 quầng mềm của đốm hồn (độ bừng ở COLOR.a)
uniform int shape = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float rays = 9.0;
// Kéo về phía camera (m) dọc tia nhìn: trên màn hình không xê dịch, chỉ khỏi bị sàn cắt ngang thành một đường thẳng
uniform float pull = 0.0;
varying vec4 inst;
// Chừa trống phần giữa bấy nhiêu (0..1): quầng nằm trước đốm hồn, cộng thêm lên lõi trắng thì lõi ngả tím
varying float hollow;

void vertex() {
	inst = COLOR;
	hollow = INSTANCE_CUSTOM.x;
	vec3 view_position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_position *= 1.0 - pull / max(length(view_position), pull + 0.01);
	POSITION = PROJECTION_MATRIX * vec4(view_position, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0;
	float core = 0.0;
	if (shape == 0) {
		float g = clamp(1.0 - r, 0.0, 1.0);
		a = g * g * g; core = smoothstep(0.6, 1.0, g);
	} else if (shape == 1) {
		float edge = 0.95;
		float width = mix(0.22, 0.03, progress);
		a = pow(smoothstep(edge - width, edge, r), 2.0) * (1.0 - smoothstep(edge, edge + 0.025, r));
		a += (1.0 - smoothstep(0.0, edge, r)) * 0.07 * (1.0 - progress);
		core = smoothstep(edge - width * 0.2, edge, r);
		// Chỗ sáng chỗ mờ và rách dần khi loang ra: vòng đều tăm tắp trông như vòng nhựa
		float ang = atan(p.y, p.x);
		float torn = 0.5 + 0.5 * sin(ang * 3.0 + 0.8) * sin(ang * 7.0 - 1.9);
		a *= mix(1.0, smoothstep(progress * 0.75 - 0.1, progress * 0.75 + 0.35, torn), min(progress * 1.6, 1.0));
	} else if (shape == 2) {
		float ang = atan(p.y, p.x);
		// Hai lớp tia lệch số nhịp, tia dài tia ngắn: không đều tăm tắp như hoa giấy
		float reach = 0.62 + 0.38 * sin(ang * 5.0 + 1.3) * sin(ang * 3.0 - 0.4);
		float beams = pow(abs(cos(ang * rays * 0.5 + 0.7)), 60.0) + 0.7 * pow(abs(cos(ang * (rays + 4.0) * 0.5 - 1.1)), 110.0);
		float fall = clamp(1.0 - r / reach, 0.0, 1.0);
		float middle = clamp(1.0 - r, 0.0, 1.0);
		a = beams * fall * smoothstep(0.02, 0.16, r) * 0.8 + pow(middle, 7.0);
		core = pow(middle, 5.0);
	} else if (shape == 3) {
		float across = clamp(1.0 - abs(p.y) / max(UV.x, 0.02), 0.0, 1.0);
		a = across * across * UV.x * UV.x * UV.x; core = pow(across, 4.0) * smoothstep(0.5, 1.0, UV.x);
	} else if (shape == 4) {
		float across = clamp(1.0 - abs(p.x), 0.0, 1.0);
		a = pow(across, 3.0) * smoothstep(0.0, 0.75, UV.y); core = pow(across, 9.0) * UV.y;
	} else {
		// Quầng mềm giống viên ngọc thường, bừng lên theo COLOR.a
		float g = clamp(1.0 - r, 0.0, 1.0);
		a = pow(g, 1.8) * (0.6 + 0.4 * inst.a) * smoothstep(hollow * 0.7, hollow + 0.02, r);
	}
	vec3 hue = tint.rgb * inst.rgb;
	// Chỉ lõi mới trắng: cộng sáng màu nhạt lên sàn xám thì ra hồng phấn
	ALBEDO = mix(hue, vec3(1.0, 0.93, 0.97), clamp(core, 0.0, 1.0) * 0.9);
	ALPHA = clamp(a * strength * tint.a, 0.0, 1.0);
}
