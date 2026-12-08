shader_type spatial;
// Viền tối quanh quái (inverted hull): vẽ lại thân phồng ra, chỉ vẽ mặt sau, màu đặc không nhận sáng.
// Dùng làm material_overlay của model để tách quái khỏi nền cùng độ sáng (quái trắng trên tuyết).
// Đẩy đỉnh trong không gian màn hình theo số pixel cố định: quái chỉ cao vài chục pixel ở camera 38 m,
// đẩy theo mét thì viền mỏng dưới 1 pixel, răng cưa đứt đoạn trông như nhiễu.
render_mode cull_front, unshaded, shadows_disabled, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.1, 0.13, 0.22, 1.0);
// Độ dày viền trên màn hình (pixel), không đổi khi camera xa / gần
uniform float outline_pixels : hint_range(0.0, 8.0, 0.1) = 3.0;
// 0 = đẩy theo pháp tuyến mặt (model low-poly gãy cạnh thì viền hở ở cạnh),
// 1 = đẩy theo hướng từ tâm model ra (viền liền, hơi tròn hơn hình thật)
uniform float smooth_direction : hint_range(0.0, 1.0, 0.05) = 0.5;
// Độ cao tâm model (theo đơn vị mesh) để tính hướng từ tâm ra
uniform float center_height = 0.5;
// Đẩy viền ra sau thân theo độ sâu (âm = xa camera hơn): không có thì mặt sau phồng ra chen lên mặt thân thành chấm lốm đốm
uniform float depth_push : hint_range(-0.05, 0.0, 0.0005) = -0.002;

void vertex() {
	vec3 radial = VERTEX - vec3(0.0, center_height, 0.0);
	vec3 dir = NORMAL;
	if (dot(radial, radial) > 0.000001) {
		dir = normalize(mix(NORMAL, normalize(radial), smooth_direction));
	}
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 view_dir = (MODELVIEW_MATRIX * vec4(dir, 0.0)).xyz;
	vec2 screen_dir = (PROJECTION_MATRIX * vec4(view_dir, 0.0)).xy;
	if (dot(screen_dir, screen_dir) > 0.0) {
		// Nhân clip.w để sau phép chia phối cảnh độ lệch đúng bằng outline_pixels
		clip.xy += normalize(screen_dir) * outline_pixels * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	clip.z += depth_push * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
