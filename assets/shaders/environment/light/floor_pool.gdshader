// Vũng sáng ấm dưới chân một vật biết cúi, biết nghiêng: luôn nằm phẳng trên sàn, chỉ lấy vị trí và cỡ của node.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;

uniform vec4 glow_color : source_color = vec4(1.0, 0.66, 0.3, 1.0);
uniform float intensity = 0.55;
// Đường kính (m) khi node cỡ 1
uniform float diameter = 4.6;
uniform float falloff = 1.5;
uniform float breathe = 0.12;
uniform float breathe_speed = 1.4;

void vertex() {
	vec2 flat_offset = (UV - 0.5) * diameter * length(MODEL_MATRIX[0].xyz);
	VERTEX = MODEL_MATRIX[3].xyz + vec3(flat_offset.x, 0.0, flat_offset.y);
}

void fragment() {
	float glow = pow(clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0), falloff);
	ALBEDO = glow_color.rgb * intensity * (1.0 + breathe * sin(TIME * breathe_speed));
	ALPHA = glow;
}
