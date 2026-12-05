shader_type canvas_item;
uniform float frame_origin = 0.0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 local = vec2((UV.x - frame_origin) * 4.0, UV.y);
	vec2 p = (local - vec2(0.24, 0.245)) / vec2(0.21, 0.082);
	float scarf = 1.0 - smoothstep(0.05, 1.0, dot(p, p));
	vec2 sample_uv = UV;
	sample_uv.y += scarf * 0.021 * sin(TIME * 6.0 - local.x * 20.0);
	COLOR = texture(TEXTURE, sample_uv) * tint;
}
