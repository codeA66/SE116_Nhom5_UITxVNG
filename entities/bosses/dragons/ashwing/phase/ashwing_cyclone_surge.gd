class_name AshwingCycloneSurge
extends Node3D
## Điều phối chuyển pha 2 "Cyclone Surge" của Rồng Gió Ashwing:
## - 31 dải gió bám xương gọn mắt (ngực/sườn -> cổ -> sừng -> lưng -> 2 cánh trải đều từ gốc tới chóp & 4 luồng gió -> 2 chân -> đuôi).
## - Đồng bộ với AshwingCycloneBodyFx & tăng độ bung gió cánh khi đang bay (fly/takeoff/landing).

signal finished
signal phase_surge_started
signal phase_reset

const MOVE_ID: StringName = &"ashwing_cyclone_surge"
const MOVE_TITLE: String = "Chuyển pha 2 · Cyclone Surge"
const CLIP: StringName = &"attack_4"
const FLIGHT_CLIPS: Array[StringName] = [&"fly", &"takeoff", &"landing"]
const STREAM_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/shaders/ashwing_cyclone_stream.gdshader")
const GUIDES_PER_STREAM: int = 5
const STREAM_LIMIT: int = 40
const STRIP_STEPS: int = 24

var _actor: AshwingDrake
var _skeleton: Skeleton3D
var _animator: AnimationPlayer
var _data: AshwingCycloneData
var _camera: AshwingCycloneCamera
var _body_fx: AshwingCycloneBodyFx

var _previewing: bool = false
var _phase_two: bool = false
var _petrified: bool = false
var _camera_used: bool = false
var _env_triggered: bool = false
var _charge_sfx_played: bool = false
var _burst_sfx_played: bool = false
var _settle_sfx_played: bool = false
var _flight_blend: float = 0.0
var _last_effect_time: float = 0.0
var _chest: int = -1
var _chest_offset: Vector3 = Vector3(0.0, 3.42, 1.56)

var _bones: PackedInt32Array
var _anchors: PackedVector3Array
var _trailing: PackedVector3Array
var _params: PackedVector4Array
var _poses: Array[Transform3D] = []
var _widths: PackedFloat32Array
var _stream_meta: Array[Color] = []

var _streams: MeshInstance3D
var _stream_material: ShaderMaterial


func setup(actor: AshwingDrake, skeleton: Skeleton3D, cyclone_data: AshwingCycloneData = null) -> void:
	_actor = actor
	_skeleton = skeleton
	_data = cyclone_data if cyclone_data != null else AshwingCycloneData.new()
	_animator = actor.animation_player()
	_chest = _skeleton.find_bone(&"spine_03")
	if _chest >= 0:
		_chest_offset = _skeleton.get_bone_global_rest(_chest).affine_inverse() * Vector3(0.0, 3.42, 1.56)

	_poses.resize(_skeleton.get_bone_count())
	_params.resize(STREAM_LIMIT * GUIDES_PER_STREAM)

	_camera = AshwingCycloneCamera.new()
	_camera.name = &"CycloneCamera360"
	add_child(_camera)
	_camera.setup(_actor, _data)
	_camera.finished.connect(_on_camera_finished)

	_body_fx = AshwingCycloneBodyFx.new()
	_body_fx.name = &"CycloneBodyFx"
	add_child(_body_fx)
	_body_fx.setup(_actor, _skeleton, _data)

	_build_streams()
	_skeleton.skeleton_updated.connect(_on_skeleton_updated)
	_animator.animation_finished.connect(_on_clip_finished)
	set_process(false)


func preview(viewer: Player) -> bool:
	if _previewing or not is_instance_valid(viewer) or _animator == null or not _animator.has_animation(CLIP):
		return false
	reset()
	_actor.cancel_phase1_attacks()
	if _actor.state_machine != null and _actor.state_machine.current_state != null and _actor.state_machine.current_state.name != &"Idle":
		_actor.state_machine.transition_to(&"Idle")
	var clip_len := _animator.get_animation(CLIP).length
	_camera_used = _camera.start_for(viewer, clip_len)
	if not _camera_used:
		return false
	_previewing = true
	_actor.play_action(CLIP, 1.0, 0.1)
	_animator.speed_scale = 1.0
	_animator.seek(0.0, true)
	_update_effect(0.0, 0.0)
	set_process(true)
	return true


## Chuyển pha thực chiến từ Phase 1 sang Phase 2 (dùng camera nếu đang có Player & Camera3D, không chặn khi chạy headless).
func begin_combat_transition(viewer: Player = null) -> void:
	if _previewing or _animator == null or not _animator.has_animation(CLIP):
		_phase_two = true
		finished.emit()
		return
	reset()
	_actor.cancel_phase1_attacks()
	var clip_len := _animator.get_animation(CLIP).length
	_camera_used = is_instance_valid(viewer) and _camera.start_for(viewer, clip_len)
	_previewing = true
	_actor.play_action(CLIP, 1.0, 0.1)
	_animator.speed_scale = 1.0
	_animator.seek(0.0, true)
	_update_effect(0.0, 0.0)
	set_process(true)


func activate_instant_phase_two() -> void:
	clear_petrification()
	_previewing = false
	_phase_two = true
	_env_triggered = true
	_stream_material.set_shader_parameter(&"opacity_mult", 1.0)
	var time := _data.burst_time + _data.crawl_duration + 0.8
	_update_effect(time, 0.016)
	phase_surge_started.emit()
	set_process(true)


func apply_petrification(base_y: float, top_y: float, progress: float) -> void:
	_petrified = true
	_previewing = false
	var p := clampf(progress, 0.0, 1.0)
	if p >= 0.99:
		set_process(false)
	var stream_alpha := 1.0 - smoothstep(0.0, 0.45, p)
	_stream_material.set_shader_parameter(&"opacity_mult", stream_alpha)
	if stream_alpha <= 0.01 and _streams != null:
		_streams.hide()
	if _body_fx != null:
		_body_fx.apply_petrification(base_y, top_y, p)


func clear_petrification() -> void:
	_petrified = false
	if _stream_material != null:
		_stream_material.set_shader_parameter(&"opacity_mult", 1.0)
	if _body_fx != null:
		_body_fx.clear_petrification()


func cancel_preview() -> void:
	if not _previewing:
		return
	_previewing = false
	_charge_sfx_played = false
	_burst_sfx_played = false
	_settle_sfx_played = false
	if is_instance_valid(_actor):
		_actor.stop_sfx(&"cyclone_charge")
		_actor.stop_sfx(&"cyclone_burst")
		_actor.stop_sfx(&"cyclone_settle")
	_camera.cancel()
	if not _phase_two:
		_hide_effect()
	if _animator != null and _animator.current_animation == CLIP:
		_actor.play_anim(&"Idle")


func reset() -> void:
	cancel_preview()
	clear_petrification()
	var had_env := _env_triggered or _phase_two
	_phase_two = false
	_env_triggered = false
	_charge_sfx_played = false
	_burst_sfx_played = false
	_settle_sfx_played = false
	_camera_used = false
	_flight_blend = 0.0
	if is_instance_valid(_actor):
		_actor.stop_sfx(&"cyclone_charge")
		_actor.stop_sfx(&"cyclone_burst")
		_actor.stop_sfx(&"cyclone_settle")
	_hide_effect()
	if had_env:
		phase_reset.emit()
		if is_inside_tree():
			get_tree().call_group(&"wind_sanctuary_ambience", &"set_storm_tier", 0, 0.5)


func is_previewing() -> bool:
	return _previewing


func is_phase_two() -> bool:
	return _phase_two


func get_cumulative_orbit_deg() -> float:
	return _camera.cumulative_orbit_deg if _camera != null else 0.0


func is_body_phase_two_active() -> bool:
	return _body_fx != null and _body_fx.is_phase_two_applied()


func get_body_fx() -> AshwingCycloneBodyFx:
	return _body_fx


func _on_skeleton_updated() -> void:
	# Skeleton vẫn có thể phát tín hiệu trong lúc scene cũ đang rời cây.
	if not is_inside_tree() or not (_phase_two or _previewing) or _petrified:
		return
	if is_instance_valid(_actor) and is_instance_valid(_skeleton) and _skeleton.is_inside_tree():
		_update_effect(_last_effect_time, 0.0, true)


func _process(delta: float) -> void:
	if _petrified:
		return
	if not is_instance_valid(_actor) or not is_instance_valid(_skeleton):
		set_process(false)
		return
	var time := _data.burst_time + _data.crawl_duration + 0.8
	if _previewing and not _phase_two and _animator != null:
		time = _animator.current_animation_position
		if _camera_used:
			_camera.update_at(time)
	_update_effect(time, delta)


func _on_clip_finished(clip: StringName) -> void:
	if clip != CLIP or not _previewing:
		return
	_phase_two = true
	_actor.play_anim(&"Idle")
	if _camera_used:
		_camera.begin_finish_sequence()
	else:
		_previewing = false
		finished.emit()


func _on_camera_finished() -> void:
	_previewing = false
	finished.emit()


func _hide_effect() -> void:
	if _streams != null:
		_streams.hide()
	if _body_fx != null:
		_body_fx.hide_all()
	set_process(false)


func _update_effect(time: float, delta: float, pose_is_final: bool = false) -> void:
	_last_effect_time = time
	var opening := smoothstep(_data.charge_start, maxf(_data.charge_start + 0.05, _data.burst_time), time)
	var burst_age := time - _data.burst_time
	if _previewing and not _phase_two and is_instance_valid(_actor):
		if not _charge_sfx_played and time >= _data.charge_start and burst_age < 0.0:
			_charge_sfx_played = true
			_actor.play_sfx(&"cyclone_charge")
		if not _burst_sfx_played and burst_age >= 0.0:
			_burst_sfx_played = true
			_actor.stop_sfx(&"cyclone_charge")
			_actor.play_sfx(&"cyclone_burst")
	if burst_age >= 0.0 and not _env_triggered:
		_env_triggered = true
		phase_surge_started.emit()
		if is_inside_tree():
			get_tree().call_group(&"wind_sanctuary_ambience", &"set_storm_tier", 1, 2.2)
	var crawl := clampf(burst_age / maxf(_data.crawl_duration, 0.05), 0.0, 1.0) if burst_age >= 0.0 else 0.0
	if _previewing and not _phase_two and not _settle_sfx_played and crawl >= _data.tail_bloom_progress and is_instance_valid(_actor):
		_settle_sfx_played = true
		_actor.play_sfx(&"cyclone_settle")
	var pulse := exp(-4.8 * burst_age) if burst_age >= 0.0 else 0.0

	var tail_rig: AshwingP2TailRig = _actor.phase2_field.tail_rig if _actor.phase2_field != null else null
	var tail_override := tail_rig != null and tail_rig.active
	if not tail_override and not pose_is_final:
		_skeleton.force_update_all_bone_transforms()
	var rig_to_effect := global_transform.affine_inverse() * _skeleton.global_transform
	var chest_world := _skeleton.global_transform * (_skeleton.get_bone_global_pose(_chest) * _chest_offset) if _chest >= 0 else _actor.global_position + Vector3(0.0, 3.4, 0.8)

	var update_tail_pose := pose_is_final or not tail_override
	_body_fx.update_fx(rig_to_effect, chest_world, opening, burst_age, crawl, delta, update_tail_pose)

	_streams.visible = crawl > 0.001
	if not _streams.visible:
		return

	var target_flight := 1.0 if (_animator != null and _animator.is_playing() and _animator.current_animation in FLIGHT_CLIPS) else 0.0
	_flight_blend = move_toward(_flight_blend, target_flight, 4.5 * delta)

	if not update_tail_pose:
		return
	for bone: int in _poses.size():
		_poses[bone] = _skeleton.get_bone_global_pose(bone)
	for stream: int in _widths.size():
		var is_trail := _stream_meta[stream].b > 0.5
		for guide: int in GUIDES_PER_STREAM:
			var i := stream * GUIDES_PER_STREAM + guide
			var drift := _trailing[i]
			if is_trail and _flight_blend > 0.001:
				var frac := float(guide) / float(GUIDES_PER_STREAM - 1)
				drift = Vector3(drift.x * (1.0 + _flight_blend * 0.18), drift.y - _flight_blend * 0.45 * frac, drift.z * (1.0 + _flight_blend * 0.72))
			var point := rig_to_effect * (_poses[_bones[i]] * _anchors[i] + drift)
			_params[i] = Vector4(point.x, point.y, point.z, _widths[stream])
	_stream_material.set_shader_parameter(&"guides", _params)
	_stream_material.set_shader_parameter(&"crawl_progress", crawl)
	_stream_material.set_shader_parameter(&"surge", pulse)
	_stream_material.set_shader_parameter(&"flight_boost", _flight_blend)


func _build_streams() -> void:
	# 1. Hai bên sườn ngực (2 dải): giữ phần ngực giữa thoáng sạch cho lõi xoáy ức, không quấn rối chồng chéo.
	_add_torso_flank(1.0, 0.02)
	_add_torso_flank(-1.0, 0.03)

	# 2. Cổ xoắn kép gọn (2 dải — delay 0.10..0.12).
	_add_neck_helix(0.0, 0.10)
	_add_neck_helix(PI, 0.12)

	# 3. Dải gió vuốt ngược từ sừng đầu (2 dải — delay 0.22..0.23).
	_add_trail(&"head", 0.34, 1.55, 0.14, 0.22, Vector3(0.20, 0.24, -0.18))
	_add_trail(&"head", -0.34, 1.55, 0.14, 0.23, Vector3(-0.20, 0.24, -0.18))

	# 4. Sống lưng dọc bờm gai từ spine_03 ra sau (2 dải — delay 0.16..0.17).
	_add_dorsal_stream(1.0, 0.16)
	_add_dorsal_stream(-1.0, 0.17)

	# 5. Đôi cánh (14 dải = 7/cánh): mép trước -> giữa màng -> mép sau -> 4 luồng gió đều qua cả 4 nan cánh.
	_add_wing("_L", 1.0)
	_add_wing("_R", -1.0)

	# 6. Hai chân sau (4 dải = 2/chân).
	_add_leg("_L", 1.0)
	_add_leg("_R", -1.0)

	# 7. Đuôi xoắn kép & chóp đuôi (5 dải — delay 0.54..0.72): xoắn dọc tail_01..10 nuôi Đuôi Tam Kích.
	_add_tail_helix(0.0, 0.54)
	_add_tail_helix(PI, 0.56)
	_add_wrap(&"tail_04", 0.42, 0.40, 0.85, 0.45, 0.17, 0.60, 0.16)
	_add_wrap(&"tail_07", 0.32, 0.30, 0.78, -0.82, 0.15, 0.66, 0.16)
	_add_trail(&"tail_10", 0.18, 2.35, 0.22, 0.72)

	assert(_widths.size() <= STREAM_LIMIT, "Vượt quá giới hạn uniform STREAM_LIMIT")

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for stream: int in _widths.size():
		var meta: Color = _stream_meta[stream]
		for segment: int in STRIP_STEPS:
			for corner: Vector2 in corners:
				surface.set_color(meta)
				surface.set_uv(Vector2((segment + corner.x) / STRIP_STEPS, corner.y))
				surface.set_uv2(Vector2(stream, 0.0))
				surface.add_vertex(Vector3((segment + corner.x) / STRIP_STEPS, corner.y, 0.0))

	_stream_material = ShaderMaterial.new()
	_stream_material.shader = STREAM_SHADER
	_streams = MeshInstance3D.new()
	_streams.name = &"CycloneStreams"
	_streams.mesh = surface.commit()
	_streams.material_override = _stream_material
	_streams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streams.custom_aabb = AABB(Vector3(-18.0, -4.0, -20.0), Vector3(36.0, 22.0, 32.0))
	add_child(_streams)
	_streams.hide()


func _add_torso_flank(side: float, delay: float) -> void:
	_add_rig_stream(
		[&"spine_03", &"spine_02", &"spine_01", &"pelvis", &"tail_01"],
		PackedVector3Array([
			Vector3(side * 0.64, -0.08, 0.72),
			Vector3(side * 0.86, -0.02, 0.25),
			Vector3(side * 0.82, 0.02, -0.22),
			Vector3(side * 0.58, 0.06, -0.28),
			Vector3(side * 0.38, 0.12, 0.14),
		]),
		0.17, delay, 0.18
	)


func _add_neck_helix(phase: float, delay: float) -> void:
	var names: Array[StringName] = [&"neck_01", &"neck_02", &"neck_03", &"neck_04", &"neck_05"]
	var r := 0.40
	for i: int in GUIDES_PER_STREAM:
		var bone := _skeleton.find_bone(names[i])
		var a := phase + float(i) * (PI * 0.55)
		var local_off := Vector3(cos(a) * r, 0.0, sin(a) * r)
		_add_guide(bone, local_off)
		r -= 0.025
	_register_stream(0.15, delay, 0.17, false)


func _add_dorsal_stream(side: float, delay: float) -> void:
	_add_rig_stream(
		[&"spine_03", &"spine_02", &"spine_01", &"pelvis", &"tail_01"],
		PackedVector3Array([
			Vector3(side * 0.20, 0.08, -0.62),
			Vector3(side * 0.24, 0.06, -0.58),
			Vector3(side * 0.22, 0.04, -0.48),
			Vector3(side * 0.18, 0.04, -0.40),
			Vector3(side * 0.14, 0.04, -0.26),
		]),
		0.15, delay, 0.18
	)


func _add_wing(suffix: String, side: float) -> void:
	# 1. Mép trước liên tục qua đủ 5 xương từ bả vai tới chóp cánh (không nhảy cóc finger_01/02).
	_add_rig_stream(
		[StringName("upperarm" + suffix), StringName("forearm" + suffix), StringName("hand" + suffix), StringName("finger_01" + suffix), StringName("finger_02" + suffix)],
		PackedVector3Array([
			Vector3(0.0, 0.12, 0.10),
			Vector3(0.0, 0.12, 0.08),
			Vector3(0.0, 0.10, 0.06),
			Vector3(0.0, 0.08, 0.04),
			Vector3(0.0, 0.06, 0.02),
		]),
		0.21, 0.16, 0.22
	)
	# 2. Mạch giữa màng cánh theo local +Y giữa từng nan strut để giữ dáng phẳng khi vỗ cánh.
	_add_local_stream(
		[StringName("upperarm" + suffix), StringName("strut_a_01" + suffix), StringName("strut_b_01" + suffix), StringName("strut_c_01" + suffix), StringName("strut_d_01" + suffix)],
		PackedVector3Array([
			Vector3(0.0, 0.45, -0.12),
			Vector3(0.0, 0.44, 0.0),
			Vector3(0.0, 0.60, 0.0),
			Vector3(0.0, 0.50, 0.0),
			Vector3(0.0, 0.34, 0.0),
		]),
		0.17, 0.21, 0.22
	)
	# 3. Mép sau màng cánh chạy liền từ sườn lưng qua đủ 4 đầu nan strut_a..d_02.
	_add_rig_stream(
		[&"spine_02", StringName("strut_a_02" + suffix), StringName("strut_b_02" + suffix), StringName("strut_c_02" + suffix), StringName("strut_d_02" + suffix)],
		PackedVector3Array([Vector3(side * 0.72, 0.0, -0.28), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]),
		0.19, 0.25, 0.22
	)
	# 4..7. Bốn dải gió tuôn đều ra phía sau từ cả 4 đầu nan cánh (không dồn cục vào forearm/chóp).
	_add_trail(StringName("strut_a_02" + suffix), side * 0.22, 2.35, 0.17, 0.30)
	_add_trail(StringName("strut_b_02" + suffix), side * 0.36, 2.85, 0.20, 0.32)
	_add_trail(StringName("strut_c_02" + suffix), side * 0.50, 3.25, 0.22, 0.34)
	_add_trail(StringName("strut_d_02" + suffix), side * 0.64, 3.70, 0.25, 0.36)


func _add_leg(suffix: String, side: float) -> void:
	var thigh := StringName("thigh" + suffix)
	var calf := StringName("calf" + suffix)
	var foot := StringName("foot" + suffix)
	var toe := StringName("toe" + suffix)
	_add_wrap(foot, 0.30, 0.32, 0.42, -side * 0.8, 0.17, 0.48, 0.16)
	_add_rig_stream(
		[&"pelvis", thigh, calf, foot, toe],
		PackedVector3Array([
			Vector3(side * 0.56, -0.10, 0.24),
			Vector3(side * 0.40, 0.0, 0.36),
			Vector3(-side * 0.28, 0.0, 0.32),
			Vector3(side * 0.26, 0.0, 0.26),
			Vector3(0.0, 0.18, 0.16),
		]),
		0.19, 0.44, 0.20
	)


func _add_tail_helix(phase: float, delay: float) -> void:
	var names: Array[StringName] = [&"tail_01", &"tail_03", &"tail_05", &"tail_08", &"tail_10"]
	var radii := [0.46, 0.40, 0.34, 0.28, 0.24]
	for i: int in GUIDES_PER_STREAM:
		var bone := _skeleton.find_bone(names[i])
		var a := phase + float(i) * (PI * 0.65)
		_add_guide(bone, Vector3(cos(a) * radii[i], 0.0, sin(a) * radii[i]))
	_register_stream(0.18, delay, 0.22, false)


func _add_wrap(bone_name: StringName, width: float, depth: float, pitch: float, start_angle: float, ribbon_width: float, delay: float, duration: float) -> void:
	var bone := _skeleton.find_bone(bone_name)
	for i: int in GUIDES_PER_STREAM:
		var t := i / float(GUIDES_PER_STREAM - 1)
		var angle := start_angle + t * TAU * 0.94
		_add_guide(bone, Vector3(cos(angle) * width, (t - 0.5) * pitch, sin(angle) * depth))
	_register_stream(ribbon_width, delay, duration, false)


func _add_trail(bone_name: StringName, side: float, length: float, width: float, delay: float, anchor: Vector3 = Vector3.ZERO) -> void:
	var bone := _skeleton.find_bone(bone_name)
	var offset := _skeleton.get_bone_global_rest(bone).basis.inverse() * anchor
	for i: int in GUIDES_PER_STREAM:
		var t := i / float(GUIDES_PER_STREAM - 1)
		var drift := Vector3(side * t * 0.78, 0.24 * sin(t * PI), -length * t)
		_add_guide(bone, offset, drift)
	_register_stream(width, delay, 0.20, true)


func _add_local_stream(names: Array[StringName], local_offsets: PackedVector3Array, width: float, delay: float, duration: float) -> void:
	for i: int in GUIDES_PER_STREAM:
		var bone := _skeleton.find_bone(names[i])
		_add_guide(bone, local_offsets[i])
	_register_stream(width, delay, duration, false)


func _add_rig_stream(names: Array[StringName], offsets: PackedVector3Array, width: float, delay: float, duration: float) -> void:
	for i: int in GUIDES_PER_STREAM:
		var bone := _skeleton.find_bone(names[i])
		_add_guide(bone, _skeleton.get_bone_global_rest(bone).basis.inverse() * offsets[i])
	_register_stream(width, delay, duration, false)


func _add_guide(bone: int, offset: Vector3, drift: Vector3 = Vector3.ZERO) -> void:
	_bones.append(bone)
	_anchors.append(offset)
	_trailing.append(drift)


func _register_stream(ribbon_width: float, delay: float, duration: float, is_trail: bool) -> void:
	var seed_val := fmod(float(_widths.size()) * 0.37, 1.0)
	_widths.append(ribbon_width)
	_stream_meta.append(Color(delay, duration, 1.0 if is_trail else 0.0, seed_val))
