shader_type canvas_item;
uniform float angle = 0.0;

vec2 rotate_spokes(vec2 uv, vec2 center, vec2 ratio) {
	vec2 p = (uv - center) * ratio;
	if (dot(p, p) > 0.078 * 0.078) {
		return uv;
	}
	float c = cos(angle);
	float s = sin(angle);
	return center + vec2(c * p.x + s * p.y, -s * p.x + c * p.y) / ratio;
}

void fragment() {
	vec2 ratio = vec2(TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x, 1.0);
	vec2 uv = rotate_spokes(UV, vec2(0.37, 0.873), ratio);
	uv = rotate_spokes(uv, vec2(0.73, 0.873), ratio);
	COLOR = texture(TEXTURE, uv) * vec4(1.0, 1.0, 1.0, COLOR.a / max(texture(TEXTURE, UV).a, 0.001));
}
