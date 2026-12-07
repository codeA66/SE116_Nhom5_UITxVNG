shader_type spatial;
render_mode world_vertex_coords;
// Shader vách đá núi phân tầng sắc cạnh phủ tuyết đỉnh theo world-space (GL Compatibility).

uniform vec4 rock_color : source_color = vec4(0.16, 0.21, 0.28, 1.0);
uniform vec4 rock_alt_color : source_color = vec4(0.125, 0.17, 0.23, 1.0);
uniform vec4 crevice_color : source_color = vec4(0.085, 0.115, 0.16, 1.0);
uniform vec4 snow_top_color : source_color = vec4(0.30, 0.38, 0.48, 1.0);
uniform float strata_scale : hint_range(0.2, 3.0, 0.05) = 0.85;
uniform float roughness_base : hint_range(0.2, 1.0, 0.02) = 0.93;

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
	float horiz = abs(world_nrm.x) > 0.5 ? world_pos.z : world_pos.x;
	float vert = world_pos.y;

	// Lớp đá núi phân tầng hơi nghiêng và gãy khúc tự nhiên (không lưới gạch vuông)
	float crag_warp = (noise2(vec2(horiz * 0.22, vert * 0.25)) - 0.5) * 1.35;
	float strata_coord = (vert + horiz * 0.14 + crag_warp) * strata_scale;
	float strata = noise2(vec2(horiz * 0.16, strata_coord * 1.8));
	float fracture = noise2(vec2(horiz * 0.55 + vert * 0.2, vert * 0.42));

	vec3 cliff_col = mix(rock_alt_color.rgb, rock_color.rgb, smoothstep(0.32, 0.68, strata));
	float seam = smoothstep(0.22, 0.42, fracture * 0.6 + strata * 0.4);
	cliff_col = mix(crevice_color.rgb, cliff_col, seam);

	// Tối nhẹ sát chân vách đá để tách khối rõ từ camera cao
	float base_shade = 0.84 + 0.16 * smoothstep(0.0, 1.8, mod(max(vert, 0.0), 3.0));
	cliff_col *= base_shade;

	// Mũ tuyết trên đỉnh vách đá (world_nrm.y > 0.55)
	float top_nrm = smoothstep(0.50, 0.72, world_nrm.y);
	float snow_var = (noise2(world_pos.xz * 0.45) - 0.5) * 0.10;
	vec3 top_snow = snow_top_color.rgb * (1.0 + snow_var);

	ALBEDO = mix(cliff_col, top_snow, top_nrm);
	ROUGHNESS = mix(roughness_base, 0.89, top_nrm);
	SPECULAR = 0.06;
}
