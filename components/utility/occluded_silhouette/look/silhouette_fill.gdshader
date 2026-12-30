shader_type spatial;
// Lượt 2: chỉ vẽ ở chỗ có vật khác đứng trước nhân vật (depth đảo) và chưa có dấu stencil. Một màu phẳng, không viền:
// ở camera 38 m nhân vật chỉ cao vài chục pixel, thêm chi tiết bên trong thì thành rối mắt
render_mode unshaded, depth_draw_never, depth_test_inverted, cull_disabled, shadows_disabled, fog_disabled;
// Vừa đọc vừa ghi: mỗi pixel chỉ tô một lần, nhiều mảnh thân chồng nhau không bị đậm chỗ này nhạt chỗ kia
stencil_mode read, write, compare_not_equal, 1;

uniform vec4 tint : source_color = vec4(0.95, 0.42, 0.12, 0.82);
// Vật che phải đứng trước nhân vật ít nhất bấy nhiêu mét mới hiện bóng: cỏ, bậc thềm sát chân thì bỏ qua
uniform float min_gap : hint_range(0.0, 3.0, 0.05) = 0.6;

void vertex() {
	// Kéo dọc theo tia nhìn nên vị trí trên màn hình không đổi, chỉ đổi độ sâu đem so
	vec3 view_position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_position *= 1.0 - min_gap / max(length(view_position), 0.01);
	POSITION = PROJECTION_MATRIX * vec4(view_position, 1.0);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
