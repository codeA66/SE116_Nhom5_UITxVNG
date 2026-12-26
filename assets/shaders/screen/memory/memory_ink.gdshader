// Mực nuốt cảnh rồi tan ra: loang từ chân cáo tới khi kín màn hình (cover), sau đó rách từ giữa ra ngoài (reveal).
// Tấm phủ nằm trong thế giới 3D chứ không phải lớp UI: đọc độ sâu để chừa đúng con cáo, cáo luôn đứng giữa biển mực.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

// Vị trí chân cáo trong thế giới và trên màn hình (0..1)
uniform vec3 focus_world = vec3(0.0);
uniform vec2 focus_uv = vec2(0.5);
uniform float aspect = 1.7778;
// Bán kính mực đã phủ / đã rách, tính theo chiều cao màn hình
uniform float cover_radius = 0.0;
uniform float reveal_radius = 0.0;
// Mặt sàn nhìn nghiêng nên vòng mực dẹt theo chiều dọc
uniform float floor_squash : hint_range(0.3, 1.0) = 0.77;
uniform vec4 ink_color : source_color = vec4(0.03, 0.034, 0.055, 1.0);
uniform vec4 wash_color : source_color = vec4(0.17, 0.22, 0.33, 1.0);
// Viền sáng ở mép rách: ấm khi vào quá khứ, lạnh khi về hiện tại
uniform vec4 edge_color : source_color = vec4(1.0, 0.62, 0.28, 1.0);
uniform float edge_glow : hint_range(0.0, 4.0) = 1.0;
uniform float raggedness : hint_range(0.0, 1.0) = 0.34;
// Trụ giữ lại quanh cáo (m)
uniform float keep_radius = 0.95;
uniform float keep_height = 2.3;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

bool is_focus(vec2 uv, mat4 inv_proj, mat4 inv_view) {
	float raw = texture(depth_texture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	vec3 to_focus = (inv_view * vec4(view.xyz / view.w, 1.0)).xyz - focus_world;
	return length(to_focus.xz) < keep_radius && to_focus.y > 0.06 && to_focus.y < keep_height;
}

// Khoảng cách tới tâm, mép bị xé bởi mảng loang lớn và vệt cọ toả ra từ tâm
float ragged_distance(vec2 p, float seed) {
	float r = length(p);
	float angle = atan(p.y, p.x) / TAU;
	float blot = texture(noise_tex, p * 0.42 + seed).b - 0.5;
	float fine = texture(noise_tex, p * 1.35 - seed).r - 0.5;
	float bristle = texture(noise_tex, vec2(angle * 3.0 + seed, r * 0.16)).r - 0.5;
	return r + (blot * 0.9 + fine * 0.35 + bristle * 0.5 * smoothstep(0.0, 0.35, r)) * raggedness;
}

void fragment() {
	vec2 p = (SCREEN_UV - focus_uv) * vec2(aspect, 1.0);
	vec2 on_floor = vec2(p.x, p.y / floor_squash);

	float cover_d = ragged_distance(on_floor, 0.13);
	float covered = smoothstep(cover_radius, cover_radius - 0.012, cover_d) * step(0.001, cover_radius);
	// Giọt mực văng trước mép loang
	float cell = texture(noise_tex, on_floor * 2.6 + 0.37).g;
	float ahead = smoothstep(cover_radius + 0.2, cover_radius, cover_d);
	covered = max(covered, smoothstep(0.80, 0.84, cell * (0.62 + ahead * 0.42)) * step(0.02, cover_radius) * step(0.01, ahead));

	float reveal_d = ragged_distance(p, 0.57);
	float torn = smoothstep(reveal_radius - 0.012, reveal_radius, reveal_d);
	torn = mix(1.0, torn, step(0.001, reveal_radius));
	float ink = covered * torn;
	if (ink < 0.004 || is_focus(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)) {
		discard;
	}

	// Lòng mực không phẳng: vệt mực loãng xoáy chậm vào tâm
	float r = length(p);
	float spin = atan(p.y, p.x) / TAU + 0.10 / (r + 0.22) + TIME * 0.02;
	float swirl = texture(noise_tex, vec2(spin * 2.0, r * 0.5 - TIME * 0.05)).b;
	float thread = texture(noise_tex, vec2(spin * 4.0, r * 1.1 - TIME * 0.09)).r;
	float wash = smoothstep(0.3, 0.8, swirl) * 0.55 + smoothstep(0.5, 0.85, thread) * 0.6;
	vec3 color = mix(ink_color.rgb, wash_color.rgb, clamp(wash, 0.0, 1.0));

	// Mép rách bắt sáng của cảnh bên kia; chỉ hiện khi đang rách
	float near_tear = 1.0 - smoothstep(0.0, 0.055, reveal_d - reveal_radius);
	color += edge_color.rgb * near_tear * near_tear * edge_glow * step(0.001, reveal_radius);
	ALBEDO = color;
	ALPHA = ink;
}
