shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool splash = false;
uniform bool activation = false;
uniform float golden_lava : hint_range(0.0, 1.0) = 0.0;
uniform float bend = 0.0;
uniform float fade = 1.0;

void vertex() {
	if (!splash) {
		// Dải đuôi đi theo phần vừa bay qua của quỹ đạo, luôn thấy từ góc camera.
		vec3 across = cross(vec3(0.0, 0.0, 1.0), transpose(mat3(MODEL_MATRIX)) * INV_VIEW_MATRIX[2].xyz);
		vec3 side = dot(across, across) > 0.00001 ? normalize(across) : vec3(1.0, 0.0, 0.0);
		float along = UV.x;
		VERTEX = vec3(0.0, -bend * along * along, -along);
		VERTEX += side * (UV.y - 0.5) * (1.0 - along * 0.83);
	}
}

void fragment() {
	vec3 orange = mix(vec3(1.0, 0.22, 0.015), vec3(0.96, 0.24, 0.012), golden_lava);
	vec3 gold = mix(vec3(1.0, 0.72, 0.09), vec3(1.0, 0.56, 0.03), golden_lava);
	vec3 core = mix(vec3(1.0, 0.97, 0.53), vec3(1.0, 0.86, 0.20), golden_lava);
	if (splash) {
		float angle = UV.x * 6.283185;
		float scallop = 0.5 + 0.5 * sin(angle * 7.0 + sin(angle * 3.0) * 0.87);
		float skin = smoothstep(0.02, 0.23, UV.y) * (1.0 - smoothstep(0.71, 1.0, UV.y));
		float crest = 1.0 - smoothstep(0.07, 0.30, abs(UV.y - 0.51));
		if (activation) {
			vec3 act_base = mix(vec3(0.59, 0.012, 0.025), vec3(0.84, 0.15, 0.01), golden_lava);
			vec3 act_top = mix(vec3(1.0, 0.073, 0.033), vec3(1.0, 0.68, 0.06), golden_lava);
			ALBEDO = mix(act_base, act_top, crest);
			ALPHA = fade * skin * (mix(0.28, 0.52, golden_lava) + mix(0.34, 0.44, golden_lava) * crest) * (0.67 + 0.33 * scallop);
		} else {
			float edge = crest * (0.62 + 0.38 * scallop);
			vec3 imp_base = mix(vec3(0.65, 0.026, 0.014), orange, golden_lava);
			vec3 imp_top = mix(vec3(1.0, 0.29, 0.04), gold, golden_lava);
			ALBEDO = mix(imp_base, imp_top, edge);
			ALPHA = fade * skin * (0.72 + 0.28 * crest);
		}
	} else {
		float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
		float taper = pow(1.0 - smoothstep(0.05, 1.0, UV.x), mix(1.0, 0.68, golden_lava));
		float magma_ripple = 0.88 + 0.12 * sin(UV.x * 26.0 - TIME * 18.0);
		vec3 col = mix(orange, mix(gold, core, taper * 0.65), smoothstep(0.18, 0.76, edge) * taper);
		ALBEDO = col * mix(1.0, magma_ripple, golden_lava);
		ALPHA = pow(edge, mix(2.0, 1.45, golden_lava)) * taper * mix(1.0, 0.96, golden_lava);
	}
}
