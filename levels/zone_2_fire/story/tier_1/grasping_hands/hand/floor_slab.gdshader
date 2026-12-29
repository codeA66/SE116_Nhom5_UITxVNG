// Mảng sàn bị đội lên quanh bàn tay: đá sẫm như sàn khu Lửa, cạnh quay vào hố nóng đỏ (màu lục của đỉnh = độ nóng).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled;

uniform vec4 stone_color : source_color = vec4(0.16, 0.05, 0.055, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.27, 0.05, 1.0);
instance uniform float glow : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	ALBEDO = stone_color.rgb;
	EMISSION = stone_color.rgb * 0.25 + hot_color.rgb * COLOR.g * COLOR.g * glow * 0.9;
}
