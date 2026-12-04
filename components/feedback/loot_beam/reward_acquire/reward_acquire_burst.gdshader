shader_type canvas_item;
// Vòng sáng màu nhấn nở ra từ giữa màn khi nhận thưởng; progress 0 -> 1, tắt hẳn ở 1.

uniform vec4 accent : source_color = vec4(0.94, 0.73, 0.44, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float ring_width = 0.06;
uniform float glow_strength = 1.4;

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float d = length((UV - vec2(0.5)) * aspect);
	float radius = progress * 0.9;
	float ring = 1.0 - smoothstep(0.0, ring_width, abs(d - radius));
	float core = (1.0 - smoothstep(0.0, 0.35, d)) * (1.0 - progress);
	float fade = 1.0 - progress;
	COLOR = vec4(accent.rgb * glow_strength, (ring * 0.9 + core * 0.55) * fade);
}
