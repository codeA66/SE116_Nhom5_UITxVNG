// Cánh chong chóng tự quay theo trục trước (Z) ngay trong vertex: không cần script hay tween.
shader_type spatial;
render_mode cull_back;

uniform float turns_per_second : hint_range(0.0, 5.0) = 0.7;

void vertex() {
	// Lệch pha theo chỗ đứng để các chong chóng không quay đều tăm tắp
	float angle = TIME * TAU * turns_per_second + NODE_POSITION_WORLD.x * 2.1;
	mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	VERTEX.xy = spin * VERTEX.xy;
	NORMAL.xy = spin * NORMAL.xy;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
}
