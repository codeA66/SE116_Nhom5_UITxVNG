shader_type spatial;
render_mode world_vertex_coords;
// Shader gạch đá tường pháo đài phủ tuyết theo world-space cho Map Băng (GL Compatibility).

uniform vec4 wall_color : source_color = vec4(0.18, 0.24, 0.31, 1.0);
uniform vec4 wall_alt_color : source_color = vec4(0.145, 0.195, 0.26, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.10, 0.14, 0.19, 1.0);
uniform vec4 snow_top_color : source_color = vec4(0.58, 0.70, 0.80, 1.0);
uniform vec2 brick_size = vec2(1.4, 0.75);
uniform float mortar_width : hint_range(0.01, 0.12, 0.005) = 0.045;
uniform float roughness_base : hint_range(0.2, 1.0, 0.02) = 0.92;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = VERTEX;
	world_nrm = NORMAL;
}

void fragment() {
	// Chọn trục ngang theo hướng mặt tường (X hoặc Z) để gạch không bị giãn
	float horiz = abs(world_nrm.x) > 0.5 ? world_pos.z : world_pos.x;
	float vert = world_pos.y;

	float row = floor(vert / brick_size.y);
	float staggered_x = horiz + mod(row, 2.0) * brick_size.x * 0.5;
	vec2 cell = vec2(floor(staggered_x / brick_size.x), row);
	vec2 uv = vec2(fract(staggered_x / brick_size.x), fract(vert / brick_size.y));

	float ex = min(uv.x, 1.0 - uv.x);
	float ey = min(uv.y, 1.0 - uv.y);
	float aax = max(fwidth(ex), 0.003);
	float aay = max(fwidth(ey), 0.003);
	float bx = smoothstep(mortar_width * 0.65 - aax, mortar_width * 0.65 + aax, ex);
	float by = smoothstep(mortar_width - aay, mortar_width + aay, ey);
	float brick_mask = bx * by;

	float h = hash21(cell);
	vec3 brick_col = mix(wall_alt_color.rgb, wall_color.rgb, step(0.45, h));
	brick_col *= (0.92 + 0.16 * hash21(cell + vec2(7.7, 3.3)));

	// Hiệu ứng ẩm/tối nhẹ sát chân tường theo chiều cao mod tầng
	float base_shade = 0.85 + 0.15 * smoothstep(0.0, 1.6, mod(max(vert, 0.0), 2.0));
	vec3 wall_surface = mix(mortar_color.rgb, brick_col, brick_mask) * base_shade;

	// Mũ tuyết sáng trên mặt đỉnh tường (world_nrm.y > 0.55)
	float top_nrm = smoothstep(0.50, 0.72, world_nrm.y);
	float snow_var = noise2(world_pos.xz * 0.6) * 0.12;
	vec3 top_snow = snow_top_color.rgb * (0.94 + snow_var);

	ALBEDO = mix(wall_surface, top_snow, top_nrm);
	ROUGHNESS = roughness_base;
	SPECULAR = 0.06;
}
