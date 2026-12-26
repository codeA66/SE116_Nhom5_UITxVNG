// Quầng sáng quanh một linh hồn: hào quang mềm và vài đốm bay chậm lên. Tính trong một tấm quay về camera, không dùng hạt.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.66, 0.32, 1.0);
uniform vec4 called_color : source_color = vec4(0.16, 0.62, 0.62, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 0.26;
uniform float mote_strength : hint_range(0.0, 2.0) = 0.7;
instance uniform float called : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float phase = 0.0;

const int MOTES = 4;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float body = max(1.0 - length(p * vec2(1.25, 1.0)), 0.0);
	float light = body * body * strength * mix(1.0, 0.45, called);
	for (int i = 0; i < MOTES; i++) {
		float seed = fract(sin(float(i) * 12.9898 + phase * 7.0) * 43758.5453);
		float life = fract(TIME * (0.16 + seed * 0.12) + seed * 7.0);
		vec2 at = vec2((seed - 0.5) * 0.95 + sin(life * 6.0 + seed * 20.0) * 0.07, 0.45 - life * 1.25);
		float dot_light = 1.0 - smoothstep(0.012, 0.045, length(p - at));
		light += dot_light * sin(life * PI) * mote_strength * (1.0 - called);
	}
	ALBEDO = mix(glow_color.rgb, called_color.rgb, called) * light * (1.0 - fade);
}
