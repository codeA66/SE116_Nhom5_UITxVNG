class_name ElephantPhase
extends Node3D
## Điều khiển biến hình cinematic Phase 2 cho Voi Chiến (Dung Nham Giáp Vương):
## Camera zoom vào xoay vòng quanh voi, dung nham phủ lần lượt 4 phần (chân -> vòi & ngà -> tai & đầu -> núi lửa mọc trên lưng & trào dung nham).

signal finished
signal phase_changed(is_phase_two: bool)

const MOVE_ID := &"elephant_phase_two"
const MOVE_TITLE := "P2 · Biến hình Dung Nham (Cinematic)"
const SHADER := preload("res://entities/bosses/fire/elephant/phase_two/elephant_phase_two.gdshader")
const PREVIEW_BLEND: float = 0.24
const CALDERA_LOCAL_ANCHOR := Vector3(0.0, 3.84, 0.06)

@export var base_rig: Node3D
@export var phase_two_model: PackedScene
@export var animator: AnimationPlayer
@export var framing: CameraCutscene

@export_group("Cinematic Timing")
@export_range(3.0, 10.0, 0.1) var transform_duration: float = 5.8
@export_range(120.0, 420.0, 5.0) var orbit_total_degrees: float = 315.0
@export var start_orbit_degrees: float = -28.0
@export var camera_distance_start: float = 6.6
@export var camera_distance_peak: float = 7.4
@export var camera_distance_end: float = 8.4

var is_in_phase_two: bool = false
var _was_in_phase_two: bool = false
var _playing: bool = false
var _staging: bool = false
var _transformed: bool = false
var _stage_time: float = 0.0
var _trumpet_played: bool = false
var _eruption_burst_done: bool = false
var _last_crack_phase: int = -1
var _skeleton: Skeleton3D

@onready var _damage_cracks: BossDamageCracksComponent = get_parent().get_node_or_null(^"BossDamageCracks") as BossDamageCracksComponent
var _spine2_idx: int = -1
var _spine2_rest_inv: Transform3D = Transform3D.IDENTITY
var _base_meshes: Array[MeshInstance3D] = []
var _p2_body: MeshInstance3D
var _p2_volcano: MeshInstance3D
var _body_mat: ShaderMaterial
var _volcano_mat: ShaderMaterial
var _light: OmniLight3D
var _caldera_embers: CPUParticles3D
var _shock_ring: MeshInstance3D
var _shock_mat: StandardMaterial3D
var _shock_age: float = -1.0
var _orbit_angle_offset_deg: float = 0.0
var _orbit_cam_state: Dictionary = {}
var _wall_ray: PhysicsRayQueryParameters3D
var _wall_exclude: Array[RID] = []


func _ready() -> void:
	_skeleton = base_rig.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton:
		_spine2_idx = _skeleton.find_bone(&"spine1_hiResSpine2")
		if _spine2_idx >= 0:
			_spine2_rest_inv = _skeleton.get_bone_global_rest(_spine2_idx).affine_inverse()
		for mesh_name: String in ["WarElephant_Body", "WarElephant_Glow"]:
			var base_mesh := _skeleton.get_node_or_null(mesh_name) as MeshInstance3D
			if base_mesh:
				_base_meshes.append(base_mesh)
		if phase_two_model:
			var source := phase_two_model.instantiate()
			var p2_skel := source.find_child("Skeleton3D", true, false) as Skeleton3D
			if p2_skel:
				_p2_body = _adopt_mesh(p2_skel, "WarElephant_P2_Body")
				_p2_volcano = _adopt_mesh(p2_skel, "WarElephant_P2_Volcano")
			source.free()

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = SHADER
	_body_mat.set_shader_parameter(&"is_volcano", false)
	_body_mat.set_shader_parameter(&"transitioning", false)
	if _p2_body:
		_p2_body.material_override = _body_mat

	_volcano_mat = ShaderMaterial.new()
	_volcano_mat.shader = SHADER
	_volcano_mat.set_shader_parameter(&"is_volcano", true)
	_volcano_mat.set_shader_parameter(&"transitioning", false)
	if _p2_volcano:
		_p2_volcano.material_override = _volcano_mat

	_build_vfx()
	if framing:
		framing.shot_reached.connect(_start_sequence)
		framing.finished.connect(_return_from_shot)
	_set_form(false)
	set_process(false)


func is_playing() -> bool:
	return _playing


func preview(viewer: Player) -> void:
	if _playing:
		return
	_playing = true
	var elephant := get_parent() as WarElephant
	if elephant != null:
		elephant.offscreen_sleep_blockers_changed.emit()
	_transformed = false
	_was_in_phase_two = is_in_phase_two
	_set_form(false)
	if elephant != null:
		# Phát tiếng phun trào biến hình ngay khoảnh khắc máu Phase 1 về 0 / bắt đầu chuyển pha.
		elephant.play_phase_sfx(&"p2_transform_eruption", &"stomp_impact", 2.0, 0.0)
		elephant.start_boss_music(1)
	if animator and animator.has_animation(WarElephant.INTRO_FINISH):
		animator.speed_scale = 1.0
		animator.play(WarElephant.INTRO_FINISH, PREVIEW_BLEND)
	if framing:
		_orbit_cam_state.clear()
		var boss_pos := _boss_origin()
		_wall_exclude = CutsceneCameraWallGuard.collect_exclude_rids(get_parent())
		if _wall_ray == null:
			_wall_ray = CutsceneCameraWallGuard.make_ray(_wall_exclude)
		else:
			_wall_ray.exclude = _wall_exclude
		_orbit_angle_offset_deg = CutsceneCameraWallGuard.find_clear_orbit_angle_offset(
			get_world_3d(),
			boss_pos,
			_boss_forward(),
			start_orbit_degrees,
			start_orbit_degrees + 24.0,
			camera_distance_start,
			1.65,
			1.35,
			_wall_exclude,
			0.70
		)
		var desired_start_eye := boss_pos + _camera_offset_for(0.0)
		var safe_start_eye := CutsceneCameraWallGuard.clamp_orbit_eye_smoothed(
			get_world_3d(),
			boss_pos,
			desired_start_eye,
			boss_pos + Vector3.UP * 1.35,
			_orbit_cam_state,
			0.016,
			_wall_exclude,
			2.8,
			0.70,
			_wall_ray
		)
		framing.data.travel_time = 0.80
		framing.data.return_time = 0.85
		framing.data.shot_fov = 40.0
		framing.data.push_in_fov = 38.0
		framing.data.look_height = 1.35
		framing.data.shot_offset = safe_start_eye - boss_pos
		framing.hold_indefinitely = true
		framing.custom_hold_control = true
		framing.unscaled_time = false
		if viewer and get_viewport().get_camera_3d() != null:
			framing.play_for(viewer)
		if not framing.is_processing():
			_start_sequence()
	else:
		_start_sequence()


func set_phase_two_form(active: bool) -> void:
	_set_form(active)


func set_charge_glow(amount: float) -> void:
	if not is_in_phase_two or _light == null:
		return
	var k := clampf(amount, 0.0, 1.0)
	_light.light_energy = 1.25 + k * 2.35
	_light.omni_range = 10.5 + k * 5.0


func set_stage_preview(legs: float, trunk: float, head: float, back: float, volcano: float, overflow: float) -> void:
	var mid := legs < 0.999 or trunk < 0.999 or head < 0.999 or back < 0.999 or volcano < 0.999 or overflow < 0.999
	for mesh: MeshInstance3D in _base_meshes:
		mesh.visible = mid
	if _p2_body:
		_p2_body.show()
	if _p2_volcano:
		_p2_volcano.visible = volcano > 0.005
	_body_mat.set_shader_parameter(&"transitioning", mid)
	_apply_progress(legs, trunk, head, back, volcano, overflow)
	_update_volcano_anchor()
	_light.visible = true
	_light.light_energy = 1.35
	_caldera_embers.emitting = volcano > 0.35


func cancel_preview() -> void:
	if not _playing:
		return
	var elephant := get_parent() as WarElephant
	if elephant != null:
		elephant.stop_sfx(&"p2_transform_eruption")
	_staging = false
	_shock_age = -1.0
	if _shock_ring:
		_shock_ring.hide()
	set_process(false)
	if animator:
		animator.speed_scale = 1.0
	_set_form(is_in_phase_two or _was_in_phase_two)
	_transformed = false
	if framing and framing.is_processing():
		framing.cancel_playback()
	else:
		_return_from_shot()


func _process(delta: float) -> void:
	if _shock_age >= 0.0:
		_update_shock_ring(delta)
	if not _staging:
		if _shock_age < 0.0:
			set_process(false)
		return
	_stage_time += delta
	var total := maxf(transform_duration, 2.5)
	var p := clampf(_stage_time / total, 0.0, 1.0)

	# 4 bước phủ dung nham rõ rệt + mọc núi lửa trên lưng + dòng dung nham tràn xuống 2 bên hông:
	var s_legs := smoothstep(0.00, 0.22, p)
	var s_trunk := smoothstep(0.18, 0.42, p)
	var s_head := smoothstep(0.38, 0.60, p)
	var s_back := smoothstep(0.56, 0.80, p)
	var s_volcano := smoothstep(0.58, 0.80, p)
	var s_overflow := smoothstep(0.72, 0.94, p)

	_apply_progress(s_legs, s_trunk, s_head, s_back, s_volcano, s_overflow)
	_update_volcano_anchor()
	if _p2_volcano:
		_p2_volcano.visible = s_volcano > 0.01

	# Ngửa vòi rống khi núi lửa vừa mọc lên cao và dung nham bắt đầu trào xuống!
	if not _trumpet_played and p >= 0.66:
		_trumpet_played = true
		if animator and animator.has_animation(&"idle trumpet"):
			animator.play(&"idle trumpet", 0.22)
		var elephant := get_parent() as WarElephant
		if elephant != null:
			elephant.play_sfx(&"trumpet_roar")
		ScreenShake.add_trauma_at(0.38, global_position, 10.0, 26.0)

	# Sóng dung nham bộc phát quanh chân khi núi lửa mọc trọn & dung nham đổ tràn xuống hông!
	if not _eruption_burst_done and p >= 0.78:
		_eruption_burst_done = true
		_trigger_shock_ring()
		var elephant := get_parent() as WarElephant
		if elephant != null:
			elephant.play_phase_sfx(&"p2_stomp_impact_mega", &"stomp_impact", 1.5, -0.06)
		ScreenShake.add_trauma_at(0.52, global_position, 12.0, 28.0)

	_caldera_embers.emitting = s_volcano > 0.20
	var flare := sin(clampf((p - 0.58) / 0.36, 0.0, 1.0) * PI) * 1.45 if p >= 0.58 else 0.0
	_light.light_energy = 0.55 + p * 0.95 + flare

	_drive_orbit_camera(p, s_volcano, delta)

	if p >= 1.0:
		_staging = false
		_set_form(true)
		_transformed = true
		if framing and framing.is_processing():
			framing.release_hold()
		else:
			_return_from_shot()


func _start_sequence() -> void:
	if _staging:
		return
	_staging = true
	if _damage_cracks != null:
		_damage_cracks.set_suppressed(true)
	_stage_time = 0.0
	_trumpet_played = false
	_eruption_burst_done = false
	for mesh: MeshInstance3D in _base_meshes:
		mesh.show()
	if _p2_body:
		_p2_body.show()
	if _p2_volcano:
		_p2_volcano.hide()
	_body_mat.set_shader_parameter(&"transitioning", true)
	_apply_progress(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	_update_volcano_anchor()
	_light.show()
	_light.light_energy = 0.55
	_caldera_embers.emitting = false
	set_process(true)


func _drive_orbit_camera(p: float, volcano_progress: float, delta: float) -> void:
	if framing == null or not framing.is_processing():
		return
	var focus := _boss_origin()
	var offset := _camera_offset_for(p)
	var look_h := lerpf(1.30, 2.75, smoothstep(0.0, 0.78, p))
	look_h = lerpf(look_h, 2.35, smoothstep(0.84, 1.0, p))
	var look_point := focus + Vector3.UP * look_h
	var safe_eye := CutsceneCameraWallGuard.clamp_orbit_eye_smoothed(
		get_world_3d(),
		focus,
		focus + offset,
		look_point,
		_orbit_cam_state,
		delta,
		_wall_exclude,
		2.8,
		0.70,
		_wall_ray
	)
	var shake := Vector3.ZERO
	if volcano_progress > 0.02 and volcano_progress < 0.98:
		var amp := sin(volcano_progress * PI) * 0.075
		shake = Vector3(sin(_stage_time * 43.0), cos(_stage_time * 51.0) * 0.7, sin(_stage_time * 37.0)) * amp
	var eye := safe_eye + shake
	framing.camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(look_point + shake * 0.4, Vector3.UP)
	var fov := lerpf(40.0, 35.0, smoothstep(0.0, 0.55, p))
	fov = lerpf(fov, 42.0, smoothstep(0.76, 0.96, p))
	framing.camera.fov = fov


func _camera_offset_for(p: float) -> Vector3:
	var forward := _boss_forward()
	var angle_rad := deg_to_rad(start_orbit_degrees + _orbit_angle_offset_deg + orbit_total_degrees * smoothstep(0.0, 0.94, p))
	var dir_xz := forward.rotated(Vector3.UP, angle_rad)
	var dist := lerpf(camera_distance_start, camera_distance_peak, smoothstep(0.0, 0.55, p))
	dist = lerpf(dist, camera_distance_end, smoothstep(0.68, 0.95, p))
	var height := lerpf(1.65, 4.65, smoothstep(0.10, 0.78, p))
	height = lerpf(height, 3.85, smoothstep(0.84, 1.0, p))
	return dir_xz * dist + Vector3.UP * height


func _apply_progress(legs: float, trunk: float, head: float, back: float, volcano: float, overflow: float) -> void:
	_body_mat.set_shader_parameter(&"stage_legs", legs)
	_body_mat.set_shader_parameter(&"stage_trunk", trunk)
	_body_mat.set_shader_parameter(&"stage_head", head)
	_body_mat.set_shader_parameter(&"stage_back", back)
	_volcano_mat.set_shader_parameter(&"volcano_grow", volcano)
	_volcano_mat.set_shader_parameter(&"lava_overflow", overflow)


func _update_volcano_anchor() -> void:
	if _skeleton == null or _spine2_idx < 0:
		return
	var delta_xf := _skeleton.get_bone_global_pose(_spine2_idx) * _spine2_rest_inv
	var anchor := delta_xf * CALDERA_LOCAL_ANCHOR
	var up_axis := (delta_xf.basis * Vector3.UP).normalized()
	_volcano_mat.set_shader_parameter(&"volcano_anchor_local", anchor)
	_volcano_mat.set_shader_parameter(&"volcano_up_local", up_axis)
	if _caldera_embers:
		_caldera_embers.global_position = _skeleton.to_global(anchor + up_axis * 1.15)


func _set_form(phase_two: bool) -> void:
	is_in_phase_two = phase_two
	for mesh: MeshInstance3D in _base_meshes:
		mesh.visible = not phase_two
	if _p2_body:
		_p2_body.visible = phase_two
	if _p2_volcano:
		_p2_volcano.visible = phase_two
	_body_mat.set_shader_parameter(&"transitioning", false)
	var v := 1.0 if phase_two else 0.0
	_apply_progress(v, v, v, v, v, v)
	_update_volcano_anchor()
	_light.visible = phase_two
	_light.light_energy = 1.25
	_caldera_embers.emitting = phase_two
	var elephant := get_parent() as WarElephant
	if elephant != null and elephant.lava != null and elephant.lava.has_method(&"set_phase_two"):
		elephant.lava.set_phase_two(phase_two)
	if is_node_ready() and _damage_cracks != null:
		var crack_phase: int = 1 if phase_two else 0
		if _last_crack_phase != crack_phase:
			_last_crack_phase = crack_phase
			_damage_cracks.set_phase_index(crack_phase)
		else:
			_damage_cracks.set_suppressed(false)
	phase_changed.emit(phase_two)


func _return_from_shot() -> void:
	if not _playing or _staging:
		return
	_playing = false
	var elephant := get_parent() as WarElephant
	if elephant != null:
		elephant.offscreen_sleep_blockers_changed.emit()
	if animator:
		animator.speed_scale = 1.0
		if _transformed and animator.has_animation(WarElephant.INTRO_FINISH):
			animator.play(WarElephant.INTRO_FINISH, PREVIEW_BLEND)
	finished.emit()


func _adopt_mesh(source_skeleton: Skeleton3D, mesh_name: String) -> MeshInstance3D:
	var mesh := source_skeleton.get_node_or_null(mesh_name) as MeshInstance3D
	if mesh == null:
		return null
	mesh.owner = null
	source_skeleton.remove_child(mesh)
	_skeleton.add_child(mesh)
	mesh.skeleton = mesh.get_path_to(_skeleton)
	mesh.extra_cull_margin = 3.0
	return mesh


func _build_vfx() -> void:
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 3.6, 0.0)
	_light.light_color = Color(1.0, 0.42, 0.08, 1.0)
	_light.omni_range = 10.5
	_light.omni_attenuation = 1.35
	_light.hide()
	add_child(_light)

	var ember_mesh := BoxMesh.new()
	ember_mesh.size = Vector3(0.11, 0.16, 0.11)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.vertex_color_use_as_albedo = true
	ember_mesh.material = ember_mat

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.94, 0.55, 1.0))
	grad.add_point(0.45, Color(1.0, 0.46, 0.06, 0.95))
	grad.set_color(grad.get_point_count() - 1, Color(0.55, 0.08, 0.02, 0.0))

	_caldera_embers = CPUParticles3D.new()
	_caldera_embers.top_level = true
	_caldera_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_caldera_embers.emitting = false
	_caldera_embers.amount = 48
	_caldera_embers.lifetime = 1.35
	_caldera_embers.randomness = 0.85
	_caldera_embers.mesh = ember_mesh
	_caldera_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_caldera_embers.emission_sphere_radius = 0.62
	_caldera_embers.direction = Vector3(0.0, 1.0, 0.0)
	_caldera_embers.spread = 38.0
	_caldera_embers.gravity = Vector3(0.0, 1.4, 0.0)
	_caldera_embers.initial_velocity_min = 1.4
	_caldera_embers.initial_velocity_max = 4.2
	_caldera_embers.scale_amount_min = 0.45
	_caldera_embers.scale_amount_max = 1.35
	_caldera_embers.color_ramp = grad
	add_child(_caldera_embers)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 28
	torus.ring_segments = 8
	_shock_mat = StandardMaterial3D.new()
	_shock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shock_mat.albedo_color = Color(1.0, 0.58, 0.12, 0.95)
	_shock_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shock_ring = MeshInstance3D.new()
	_shock_ring.mesh = torus
	_shock_ring.material_override = _shock_mat
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_ring.hide()
	add_child(_shock_ring)


func _trigger_shock_ring() -> void:
	_shock_age = 0.0
	_shock_ring.position = Vector3(0.0, 0.25, 0.0)
	_shock_ring.scale = Vector3(1.6, 0.45, 1.6)
	_shock_mat.albedo_color = Color(1.0, 0.78, 0.25, 0.95)
	_shock_ring.show()


func _update_shock_ring(delta: float) -> void:
	_shock_age += delta
	var t := clampf(_shock_age / 0.72, 0.0, 1.0)
	var r := lerpf(1.6, 8.8, 1.0 - pow(1.0 - t, 2.4))
	_shock_ring.scale = Vector3(r, lerpf(0.55, 0.15, t), r)
	var alpha := (1.0 - smoothstep(0.25, 1.0, t)) * 0.92
	_shock_mat.albedo_color = Color(1.0, lerpf(0.82, 0.34, t), lerpf(0.32, 0.04, t), alpha)
	if t >= 1.0:
		_shock_age = -1.0
		_shock_ring.hide()


func _boss_origin() -> Vector3:
	var boss := get_parent() as Node3D
	return boss.get_global_transform_interpolated().origin if boss else global_position


func _boss_forward() -> Vector3:
	var forward := base_rig.global_basis.z.slide(Vector3.UP) if base_rig else Vector3.BACK
	return forward.normalized() if forward.length_squared() > 0.01 else Vector3.BACK
