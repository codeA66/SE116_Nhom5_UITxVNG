shader_type spatial;
render_mode world_vertex_coords;
// Shader lát đá pháo đài đồng nhất theo lưới world-space cho Map Băng (GL Compatibility).

uniform vec4 stone_color : source_color = vec4(0.22, 0.28, 0.35, 1.0);
uniform vec4 stone_alt_color : source_color = vec4(0.20, 0.26, 0.33, 1.0);
uniform vec4 grout_color : source_color = vec4(0.12, 0.16, 0.22, 1.0);
uniform vec4 frost_color : source_color = vec4(0.26, 0.33, 0.41, 1.0);
uniform float tile_size : hint_range(0.5, 8.0, 0.1) = 2.0;
uniform float grout_width : hint_range(0.005, 0.08, 0.002) = 0.022;
uniform float frost_amount : hint_range(0.0, 1.0, 0.02) = 0.06;
uniform float roughness_base : hint_range(0.2, 1.0, 0.02) = 0.85;
uniform float frost_roughness : hint_range(0.2, 1.0, 0.02) = 0.90;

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
	vec2 p = world_pos.xz;
	// Lưới ô gạch vuông đều theo world-space để khớp hoàn toàn giữa sàn chính, lối đi và cầu
	vec2 cell = floor(p / tile_size);
	vec2 uv = fract(p / tile_size);

	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float aa = max(fwidth(edge), 0.002);
	float tile_mask = smoothstep(grout_width - aa, grout_width + aa, edge);

	float h = hash21(cell);
	vec3 tile_col = mix(stone_alt_color.rgb, stone_color.rgb, step(0.5, h));
	// Biến thiên rất nhẹ (±3%) để bề mặt đồng đều, sạch mắt
	tile_col *= (0.97 + 0.06 * hash21(cell + vec2(17.3, 9.1)));

	float macro_frost = noise2(p * 0.14);
	float frost_mask = smoothstep(1.0 - frost_amount - 0.18, 1.0 - frost_amount + 0.18, macro_frost) * frost_amount * 2.5;
	frost_mask = clamp(frost_mask, 0.0, 0.35);

	vec3 top_col = mix(grout_color.rgb, tile_col, tile_mask);
	top_col = mix(top_col, frost_color.rgb, frost_mask * tile_mask);

	float top_facing = smoothstep(0.45, 0.75, world_nrm.y);
	vec3 side_col = mix(grout_color.rgb, stone_alt_color.rgb * 0.78, 0.7);

	ALBEDO = mix(side_col, top_col, top_facing);
	ROUGHNESS = mix(roughness_base, frost_roughness, frost_mask * top_facing);
	SPECULAR = 0.08;
}
