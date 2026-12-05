shader_type canvas_item;

float patch(vec2 uv, vec2 center, vec2 radius) {
	vec2 p = (uv - center) / radius;
	return 1.0 - smoothstep(0.15, 1.0, dot(p, p));
}

void fragment() {
	vec2 uv = UV;
	vec2 sample_uv = uv;
	// Giữ biến dạng sát ngọn lửa để viền kiến trúc đứng yên.
	float flame = patch(uv, vec2(0.779, 0.620), vec2(0.058, 0.092));
	sample_uv.x += flame * 0.004 * sin(uv.y * 88.0 + TIME * 8.0);
	sample_uv.y += flame * 0.010 * sin(uv.x * 48.0 + TIME * 7.0);
	float glow = flame * (0.055 + 0.035 * sin(TIME * 8.2) + 0.02 * sin(TIME * 13.8));
	vec3 art = texture(TEXTURE, sample_uv).rgb;
	art += glow * vec3(1.0, 0.48, 0.13);
	COLOR = vec4(art, COLOR.a);
}
