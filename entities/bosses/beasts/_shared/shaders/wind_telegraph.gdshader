shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// 0 = Hình tròn lan tỏa, 1 = Làn lao thẳng, 2 = Quạt cung chém phía trước
uniform int shape_mode = 0;
uniform float fill_progress : hint_range(0.0, 1.0) = 0.0;
uniform float arc_half_rad = 0.9;
uniform vec4 color_core : source_color = vec4(0.14, 0.92, 0.88, 1.0);
uniform vec4 color_rim : source_color = vec4(0.86, 1.0, 0.98, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.85;
uniform float pulse_speed = 6.0;

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float alpha = 0.0;
	float rim = 0.0;
	float fill_mask = 0.0;

	if (shape_mode == 0) {
		float d = length(p);
		if (d > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x);
		// Vành ngoài sắc nét + vòng chỉ đôi bên trong để đọc chính xác bán kính nguy hiểm
		float outer_ring = smoothstep(0.925, 0.965, d) * (1.0 - smoothstep(0.975, 1.0, d));
		float inner_border = smoothstep(0.875, 0.892, d) * (1.0 - smoothstep(0.898, 0.915, d)) * 0.55;
		// Vạch phong ấn xoay nhẹ bên rìa trong cảnh báo
		float ticks = pow(max(sin(ang * 8.0 + TIME * 2.2), 0.0), 6.0) * smoothstep(0.78, 0.87, d) * (1.0 - smoothstep(0.89, 0.94, d));
		float swirl = sin(ang * 6.0 - d * 10.0 + TIME * 4.5) * 0.5 + 0.5;
		rim = clamp(outer_ring + inner_border + ticks * 0.65, 0.0, 1.0);

		float wave_edge = max(fill_progress, 0.02);
		float inner_ring = smoothstep(wave_edge - 0.075, wave_edge - 0.01, d) * (1.0 - smoothstep(wave_edge, wave_edge + 0.025, d));
		float center_ring = smoothstep(0.11, 0.145, d) * (1.0 - smoothstep(0.155, 0.19, d)) * 0.45;
		fill_mask = (1.0 - smoothstep(wave_edge - 0.02, wave_edge + 0.02, d)) * (0.14 + 0.26 * fill_progress + swirl * 0.07);
		alpha = max(rim * 0.98, max(inner_ring * 0.96, max(center_ring, fill_mask)));
	} else if (shape_mode == 1) {
		// Làn thẳng: UV.y chạy từ 0 (gốc boss) -> 1 (mũi làn)
		float edge_x = abs(p.x);
		float border_x = smoothstep(0.86, 0.97, edge_x);
		float border_y = smoothstep(0.94, 0.99, abs(p.y));
		rim = max(border_x, border_y);
		float prog = UV.y;
		float filled = 1.0 - smoothstep(fill_progress - 0.03, fill_progress + 0.02, prog);
		// Mũi tên gió chạy dọc về phía trước báo hướng lao
		float chev = fract(prog * 5.0 - TIME * 2.8 + edge_x * 0.65);
		float chev_band = smoothstep(0.74, 0.86, chev) * (1.0 - smoothstep(0.88, 0.96, chev)) * (1.0 - edge_x * 0.7);
		float front_line = smoothstep(fill_progress - 0.06, fill_progress, prog) * (1.0 - smoothstep(fill_progress, fill_progress + 0.02, prog));
		fill_mask = filled * (0.18 + 0.22 * fill_progress) + chev_band * 0.34;
		alpha = max(rim * 0.92, max(front_line * 0.95, fill_mask));
	} else {
		// Quạt cung chém phía trước: gốc ở tâm (0, -0.85), tỏa về +Y
		vec2 origin = vec2(0.0, -0.92);
		vec2 rel = p - origin;
		float dist = length(rel) / 1.84;
		float ang = abs(atan(rel.x, max(rel.y, 0.0001)));
		if (dist > 1.0 || rel.y < 0.0 || ang > arc_half_rad) {
			discard;
		}
		float outer_rim = smoothstep(0.90, 0.98, dist);
		float side_rim = smoothstep(arc_half_rad - 0.07, arc_half_rad, ang);
		rim = max(outer_rim, side_rim);
		float sweep = 1.0 - smoothstep(fill_progress - 0.03, fill_progress + 0.02, dist);
		float leading = smoothstep(fill_progress - 0.08, fill_progress, dist) * (1.0 - smoothstep(fill_progress, fill_progress + 0.02, dist));
		fill_mask = sweep * (0.18 + 0.24 * fill_progress);
		alpha = max(rim * 0.92, max(leading * 0.95, fill_mask));
	}

	float pulse = 0.86 + 0.14 * sin(TIME * pulse_speed);
	vec3 col = mix(color_core.rgb, color_rim.rgb, clamp(rim + fill_progress * 0.35, 0.0, 1.0));
	ALBEDO = col * (1.25 + 0.55 * fill_progress) * pulse;
	ALPHA = clamp(alpha * opacity, 0.0, 0.94);
}
