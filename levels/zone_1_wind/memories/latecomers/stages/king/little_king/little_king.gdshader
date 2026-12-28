shader_type spatial;
// Hồn con khỉ nhỏ: vẫn thấy rõ mặt mũi, chỉ ám màu nắng ấm và viền sáng.
// Vẽ như vật đặc rồi bỏ bớt điểm ảnh (discard) thay vì trong suốt: nhiều mảnh chồng nhau mà trong suốt thì nhìn xuyên thấu
// lộn xộn và chìm vào quầng đèn.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 base : source_color = vec4(0.4, 0.3, 0.2, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.36, 1.0);
uniform float appearance : hint_range(0.0, 1.0) = 0.0;
/// Bao nhiêu phần ngả sang màu nắng
uniform float warmth : hint_range(0.0, 1.0) = 0.16;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float grain(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (appearance < 0.999 && grain(floor(FRAGCOORD.xy)) >= appearance) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	float sky = 0.5 + 0.5 * world_normal.y;
	vec3 body = mix(base.rgb, tint.rgb, warmth) * mix(0.55, 1.35, sky);
	ALBEDO = mix(body, tint.rgb, rim * 0.6);
}
