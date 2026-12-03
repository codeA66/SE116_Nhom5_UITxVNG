class_name PyralonGearDebris
extends Node3D
## Quản lý 7 mảnh trang bị tách khỏi Pyralon trong biến hình Phase 3:
## - Vũ khí (Rìu): rơi tự do xuống đất lúc Pyralon bay lên, nảy nhẹ và cháy thành tro bụi trên sàn.
## - 6 mảnh giáp & quần áo (giáp vai, vòng tay, khố vải, vòng chân): giữ nguyên trên người cho tới đúng khoảnh khắc
##   duỗi tay chân bắn năng lượng Super Saiyan -> bùng cháy thành các vệt lửa đỏ rực lao vút nhanh lên trời!

enum Mode { DROP_FLOOR, SKY_STREAK }

class Piece:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var bone_idx: int = -1
	var bone_rest_inv: Transform3D = Transform3D.IDENTITY
	var velocity: Vector3 = Vector3.ZERO
	var spin: Vector3 = Vector3.ZERO
	var age: float = 0.0
	var delay: float = 0.0
	var mode: int = Mode.DROP_FLOOR
	var detached: bool = false
	var landed: bool = false
	var burn_age: float = 0.0
	var active: bool = false

const PIECE_SPECS := [
	{"name": "Pyralon_P3_Drop_Axe", "bone": &"Hand.R", "delay": 0.00, "kick": Vector3(-1.4, 0.8, 0.7), "spin": Vector3(2.8, 4.2, -3.5), "sky_kick": Vector3(-1.0, 16.0, 0.6)},
	{"name": "Pyralon_P3_Drop_PauldronL", "bone": &"Shoulder.L", "delay": 0.00, "kick": Vector3(1.6, 1.1, 0.4), "spin": Vector3(-3.2, 2.5, 4.1), "sky_kick": Vector3(2.6, 17.5, 0.8)},
	{"name": "Pyralon_P3_Drop_PauldronR", "bone": &"Shoulder.R", "delay": 0.00, "kick": Vector3(-1.6, 1.1, 0.4), "spin": Vector3(3.1, -2.8, -3.9), "sky_kick": Vector3(-2.6, 17.5, 0.8)},
	{"name": "Pyralon_P3_Drop_BracerL", "bone": &"Forearm.L", "delay": 0.02, "kick": Vector3(1.9, 0.5, 0.5), "spin": Vector3(4.5, 3.2, -2.4), "sky_kick": Vector3(3.4, 15.5, 1.1)},
	{"name": "Pyralon_P3_Drop_BracerR", "bone": &"Forearm.R", "delay": 0.02, "kick": Vector3(-1.9, 0.5, 0.5), "spin": Vector3(-4.2, -3.1, 2.6), "sky_kick": Vector3(-3.4, 15.5, 1.1)},
	{"name": "Pyralon_P3_Drop_Waist", "bone": &"Pelvis", "delay": 0.01, "kick": Vector3(0.2, 0.2, 1.2), "spin": Vector3(2.6, 1.9, 1.5), "sky_kick": Vector3(0.4, 19.0, 1.4)},
	{"name": "Pyralon_P3_Drop_Ankles", "bone": &"Main Foot.L", "delay": 0.03, "kick": Vector3(0.0, 0.1, -0.8), "spin": Vector3(3.0, 4.0, 2.0), "sky_kick": Vector3(0.0, 16.5, -0.9)},
]

const GRAVITY: float = 13.5
const BURN_DURATION: float = 1.35
const SKY_ACCEL_Y: float = 28.0
const SKY_BURN_DURATION: float = 0.54

const ASH_SHADER_CODE := """
shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

uniform float burn_progress : hint_range(0.0, 1.0) = 0.0;
uniform bool sky_streak_mode = false;
varying vec3 v_local;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n00 = mix(hash3(i), hash3(i + vec3(1,0,0)), f.x);
	float n10 = mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x);
	float n01 = mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x);
	float n11 = mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x);
	return mix(mix(n00, n10, f.y), mix(n01, n11, f.y), f.z);
}

void vertex() {
	v_local = VERTEX;
	if (sky_streak_mode) {
		// Kéo dài mảnh đồ bốc cháy thành vệt lửa đỏ vút thẳng lên trời!
		float stretch = 1.0 + smoothstep(0.0, 0.85, burn_progress) * 2.8;
		VERTEX.y *= stretch;
		VERTEX.xz *= mix(1.0, 0.42, smoothstep(0.10, 1.0, burn_progress));
		VERTEX.x += sin(TIME * 24.0 + VERTEX.y * 8.0) * 0.08 * burn_progress;
	} else if (burn_progress > 0.05) {
		float lift = smoothstep(0.25, 1.0, burn_progress) * 0.12;
		VERTEX.y += lift * hash3(floor(VERTEX * 12.0));
	}
}

void fragment() {
	if (sky_streak_mode) {
		float n = noise3(v_local * 4.5 + vec3(0.0, -TIME * 9.5, 0.0));
		float threshold = smoothstep(0.18, 1.0, burn_progress) * 1.18;
		float diff = n - threshold;
		if (diff < 0.0) { discard; }
		float rim = 1.0 - smoothstep(0.0, 0.28, diff);
		vec3 deep_red = vec3(0.76, 0.03, 0.01);
		vec3 crimson = vec3(1.0, 0.11, 0.02);
		vec3 bright_red = vec3(1.0, 0.34, 0.05);
		vec3 col = mix(crimson, bright_red, clamp(n * 0.7 + rim * 0.55, 0.0, 1.0));
		col = mix(deep_red, col, 0.72 + 0.28 * rim);
		float fade = 1.0 - smoothstep(0.62, 1.0, burn_progress);
		ALBEDO = col * 0.35;
		EMISSION = col * (2.4 + rim * 1.4) * fade;
		ROUGHNESS = 0.85;
	} else {
		float n = noise3(v_local * 5.2 + vec3(0.0, -TIME * 1.4, 0.0));
		float threshold = burn_progress * 1.28 - 0.10;
		float diff = n - threshold;
		if (burn_progress > 0.001 && diff < 0.0) { discard; }
		float ember = (1.0 - smoothstep(0.0, 0.18, diff)) * smoothstep(0.0, 0.08, burn_progress);
		float char_t = smoothstep(0.0, 0.45, burn_progress);
		vec3 ash_col = vec3(0.07, 0.06, 0.065);
		vec3 base = mix(COLOR.rgb, ash_col, char_t);
		vec3 fire = mix(vec3(1.0, 0.34, 0.03), vec3(1.0, 0.88, 0.42), ember);
		ALBEDO = mix(base, fire * 0.4, ember);
		EMISSION = fire * ember * 2.4;
		ROUGHNESS = 0.9;
	}
}
"""

var _skeleton: Skeleton3D
var _pieces: Array[Piece] = []
var _ash_shader: Shader
var _ash_particles: CPUParticles3D
var _red_streaks: CPUParticles3D
var _floor_y: float = 0.0
var _shed_clock: float = 0.0
var _running: bool = false


func setup(source_root: Node, skeleton: Skeleton3D) -> void:
	top_level = true
	_skeleton = skeleton
	_ash_shader = Shader.new()
	_ash_shader.code = ASH_SHADER_CODE

	for spec: Dictionary in PIECE_SPECS:
		var src := source_root.find_child(String(spec["name"]), true, false) as MeshInstance3D
		if src == null:
			continue
		var piece := Piece.new()
		piece.mesh = MeshInstance3D.new()
		piece.mesh.mesh = src.mesh
		piece.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.material = ShaderMaterial.new()
		piece.material.shader = _ash_shader
		piece.material.set_shader_parameter(&"burn_progress", 0.0)
		piece.material.set_shader_parameter(&"sky_streak_mode", false)
		piece.mesh.material_override = piece.material
		piece.mesh.hide()
		add_child(piece.mesh)

		piece.bone_idx = _skeleton.find_bone(spec["bone"] as StringName)
		if piece.bone_idx >= 0:
			piece.bone_rest_inv = _skeleton.get_bone_global_rest(piece.bone_idx).affine_inverse()
		piece.delay = float(spec["delay"])
		_pieces.append(piece)

	_build_ash_particles()
	_build_red_streaks()
	set_process(false)


func shed_axe(floor_y: float) -> void:
	# Chỉ tách riêng vũ khí (rìu) rơi xuống sàn cháy thành tro bụi, giữ nguyên giáp và quần áo trên người!
	_floor_y = floor_y
	_shed_clock = 0.0
	_running = true
	if _pieces.size() > 0:
		_activate_piece(0, Mode.DROP_FLOOR)
	set_process(true)


func burn_clothes_skyward(body_center: Vector3) -> void:
	# Đúng khoảnh khắc bung năng lượng Super Saiyan: toàn bộ giáp & quần áo bùng cháy thành vệt lửa đỏ vút nhanh lên trời!
	_shed_clock = 0.0
	_running = true
	for i: int in range(1, _pieces.size()):
		_activate_piece(i, Mode.SKY_STREAK)
		_detach_piece(_pieces[i], PIECE_SPECS[i])
	if _red_streaks:
		_red_streaks.global_position = body_center
		_red_streaks.restart()
		_red_streaks.emitting = true
	set_process(true)


func shed_all(floor_y: float) -> void:
	_floor_y = floor_y
	_shed_clock = 0.0
	_running = true
	for i: int in _pieces.size():
		_activate_piece(i, Mode.DROP_FLOOR)
	_ash_particles.emitting = false
	set_process(true)


func clear() -> void:
	_running = false
	for piece: Piece in _pieces:
		piece.active = false
		piece.detached = false
		piece.mesh.hide()
	if _ash_particles:
		_ash_particles.emitting = false
	if _red_streaks:
		_red_streaks.emitting = false
	set_process(false)


func _activate_piece(index: int, piece_mode: int) -> void:
	if index < 0 or index >= _pieces.size():
		return
	var piece := _pieces[index]
	piece.active = true
	piece.mode = piece_mode
	piece.detached = false
	piece.landed = false
	piece.age = 0.0
	piece.burn_age = 0.0
	piece.material.set_shader_parameter(&"sky_streak_mode", piece_mode == Mode.SKY_STREAK)
	piece.material.set_shader_parameter(&"burn_progress", 0.0)
	piece.mesh.scale = Vector3.ONE
	piece.mesh.hide()


func _process(delta: float) -> void:
	if not _running:
		set_process(false)
		return
	_shed_clock += delta
	var any_alive := false
	var burning_center := Vector3.ZERO
	var burning_count := 0

	for i: int in _pieces.size():
		var piece := _pieces[i]
		if not piece.active:
			continue
		any_alive = true
		if not piece.detached:
			if _shed_clock >= piece.delay:
				_detach_piece(piece, PIECE_SPECS[i])
			continue

		piece.age += delta
		if piece.mode == Mode.SKY_STREAK:
			# Quần áo & giáp cháy thành vệt lửa đỏ tăng tốc lao thẳng vút lên trời thật nhanh rồi tan!
			piece.velocity.y += SKY_ACCEL_Y * delta
			piece.velocity.x *= maxf(0.0, 1.0 - delta * 2.4)
			piece.velocity.z *= maxf(0.0, 1.0 - delta * 2.4)
			piece.mesh.global_position += piece.velocity * delta
			var bp := clampf(piece.age / SKY_BURN_DURATION, 0.0, 1.0)
			piece.material.set_shader_parameter(&"burn_progress", bp)
			piece.mesh.scale = Vector3(lerpf(1.0, 0.35, bp), lerpf(1.0, 2.4, bp), lerpf(1.0, 0.35, bp))
			if bp >= 1.0:
				piece.active = false
				piece.mesh.hide()
			continue

		if not piece.landed:
			piece.velocity.y -= GRAVITY * delta
			piece.mesh.global_position += piece.velocity * delta
			piece.mesh.rotate_object_local(Vector3.RIGHT, piece.spin.x * delta)
			piece.mesh.rotate_object_local(Vector3.UP, piece.spin.y * delta)
			piece.mesh.rotate_object_local(Vector3.FORWARD, piece.spin.z * delta)
			# Cháy nhẹ ngay từ lúc rơi trong không trung!
			var air_burn := clampf(piece.age * 0.22, 0.0, 0.28)
			piece.material.set_shader_parameter(&"burn_progress", air_burn)
			if piece.mesh.global_position.y <= _floor_y + 0.14:
				piece.mesh.global_position.y = _floor_y + 0.14
				if absf(piece.velocity.y) > 2.2:
					piece.velocity.y = absf(piece.velocity.y) * 0.26
					piece.velocity.x *= 0.55
					piece.velocity.z *= 0.55
					piece.spin *= 0.45
				else:
					piece.landed = true
					piece.velocity = Vector3.ZERO
					piece.burn_age = 0.0
		else:
			piece.burn_age += delta
			var bp := clampf(0.28 + (piece.burn_age / BURN_DURATION) * 0.72, 0.0, 1.0)
			piece.material.set_shader_parameter(&"burn_progress", bp)
			burning_center += piece.mesh.global_position
			burning_count += 1
			if bp >= 1.0:
				piece.active = false
				piece.mesh.hide()

	if burning_count > 0:
		_ash_particles.global_position = burning_center / float(burning_count) + Vector3.UP * 0.15
		_ash_particles.emitting = true
	else:
		_ash_particles.emitting = false

	if _red_streaks and _red_streaks.emitting:
		any_alive = true

	if not any_alive:
		_running = false
		_ash_particles.emitting = false
		set_process(false)


func _detach_piece(piece: Piece, spec: Dictionary) -> void:
	piece.detached = true
	if _skeleton and piece.bone_idx >= 0:
		var bone_live := _skeleton.get_bone_global_pose(piece.bone_idx)
		var world_xf := _skeleton.global_transform * (bone_live * piece.bone_rest_inv)
		var origin_world := _skeleton.global_transform * bone_live.origin
		piece.mesh.global_transform = Transform3D(world_xf.basis, origin_world)
	else:
		piece.mesh.global_position = global_position + Vector3.UP * 2.0
	var basis_y := _skeleton.global_basis.orthonormalized() if _skeleton else Basis.IDENTITY
	var kick: Vector3 = spec["sky_kick"] if piece.mode == Mode.SKY_STREAK else spec["kick"]
	piece.velocity = basis_y * kick
	piece.spin = Vector3.ZERO if piece.mode == Mode.SKY_STREAK else (spec["spin"] as Vector3)
	piece.mesh.reset_physics_interpolation()
	piece.mesh.show()


func _build_ash_particles() -> void:
	var ash_mesh := BoxMesh.new()
	ash_mesh.size = Vector3(0.08, 0.08, 0.08)
	var ash_mat := StandardMaterial3D.new()
	ash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ash_mat.vertex_color_use_as_albedo = true
	ash_mesh.material = ash_mat

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.62, 0.14, 1.0))
	grad.add_point(0.35, Color(0.28, 0.12, 0.08, 0.90))
	grad.set_color(grad.get_point_count() - 1, Color(0.10, 0.09, 0.10, 0.0))

	_ash_particles = CPUParticles3D.new()
	_ash_particles.top_level = true
	_ash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ash_particles.emitting = false
	_ash_particles.amount = 64
	_ash_particles.lifetime = 1.55
	_ash_particles.randomness = 0.88
	_ash_particles.mesh = ash_mesh
	_ash_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ash_particles.emission_box_extents = Vector3(1.4, 0.2, 1.4)
	_ash_particles.direction = Vector3(0.0, 1.0, 0.0)
	_ash_particles.spread = 32.0
	_ash_particles.gravity = Vector3(0.0, 1.6, 0.0)
	_ash_particles.initial_velocity_min = 0.7
	_ash_particles.initial_velocity_max = 2.4
	_ash_particles.scale_amount_min = 0.4
	_ash_particles.scale_amount_max = 1.15
	_ash_particles.color_ramp = grad
	add_child(_ash_particles)


func _build_red_streaks() -> void:
	# 56 vệt lửa đỏ hữu cơ uốn lượn (đầu lửa sáng đỏ-cam, đuôi vuốt mềm không bị cắt phẳng) lao vút thẳng lên trời cực nhanh!
	var streak_mesh := CylinderMesh.new()
	streak_mesh.top_radius = 0.11
	streak_mesh.bottom_radius = 0.02
	streak_mesh.height = 2.45
	streak_mesh.radial_segments = 6
	streak_mesh.rings = 6
	streak_mesh.cap_top = false
	streak_mesh.cap_bottom = false

	var streak_shader := Shader.new()
	streak_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

varying vec2 v_uv;
varying vec4 v_col;

void vertex() {
	v_uv = UV;
	v_col = COLOR;
	float along = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * 22.0 - along * 7.5 + COLOR.g * 12.0) * 0.08 * (1.0 - along * 0.4);
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 19.0 - along * 6.5 + COLOR.b * 10.0) * 0.06 * (1.0 - along * 0.4);
	// Vuốt nhọn cả 2 đầu mềm mại như lưỡi lửa vút bay, không còn cạnh cắt ngang!
	float shape = sin(along * 3.14159) * mix(0.35, 1.15, along);
	VERTEX.xz *= shape;
}

void fragment() {
	float along = clamp(1.0 - v_uv.y, 0.0, 1.0);
	float flicker = 0.72 + 0.28 * sin(TIME * 28.0 - along * 11.0 + v_uv.x * 6.283);
	float edge_fade = smoothstep(0.0, 0.26, along) * (1.0 - smoothstep(0.72, 1.0, along));
	vec3 deep_crimson = vec3(0.86, 0.03, 0.01);
	vec3 bright_crimson = vec3(1.0, 0.11, 0.02);
	vec3 hot_core = vec3(1.0, 0.36, 0.06);
	vec3 col = mix(deep_crimson, bright_crimson, smoothstep(0.15, 0.65, along));
	col = mix(col, hot_core, smoothstep(0.55, 0.92, along) * flicker);
	float alpha = edge_fade * v_col.a * flicker * 0.92;
	if (alpha < 0.01) { discard; }
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var streak_mat := ShaderMaterial.new()
	streak_mat.shader = streak_shader
	streak_mesh.material = streak_mat

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.20, 0.05, 1.0))
	grad.add_point(0.45, Color(1.0, 0.08, 0.02, 0.92))
	grad.set_color(grad.get_point_count() - 1, Color(0.65, 0.02, 0.01, 0.0))

	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 0.55))
	taper.add_point(Vector2(0.22, 1.30))
	taper.add_point(Vector2(1.0, 0.25))

	_red_streaks = CPUParticles3D.new()
	_red_streaks.top_level = true
	_red_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_red_streaks.one_shot = true
	_red_streaks.explosiveness = 0.85
	_red_streaks.emitting = false
	_red_streaks.amount = 56
	_red_streaks.lifetime = 0.54
	_red_streaks.randomness = 0.38
	_red_streaks.particle_flag_align_y = true
	_red_streaks.mesh = streak_mesh
	_red_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_red_streaks.emission_box_extents = Vector3(1.10, 1.00, 0.65)
	_red_streaks.direction = Vector3(0.0, 1.0, 0.0)
	_red_streaks.spread = 18.0
	_red_streaks.gravity = Vector3(0.0, 26.0, 0.0)
	_red_streaks.initial_velocity_min = 16.0
	_red_streaks.initial_velocity_max = 28.0
	_red_streaks.scale_amount_min = 0.65
	_red_streaks.scale_amount_max = 1.40
	_red_streaks.scale_amount_curve = taper
	_red_streaks.color_ramp = grad
	add_child(_red_streaks)
