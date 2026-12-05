shader_type canvas_item;
// Tranh Đền "sống": máy quay trôi chậm, đảo nhỏ bồng bềnh, quả cầu thiên văn toả sáng nhịp thở, mây trôi hai lớp.
uniform float drift_period = 14.0;
uniform vec2 drift_amount = vec2(0.008, 0.004);
uniform float zoom_amount = 0.016;
uniform vec2 glow_center = vec2(0.615, 0.35);
uniform vec2 glow_radius = vec2(0.065, 0.12);
uniform vec3 glow_color : source_color = vec3(0.95, 0.86, 0.55);
uniform float glow_strength = 0.10;
// Ba đảo bay bên trái: tâm và bán kính vùng nhấp nhô (theo UV của tranh)
uniform vec2 island_a = vec2(0.195, 0.20);
uniform vec2 island_b = vec2(0.31, 0.25);
uniform vec2 island_c = vec2(0.237, 0.33);
uniform vec2 island_radius = vec2(0.075, 0.11);
uniform float island_bob = 0.006;
uniform vec3 cloud_color : source_color = vec3(0.93, 0.91, 0.86);
uniform float cloud_speed = 0.016;
uniform float cloud_strength = 0.22;

float patch(vec2 uv, vec2 center, vec2 radius) {
	vec2 p = (uv - center) / radius;
	return 1.0 - smoothstep(0.15, 1.0, dot(p, p));
}

// Dải mây mềm: không cần texture nhiễu, chỉ cộng vài sóng sin để rẻ trên web.
float cloud_band(vec2 uv, float offset, float height, float width) {
	float x = uv.x + offset;
	float crest = height + 0.025 * sin(x * 9.0) + 0.015 * sin(x * 23.0 + 1.7);
	return smoothstep(width, 0.0, abs(uv.y - crest));
}

void fragment() {
	float t = TIME * 6.2831853 / drift_period;
	// Phóng nhẹ vào tâm nên mép ảnh không lộ khi trôi.
	float zoom = 1.0 - zoom_amount * (1.0 + 0.5 * sin(t * 0.5));
	vec2 sample_uv = (UV - 0.5) * zoom + 0.5 + drift_amount * vec2(sin(t), cos(t * 0.7));
	// Mỗi đảo nhấp nhô lệch pha nhau; lấy mẫu dịch xuống = hình đảo dịch lên
	sample_uv.y -= island_bob * patch(UV, island_a, island_radius) * sin(TIME * 1.1);
	sample_uv.y -= island_bob * patch(UV, island_b, island_radius) * sin(TIME * 1.1 + 2.1);
	sample_uv.y -= island_bob * patch(UV, island_c, island_radius) * sin(TIME * 1.1 + 4.2);
	vec3 art = texture(TEXTURE, sample_uv).rgb;
	float glow = patch(UV, glow_center, glow_radius) * glow_strength * (0.6 + 0.4 * sin(TIME * 1.6));
	art += glow * glow_color;
	float near = cloud_band(UV, TIME * cloud_speed, 0.93, 0.09);
	float far = cloud_band(UV, -TIME * cloud_speed * 0.6, 0.30, 0.05);
	art = mix(art, cloud_color, clamp(near * cloud_strength + far * cloud_strength * 0.45, 0.0, 1.0));
	COLOR = vec4(art, COLOR.a);
}
