shader_type spatial;
// Lượt 1: ghi dấu lên stencil ở chỗ nhân vật đang thấy được, không vẽ màu. Lượt 2 (next_pass) nhờ dấu này mà bỏ qua
// phần thân bị chính tay, đuôi của mình che, chỉ còn phần khuất sau tường
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode write, 1;

// Kéo về phía camera một chút (m) để không thua sai số độ sâu với chính thân nhân vật
uniform float depth_bias : hint_range(0.0, 0.5, 0.005) = 0.03;

void vertex() {
	vec3 view_position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_position *= 1.0 - depth_bias / max(length(view_position), 0.01);
	POSITION = PROJECTION_MATRIX * vec4(view_position, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
