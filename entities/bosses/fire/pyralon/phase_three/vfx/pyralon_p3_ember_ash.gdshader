// Mảnh tro tàn than đen, đốm lửa cam và tia sáng vàng bay cuộn liên tục trong Phase 3 (GPU MultiMesh, 1 draw call).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

#include "res://assets/shaders/wind/ambient/wind_flow.gdshaderinc"

uniform vec3 wind_direction = vec3(0.95, 0.08, 0.28);
uniform float travel_speed = 13.5;
uniform float coverage_radius = 18.0;
uniform float height_min = 0.8;
uniform float height_max = 6.4;
uniform float opacity : hint_range(0.0, 1.0) = 0.92;
uniform float debris_size = 0.28;
uniform float lifetime = 2.6;
uniform float tumble_speed = 9.5;

varying float v_alpha;
varying float v_kind;
varying float v_shade;
varying float v_pulse;

const float EDGE_FADE_START = 0.72;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float life_time = max(lifetime * (0.7 + 0.6 * c.r), 0.1);
	float cycle = TIME / life_time + c.b;
	float life = fract(cycle);
	float round_index = floor(cycle);
	vec3 dir = normalize(wind_direction + vec3(1e-4, 0.0, 0.0));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), dir) + vec3(1e-4, 0.0, 0.0));
	float span = coverage_radius * 2.0;
	vec3 center = MODEL_MATRIX[3].xyz;
	vec2 anchor = vec2(wind_hash(c.r * 97.1 + round_index * 2.13), wind_hash(c.g * 61.7 + round_index * 3.17)) * span;
	float speed = travel_speed * (0.72 + 0.58 * c.g);
	vec2 world_xz = anchor + dir.xz * speed * TIME;
	vec2 rel = mod(world_xz - center.xz + coverage_radius, span) - coverage_radius;
	float height = mix(height_min, height_max, wind_hash(c.a * 41.9 + round_index * 5.3));

	float t = TIME + c.b * 35.0;
	vec3 wobble = side * sin(t * 2.3) * 0.45 + vec3(0.0, sin(t * 3.4) * 0.34, 0.0);
	vec3 world_center = vec3(center.x + rel.x, center.y + height, center.z + rel.y) + wobble;
	vec3 view_center = (VIEW_MATRIX * vec4(world_center, 1.0)).xyz;

	v_kind = c.a;
	v_pulse = 0.78 + 0.22 * sin(TIME * 10.5 + c.b * 24.0);
	float size = debris_size * (0.65 + 0.75 * c.r);
	vec2 corner = VERTEX.xy * size;
	float flip = cos(TIME * tumble_speed * (0.65 + 0.7 * c.r) + c.b * 18.0);
	corner.x *= max(abs(flip), 0.22);
	v_shade = 0.74 + 0.26 * flip;
	float a = TIME * tumble_speed * 0.75 * (c.g - 0.5) + c.r * TAU;
	corner = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * corner;
	VERTEX = view_center + vec3(corner, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);

	float edge = 1.0 - smoothstep(EDGE_FADE_START, 0.96, length(rel) / max(coverage_radius, 0.01));
	v_alpha = edge * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.84, 1.0, life));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float mask = 0.0;
	vec3 col = vec3(0.22, 0.11, 0.09);
	if (v_kind < 0.46) {
		// Mảnh tro than đen có mép đỏ rực bay cuộn.
		float d = max(abs(q.x) * 1.15 + q.y * 0.65, -q.y * 1.1 + abs(q.x) * 0.35) - 0.68;
		float aa = max(fwidth(d), 0.001);
		mask = 1.0 - smoothstep(-aa, aa, d);
		float edge_glow = smoothstep(0.25, 0.95, length(q));
		col = mix(vec3(0.14, 0.08, 0.07), vec3(0.95, 0.28, 0.04), edge_glow * 0.65) * v_shade;
	} else if (v_kind < 0.82) {
		// Vụn tàn lửa đỏ cam phát sáng.
		float d = max(abs(q.x) - 0.20, abs(q.y) - 0.80);
		float aa = max(fwidth(d), 0.001);
		mask = 1.0 - smoothstep(-aa, aa, d);
		col = vec3(1.0, 0.38, 0.06) * (1.55 * v_shade * v_pulse);
	} else {
		// Tia lửa vàng sáng li ti bay nhanh.
		mask = wind_dot(vec2(UV.x * 1.6 - 0.3, UV.y * 1.6 - 0.3));
		col = vec3(1.0, 0.88, 0.34) * (1.85 * v_pulse);
	}
	float final_a = mask * v_alpha * opacity;
	if (final_a < 0.02) {
		discard;
	}
	ALBEDO = col;
	ALPHA = final_a;
}
