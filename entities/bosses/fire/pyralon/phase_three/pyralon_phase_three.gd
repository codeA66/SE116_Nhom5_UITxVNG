class_name PyralonPhaseThree
extends Node3D
## Điều khiển biến hình cinematic Phase 3 (Thái Dương Hỏa Thần) & preview animation Super Saiyan / Royal Guard:
## 1. Camera zoom vào Pyralon -> chim đổi dáng đứng thẳng lên (vẫn mặc đủ giáp & quần áo).
## 2. Chim vỗ cánh bay lên từ từ chậm rãi -> CHỈ drop vũ khí (rìu) rơi xuống sàn cháy thành tro bụi, vẫn mặc đồ bình thường.
## 3. Chim kéo 2 tay thành chữ X trước ngực + co 2 đầu gối sát bụng (vẫn mặc đồ) -> camera zoom lại gần hơn + hơi shake nhẹ tăng dần.
## 4. CÙNG 1 THỜI ĐIỂM: duỗi bung 2 tay 2 chân Super Saiyan + bắn năng lượng lửa vàng +
##    đồ/giáp trên người bùng cháy thành vệt lửa đỏ vút nhanh lên trời + toàn thân biến hình lửa cháy rực + camera bị văng bật ra xa!

signal finished

const MOVE_TRANSFORM := &"phase_three_transform"
const MOVE_SUPER_SAIYAN := &"phase_three_super_saiyan"
const MOVE_DESCEND_KNEEL := &"phase_three_descend_kneel"
const TITLE_TRANSFORM := "P3 · Biến hình Thái Dương (Cinematic)"
const TITLE_SUPER_SAIYAN := "P3 · Animation Super Saiyan (Bay -> Co X -> Bung)"
const TITLE_DESCEND_KNEEL := "P3 · Hạ cánh khuỵu gối (Royal Guard)"

const FLAME_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/pyralon_phase_three.gdshader")

enum Stage { NONE, STAND_UP, SLOW_ASCEND, COIL_X, BURST_HOLD }

@export var base_rig: Node3D
@export var phase_three_model: PackedScene
@export var animator: AnimationPlayer
@export var framing: CameraCutscene
@export var phase_two: PyralonPhase

@export_group("Cinematic Timing")
@export var stand_up_time: float = 0.90
@export var slow_ascend_time: float = 3.20
@export var gear_shed_at: float = 0.85
@export var coil_time: float = 1.75
@export var burst_hold_time: float = 1.85

var is_in_phase_three: bool = false
var _playing: bool = false
var _stage: Stage = Stage.NONE
var _stage_time: float = 0.0
var _gear_shed_done: bool = false
var _skeleton: Skeleton3D
var _pelvis_idx: int = -1
var _p3_body: MeshInstance3D
var _p3_mat: ShaderMaterial
var _debris: PyralonGearDebris
var _light: OmniLight3D
var _aura_embers: CPUParticles3D
var _coil_ring_a: MeshInstance3D
var _coil_ring_b: MeshInstance3D
var _coil_mat: StandardMaterial3D
var _burst_pillar: MeshInstance3D
var _burst_sphere: MeshInstance3D
var _burst_ring: MeshInstance3D
var _burst_mat: StandardMaterial3D
var _burst_age: float = -1.0
var _prev_cam_mode: bool = false
var _clip_preview_mode: bool = false
var _clip_preview_timer: float = 0.0
var _clip_preview_hold: float = 0.0
var _clip_preview_id: StringName = &""

@onready var _damage_cracks: BossDamageCracksComponent = get_parent().get_node_or_null(^"BossDamageCracks") as BossDamageCracksComponent


func _ready() -> void:
	_skeleton = base_rig.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton:
		_pelvis_idx = _skeleton.find_bone(&"Pelvis")
	if phase_three_model and _skeleton:
		var source := phase_three_model.instantiate()
		var p3_skel := source.find_child("Skeleton3D", true, false) as Skeleton3D
		if p3_skel:
			var mesh := p3_skel.get_node_or_null("Pyralon_P3_Body") as MeshInstance3D
			if mesh:
				mesh.owner = null
				p3_skel.remove_child(mesh)
				_skeleton.add_child(mesh)
				mesh.skeleton = mesh.get_path_to(_skeleton)
				mesh.extra_cull_margin = 4.0
				_p3_body = mesh
		_debris = PyralonGearDebris.new()
		add_child(_debris)
		_debris.setup(source, _skeleton)
		source.free()

	_p3_mat = ShaderMaterial.new()
	_p3_mat.shader = FLAME_SHADER
	_p3_mat.set_shader_parameter(&"burn_state", 1.0)
	_p3_mat.set_shader_parameter(&"ignite_flash", 0.0)
	_p3_mat.set_shader_parameter(&"flame_intensity", 1.0)
	if _p3_body:
		_p3_body.material_override = _p3_mat

	_build_vfx()
	if framing:
		framing.shot_reached.connect(_on_shot_reached)
		framing.finished.connect(_on_cutscene_finished)
	set_phase_three_form(false)
	set_process(false)


func set_phase_three_form(active: bool, ignited: bool = true) -> void:
	is_in_phase_three = active and ignited
	if active:
		if phase_two:
			phase_two.set_hidden_for_phase_three(true)
		if _p3_body:
			_p3_body.show()
		_p3_mat.set_shader_parameter(&"burn_state", 1.0 if ignited else 0.0)
		_p3_mat.set_shader_parameter(&"ignite_flash", 0.0)
		_p3_mat.set_shader_parameter(&"flame_intensity", 1.0)
		_light.visible = ignited
		_light.light_energy = 1.45 if ignited else 0.75
		_aura_embers.emitting = ignited
		if is_node_ready() and _damage_cracks != null:
			_damage_cracks.set_phase_index(2 if ignited else 1)
	else:
		if _p3_body:
			_p3_body.hide()
		if phase_two:
			phase_two.set_hidden_for_phase_three(false)
			phase_two.set_gear_hidden(false)
		_light.hide()
		_aura_embers.emitting = false
		if is_node_ready() and _damage_cracks != null:
			_damage_cracks.set_phase_index(1 if (phase_two != null and phase_two.is_in_phase_two) else 0)


func preview_transform(viewer: Player) -> void:
	if _playing:
		return
	_playing = true
	_clip_preview_mode = false
	_stage = Stage.NONE
	_stage_time = 0.0
	_gear_shed_done = false
	_burst_age = -1.0
	_hide_temp_vfx()
	if _debris:
		_debris.clear()

	# Bắt đầu từ form Phase 2 đầy đủ giáp, vải và rìu (để thấy rớt xuống cháy thành tro bụi!).
	set_phase_three_form(false)
	if phase_two:
		phase_two.show_phase_two_form(true)
		phase_two.set_gear_hidden(false)
	if animator:
		animator.speed_scale = 1.0
		if animator.has_animation(&"Idle1"):
			animator.play(&"Idle1", 0.15)

	if framing:
		framing.data.travel_time = 0.72
		framing.data.return_time = 0.85
		framing.data.shot_fov = 40.0
		framing.data.push_in_fov = 38.0
		framing.data.look_height = 1.85
		framing.data.shot_offset = _cam_offset(5.8, 2.2, 16.0)
		framing.hold_indefinitely = true
		framing.custom_hold_control = true
		framing.unscaled_time = false
		if viewer and get_viewport().get_camera_3d() != null:
			framing.play_for(viewer)
		if not framing.is_processing():
			_begin_stand_up()
	else:
		_begin_stand_up()


func preview_super_saiyan() -> void:
	cancel_preview()
	_playing = true
	_clip_preview_mode = true
	_clip_preview_id = MOVE_SUPER_SAIYAN
	_clip_preview_timer = 0.0
	_clip_preview_hold = PyralonPhaseThreeRig.FULL_SUPER_SAIYAN_LEN + 0.65
	_burst_age = -1.0
	set_phase_three_form(true)
	if animator:
		animator.speed_scale = 1.0
		animator.play(PyralonPhaseThreeRig.FULL_SUPER_SAIYAN, 0.15)
	set_process(true)


func preview_descend_kneel() -> void:
	cancel_preview()
	_playing = true
	_clip_preview_mode = true
	_clip_preview_id = MOVE_DESCEND_KNEEL
	_clip_preview_timer = 0.0
	_clip_preview_hold = PyralonPhaseThreeRig.DESCEND_KNEEL_LEN + 1.4
	_burst_age = -1.0
	set_phase_three_form(true)
	if animator:
		animator.speed_scale = 1.0
		animator.play(PyralonPhaseThreeRig.DESCEND_KNEEL, 0.08)
	set_process(true)


func set_cinematic_stage_preview(stage_name: StringName, t: float) -> void:
	# Hỗ trợ kiểm tra trực quan từng nhịp biến hình độc lập.
	_hide_temp_vfx()
	if stage_name == &"stand":
		set_phase_three_form(false)
		if phase_two:
			phase_two.show_phase_two_form(true)
			phase_two.set_gear_hidden(false)
		animator.play(PyralonPhaseThreeRig.STAND_UP, 0.0)
		animator.seek(clampf(t, 0.0, 1.0) * PyralonPhaseThreeRig.STAND_UP_LEN, true)
		animator.pause()
	elif stage_name == &"ascend":
		set_phase_three_form(false)
		if phase_two:
			phase_two.show_phase_two_form(true)
			phase_two.set_gear_hidden(false)
			phase_two.set_axe_hidden(t > 0.28)
		animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.0)
		animator.seek(clampf(t, 0.0, 1.0) * PyralonPhaseThreeRig.SLOW_ASCEND_LEN, true)
		animator.pause()
	elif stage_name == &"coil":
		set_phase_three_form(false)
		if phase_two:
			phase_two.show_phase_two_form(true)
			phase_two.set_gear_hidden(false)
			phase_two.set_axe_hidden(true)
		animator.play(PyralonPhaseThreeRig.COIL_X, 0.0)
		animator.seek(clampf(t, 0.0, 1.0) * PyralonPhaseThreeRig.COIL_X_LEN, true)
		animator.pause()
		_update_coil_rings(clampf(t, 0.0, 1.0))
	elif stage_name == &"burst":
		set_phase_three_form(true)
		animator.play(PyralonPhaseThreeRig.BURST_SPREAD, 0.0)
		animator.seek(clampf(t, 0.0, 1.0) * PyralonPhaseThreeRig.BURST_SPREAD_LEN, true)
		animator.pause()
		_trigger_burst_vfx()
		_burst_age = clampf(t, 0.0, 0.5)
		_update_burst_vfx(0.0)
	elif stage_name == &"kneel":
		set_phase_three_form(true)
		animator.play(PyralonPhaseThreeRig.DESCEND_KNEEL, 0.0)
		animator.seek(clampf(t, 0.0, 1.0) * PyralonPhaseThreeRig.DESCEND_KNEEL_LEN, true)
		animator.pause()


func cancel_preview() -> void:
	if not _playing and _stage == Stage.NONE and not _clip_preview_mode:
		return
	_playing = false
	_clip_preview_mode = false
	_stage = Stage.NONE
	_burst_age = -1.0
	_hide_temp_vfx()
	if _debris:
		_debris.clear()
	if animator:
		animator.speed_scale = 1.0
	if framing and framing.is_processing():
		framing.cancel_playback()
	set_process(false)


func _on_shot_reached() -> void:
	if _playing and not _clip_preview_mode and _stage == Stage.NONE:
		_begin_stand_up()


func _begin_stand_up() -> void:
	_stage = Stage.STAND_UP
	if _damage_cracks != null:
		_damage_cracks.set_suppressed(true)
	_stage_time = 0.0
	if animator:
		animator.speed_scale = PyralonPhaseThreeRig.STAND_UP_LEN / maxf(stand_up_time, 0.25)
		animator.play(PyralonPhaseThreeRig.STAND_UP, 0.14)
	set_process(true)


func _process(delta: float) -> void:
	if _burst_age >= 0.0:
		_update_burst_vfx(delta)

	if _clip_preview_mode:
		_step_clip_preview(delta)
		return

	if _stage == Stage.NONE:
		if _burst_age < 0.0:
			set_process(false)
		return

	_stage_time += delta
	_sync_aura_to_pelvis()

	match _stage:
		Stage.STAND_UP:
			var u := clampf(_stage_time / maxf(stand_up_time, 0.2), 0.0, 1.0)
			_drive_camera(lerpf(5.8, 5.4, u), lerpf(2.2, 2.35, u), 16.0 - u * 4.0, lerpf(1.85, 2.05, u), 40.0, 0.0)
			if u >= 1.0:
				_enter_slow_ascend()

		Stage.SLOW_ASCEND:
			var u := clampf(_stage_time / maxf(slow_ascend_time, 0.5), 0.0, 1.0)
			# Lúc bay lên CHỈ drop vũ khí (rìu) rơi xuống sàn cháy thành tro bụi; vẫn giữ nguyên giáp & quần áo trên người!
			if not _gear_shed_done and _stage_time >= gear_shed_at:
				_gear_shed_done = true
				if _skeleton:
					_skeleton.force_update_all_bone_transforms()
				if phase_two:
					phase_two.set_axe_hidden(true)
				if _debris:
					_debris.shed_axe(_boss_origin().y)
				ScreenShake.add_trauma_at(0.14, _boss_origin(), 8.0, 18.0)

			var body_h := _live_body_height()
			var dist := lerpf(5.6, 6.2, smoothstep(0.0, 1.0, u))
			var cam_h := lerpf(2.35, body_h + 0.50, smoothstep(0.0, 1.0, u))
			var angle := lerpf(12.0, -8.0, smoothstep(0.0, 1.0, u))
			_drive_camera(dist, cam_h, angle, body_h + 0.20, lerpf(40.0, 42.0, u), 0.0)
			if u >= 1.0:
				_enter_coil_x()

		Stage.COIL_X:
			var u := clampf(_stage_time / maxf(coil_time, 0.4), 0.0, 1.0)
			var ease_u := smoothstep(0.0, 1.0, u)
			var body_h := _live_body_height()
			# Camera ZOOM LẠI GẦN HƠN (bắt trọn đầu + 2 tay chữ X + 2 gối co sát bụng!) + HƠI SHAKE CAMERA CHÚT!
			var dist := lerpf(6.2, 4.75, ease_u)
			var cam_h := lerpf(body_h + 0.50, body_h + 0.25, ease_u)
			var fov := lerpf(42.0, 34.0, ease_u)
			var shake_amp := lerpf(0.015, 0.085, ease_u * ease_u)
			_drive_camera(dist, cam_h, lerpf(-8.0, 0.0, ease_u), body_h + 0.25, fov, shake_amp)
			_update_coil_rings(u)
			_light.show()
			_light.light_energy = lerpf(0.7, 2.0, ease_u)
			if u >= 1.0:
				_enter_burst_super_saiyan()

		Stage.BURST_HOLD:
			var u := clampf(_stage_time / maxf(burst_hold_time, 0.5), 0.0, 1.0)
			var body_h := _live_body_height()
			# CAMERA BỊ VĂNG BẬT RA XA (zoom out đột ngột cùng khoảnh khắc bùng lửa Super Saiyan!)
			var kick_out := 1.0 - pow(1.0 - clampf(_stage_time / 0.28, 0.0, 1.0), 3.4)
			var settle := smoothstep(0.28, 1.0, u)
			var dist := lerpf(4.75, 9.60, kick_out) - settle * 0.75
			var cam_h := lerpf(body_h + 0.25, body_h + 1.10, kick_out)
			var fov := lerpf(34.0, 52.0, kick_out) - settle * 4.5
			var shock_shake := (1.0 - clampf(_stage_time / 0.48, 0.0, 1.0)) * 0.24
			_drive_camera(dist, cam_h, lerpf(0.0, 16.0, smoothstep(0.0, 1.0, u)), body_h + 0.20, fov, shock_shake)

			var flash := maxf(0.0, 1.0 - _stage_time / 0.36)
			_p3_mat.set_shader_parameter(&"ignite_flash", flash * flash)
			_light.light_energy = lerpf(3.2, 1.55, smoothstep(0.0, 0.55, u))

			if _stage_time >= PyralonPhaseThreeRig.BURST_SPREAD_LEN and animator and animator.current_animation != PyralonPhaseThreeRig.BURST_HOLD:
				animator.speed_scale = 1.0
				animator.play(PyralonPhaseThreeRig.BURST_HOLD, 0.12)

			if u >= 1.0:
				_stage = Stage.NONE
				if framing and framing.is_processing():
					framing.release_hold()
				else:
					_on_cutscene_finished()


func _step_clip_preview(delta: float) -> void:
	_clip_preview_timer += delta
	_sync_aura_to_pelvis()
	if _clip_preview_id == MOVE_SUPER_SAIYAN:
		var coil_start := PyralonPhaseThreeRig.FULL_SUPER_SAIYAN_LEN * 0.44
		var burst_at := PyralonPhaseThreeRig.FULL_SUPER_SAIYAN_LEN * 0.70
		if _clip_preview_timer >= coil_start and _clip_preview_timer < burst_at:
			_update_coil_rings((_clip_preview_timer - coil_start) / maxf(burst_at - coil_start, 0.1))
		elif _clip_preview_timer >= burst_at and _burst_age < 0.0:
			_hide_coil_rings()
			_trigger_burst_vfx()
			ScreenShake.add_trauma_at(0.55, _boss_origin(), 10.0, 26.0)
	if _clip_preview_timer >= _clip_preview_hold:
		_clip_preview_mode = false
		_playing = false
		_hide_coil_rings()
		set_process(false)
		finished.emit()


func _enter_slow_ascend() -> void:
	_stage = Stage.SLOW_ASCEND
	_stage_time = 0.0
	if animator:
		animator.speed_scale = PyralonPhaseThreeRig.SLOW_ASCEND_LEN / maxf(slow_ascend_time, 0.5)
		animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.14)


func _enter_coil_x() -> void:
	_stage = Stage.COIL_X
	_stage_time = 0.0
	if animator:
		animator.speed_scale = PyralonPhaseThreeRig.COIL_X_LEN / maxf(coil_time, 0.4)
		animator.play(PyralonPhaseThreeRig.COIL_X, 0.14)


func _enter_burst_super_saiyan() -> void:
	# ĐÚNG 1 THỜI ĐIỂM: duỗi bung Super Saiyan + đồ/giáp cháy thành vệt lửa đỏ vút nhanh lên trời +
	# nổ năng lượng lửa vàng + biến hình toàn thân lửa cháy rực + văng bật camera!
	_stage = Stage.BURST_HOLD
	_stage_time = 0.0
	_hide_coil_rings()
	if _skeleton:
		_skeleton.force_update_all_bone_transforms()
	var body_center := _boss_origin() + Vector3.UP * _live_body_height()
	set_phase_three_form(true)
	if _debris:
		_debris.burn_clothes_skyward(body_center)
	_p3_mat.set_shader_parameter(&"ignite_flash", 1.0)
	_p3_mat.set_shader_parameter(&"flame_intensity", 1.18)
	if animator:
		animator.speed_scale = 1.0
		animator.play(PyralonPhaseThreeRig.BURST_SPREAD, 0.05)
	_trigger_burst_vfx()
	ScreenShake.add_trauma_at(0.85, _boss_origin(), 12.0, 32.0)


func _on_cutscene_finished() -> void:
	if not _playing:
		return
	_playing = false
	_stage = Stage.NONE
	_hide_coil_rings()
	if animator:
		animator.speed_scale = 1.0
		if is_in_phase_three:
			animator.play(PyralonPhaseThreeRig.BURST_HOLD, 0.18)
	finished.emit()


func _drive_camera(dist: float, cam_height: float, orbit_deg: float, look_h: float, fov: float, shake_amp: float) -> void:
	if framing == null or not framing.is_processing():
		return
	var focus := _boss_origin()
	var offset := _cam_offset(dist, cam_height, orbit_deg)
	var shake := Vector3.ZERO
	if shake_amp > 0.0005:
		var t := Time.get_ticks_msec() * 0.001
		shake = Vector3(sin(t * 59.0), cos(t * 67.0) * 0.85, sin(t * 47.0)) * shake_amp
	var eye := focus + offset + shake
	framing.camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(focus + Vector3.UP * look_h + shake * 0.35, Vector3.UP)
	framing.camera.fov = fov


func _cam_offset(dist: float, height: float, orbit_deg: float) -> Vector3:
	var forward := _boss_forward().rotated(Vector3.UP, deg_to_rad(orbit_deg))
	return forward * dist + Vector3.UP * height


func _live_body_height() -> float:
	if _skeleton and _pelvis_idx >= 0:
		var p_world := _skeleton.to_global(_skeleton.get_bone_global_pose(_pelvis_idx).origin)
		return maxf(1.2, p_world.y - _boss_origin().y + 0.55)
	return 2.0


func _sync_aura_to_pelvis() -> void:
	var center := _boss_origin() + Vector3.UP * _live_body_height()
	if _light:
		_light.global_position = center
	if _aura_embers:
		_aura_embers.global_position = center


func _build_vfx() -> void:
	_light = OmniLight3D.new()
	_light.top_level = true
	_light.light_color = Color(1.0, 0.70, 0.16, 1.0)
	_light.omni_range = 13.0
	_light.omni_attenuation = 1.25
	_light.hide()
	add_child(_light)

	var ember_mesh := BoxMesh.new()
	ember_mesh.size = Vector3(0.045, 0.14, 0.045)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.vertex_color_use_as_albedo = true
	ember_mesh.material = ember_mat

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.94, 0.55, 1.0))
	grad.add_point(0.45, Color(1.0, 0.46, 0.06, 0.90))
	grad.set_color(grad.get_point_count() - 1, Color(0.86, 0.12, 0.02, 0.0))

	_aura_embers = CPUParticles3D.new()
	_aura_embers.top_level = true
	_aura_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_embers.emitting = false
	_aura_embers.amount = 64
	_aura_embers.lifetime = 0.85
	_aura_embers.randomness = 0.85
	_aura_embers.mesh = ember_mesh
	_aura_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_aura_embers.emission_box_extents = Vector3(1.5, 1.15, 0.8)
	_aura_embers.direction = Vector3(0.0, 1.0, 0.0)
	_aura_embers.spread = 20.0
	_aura_embers.gravity = Vector3(0.0, 4.4, 0.0)
	_aura_embers.initial_velocity_min = 1.8
	_aura_embers.initial_velocity_max = 5.0
	_aura_embers.scale_amount_min = 0.35
	_aura_embers.scale_amount_max = 0.85
	_aura_embers.color_ramp = grad
	add_child(_aura_embers)

	# 2 vòng xoáy lửa vàng hút tụ lực vào ngực lúc gồng chữ X + co gối.
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.90
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 8
	_coil_mat = StandardMaterial3D.new()
	_coil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_coil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_coil_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_coil_mat.albedo_color = Color(1.0, 0.72, 0.16, 0.75)
	_coil_ring_a = _make_vfx_mesh(ring_mesh, _coil_mat)
	_coil_ring_b = _make_vfx_mesh(ring_mesh, _coil_mat)

	# Cột lửa vàng Super Saiyan + 2 vòng sóng xung kích xuyên suốt (không che trắng màn hình như quả cầu đặc!).
	_burst_mat = StandardMaterial3D.new()
	_burst_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_burst_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_burst_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_burst_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_burst_mat.albedo_color = Color(1.0, 0.68, 0.14, 0.44)

	var pillar := CylinderMesh.new()
	pillar.top_radius = 1.05
	pillar.bottom_radius = 0.85
	pillar.height = 18.0
	pillar.radial_segments = 20
	pillar.cap_top = false
	pillar.cap_bottom = false
	_burst_pillar = _make_vfx_mesh(pillar, _burst_mat)

	var ring_v := TorusMesh.new()
	ring_v.inner_radius = 0.86
	ring_v.outer_radius = 1.0
	ring_v.rings = 32
	ring_v.ring_segments = 8
	_burst_sphere = _make_vfx_mesh(ring_v, _burst_mat)

	var shock := TorusMesh.new()
	shock.inner_radius = 0.78
	shock.outer_radius = 1.0
	shock.rings = 32
	shock.ring_segments = 8
	_burst_ring = _make_vfx_mesh(shock, _burst_mat)


func _make_vfx_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.top_level = true
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)
	return node


func _update_coil_rings(u: float) -> void:
	var center := _boss_origin() + Vector3.UP * _live_body_height()
	var r1 := lerpf(3.4, 0.65, smoothstep(0.0, 1.0, u))
	var r2 := lerpf(2.8, 0.50, smoothstep(0.15, 1.0, u))
	_coil_mat.albedo_color = Color(1.0, lerpf(0.65, 0.96, u), lerpf(0.12, 0.62, u), smoothstep(0.0, 0.15, u) * 0.88)
	_coil_ring_a.global_position = center
	_coil_ring_a.rotation = Vector3(0.35 + u * 2.4, u * 9.0, 0.25)
	_coil_ring_a.scale = Vector3(r1, r1 * 0.35, r1)
	_coil_ring_a.show()
	_coil_ring_b.global_position = center
	_coil_ring_b.rotation = Vector3(-0.45 - u * 3.1, -u * 11.0, 0.55)
	_coil_ring_b.scale = Vector3(r2, r2 * 0.35, r2)
	_coil_ring_b.show()


func _hide_coil_rings() -> void:
	if _coil_ring_a:
		_coil_ring_a.hide()
	if _coil_ring_b:
		_coil_ring_b.hide()


func _trigger_burst_vfx() -> void:
	_burst_age = 0.0
	var center := _boss_origin() + Vector3.UP * _live_body_height()
	_burst_pillar.global_position = Vector3(center.x, _boss_origin().y + 8.5, center.z)
	_burst_sphere.global_position = center
	_burst_ring.global_position = center
	_burst_pillar.show()
	_burst_sphere.show()
	_burst_ring.show()
	_update_burst_vfx(0.0)


func _update_burst_vfx(delta: float) -> void:
	_burst_age += delta
	var t := clampf(_burst_age / 0.95, 0.0, 1.0)
	var expand := 1.0 - pow(1.0 - t, 2.8)
	var alpha := (1.0 - smoothstep(0.22, 1.0, t)) * 0.44
	_burst_mat.albedo_color = Color(1.0, lerpf(0.84, 0.42, t), lerpf(0.28, 0.04, t), alpha)
	var pr := lerpf(0.65, 2.8, expand)
	_burst_pillar.scale = Vector3(pr, 1.0, pr)
	_burst_pillar.rotation.y += delta * 4.5
	var sr := lerpf(1.0, 7.2, expand)
	_burst_sphere.rotation = Vector3(0.45, t * 4.0, 0.55)
	_burst_sphere.scale = Vector3(sr, lerpf(0.42, 0.14, t), sr)
	var rr := lerpf(1.2, 9.8, expand)
	_burst_ring.scale = Vector3(rr, lerpf(0.55, 0.14, t), rr)
	if t >= 1.0:
		_burst_age = -1.0
		_burst_pillar.hide()
		_burst_sphere.hide()
		_burst_ring.hide()


func _hide_temp_vfx() -> void:
	_hide_coil_rings()
	if _burst_pillar:
		_burst_pillar.hide()
	if _burst_sphere:
		_burst_sphere.hide()
	if _burst_ring:
		_burst_ring.hide()


func _boss_origin() -> Vector3:
	var boss := get_parent() as Node3D
	return boss.get_global_transform_interpolated().origin if boss else global_position


func _boss_forward() -> Vector3:
	var forward := base_rig.global_basis.z.slide(Vector3.UP) if base_rig else Vector3.BACK
	return forward.normalized() if forward.length_squared() > 0.01 else Vector3.BACK
