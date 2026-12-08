class_name WindBear
extends WindBeastBoss
## Tier 2 Mini-Boss Map Gió — VÂN HÙNG LINH THỦ (Kazekuma).
## Mở màn zoom camera gầm `Bear_Buff` tạo sóng âm nhẹ, chưởng gió móng vuốt 2 nhịp,
## gầm bão Fujin giữ tư thế gầm mỗi 0.8s, nhảy mây giáng thế không tỏa slash,
## chết zoom camera chạy `Bear_Death` rồi tan biến mở cổng.

const MOVE_WAKE_INTRO := &"wake_intro"
const MOVE_STUN_PREVIEW := &"stun_preview"
const MOVE_DEATH_PREVIEW := &"death_preview"

@export var auto_introduction: bool = true
@export_range(0.1, 1.0, 0.05) var true_death_time_scale: float = 0.55

var pending_stun_duration: float = 2.0
var intro_base_offset: Vector3 = Vector3(3.8, 3.2, 7.6)
var death_base_offset: Vector3 = Vector3(4.4, 3.4, 7.4)

var _introduced: bool = false
var _death_emitted: bool = false

@onready var vfx: WindBearVfx = $WindBearVfx
@onready var introduction: CameraCutscene = $Introduction
@onready var death_framing: CameraCutscene = $DeathFraming


func _ready() -> void:
	super()
	for clip: StringName in [&"Bear_Idle", &"Bear_IdleCombat", &"Bear_WalkForward", &"Bear_RunForward",
			&"Bear_Sit", &"Bear_Sleep", &"Bear_StunnedLoop"]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [&"Bear_Attack1", &"Bear_Attack2", &"Bear_Attack3", &"Bear_Attack5",
			&"Bear_Buff", &"Bear_Jump", &"Bear_Jump_Notransform", &"Bear_GetHitFromFront", &"Bear_Death"]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_NONE
	if introduction != null and introduction.data != null:
		intro_base_offset = introduction.data.shot_offset
	if death_framing != null and death_framing.data != null:
		death_base_offset = death_framing.data.shot_offset
	vfx.setup(_rig, model)


func intro_pending() -> bool:
	return auto_introduction and not _introduced and not _preview_active and has_target()


func alert_pending() -> bool:
	return intro_pending()


func mark_introduced() -> void:
	_introduced = true


func cancel_introduction() -> void:
	if introduction != null and introduction.is_processing():
		introduction.cancel_playback()


func resolve_viewer_player() -> Player:
	if target is Player and is_instance_valid(target):
		return target as Player
	var players := get_tree().get_nodes_in_group(&"player")
	for node: Node in players:
		if node is Player and is_instance_valid(node):
			return node as Player
	return null


## Đặt camera cận cảnh 3/4 trước mặt Gấu và dò tường tránh kẹt vách phòng.
func compute_clear_camera_offset(base_offset: Vector3, look_height: float) -> Vector3:
	var forward := forward_flat()
	var right := Vector3.UP.cross(forward).normalized()
	var look_origin := global_position + Vector3.UP * look_height
	var space := get_world_3d().direct_space_state if is_inside_tree() else null

	var best_offset := right * base_offset.x + Vector3.UP * base_offset.y + forward * base_offset.z
	if space == null:
		return best_offset

	var candidates: Array[Vector3] = [
		right * base_offset.x + Vector3.UP * base_offset.y + forward * base_offset.z,
		-right * base_offset.x + Vector3.UP * base_offset.y + forward * base_offset.z,
		Vector3.UP * (base_offset.y + 1.2) + forward * base_offset.z,
	]
	var best_clearance := -1.0
	for cand: Vector3 in candidates:
		var query := PhysicsRayQueryParameters3D.create(look_origin, global_position + cand, 1)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return cand
		var hit_dist := look_origin.distance_to(hit["position"])
		if hit_dist > best_clearance:
			best_clearance = hit_dist
			var dir := (global_position + cand - look_origin).normalized()
			var safe_pos := look_origin + dir * maxf(hit_dist - 0.65, 2.4)
			best_offset = safe_pos - global_position
	return best_offset


func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = [{&"id": MOVE_WAKE_INTRO, &"title": "Intro gầm mở màn"}]
	moves.append_array(super())
	moves.append({&"id": MOVE_STUN_PREVIEW, &"title": "Choáng suy yếu"})
	moves.append({&"id": MOVE_DEATH_PREVIEW, &"title": "Chết & tan biến"})
	return moves


func play_lab_move(move_id: StringName, viewer: Node3D) -> bool:
	if move_id == MOVE_WAKE_INTRO:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		if is_instance_valid(viewer):
			var d := (viewer.global_position - global_position).slide(Vector3.UP)
			if d.length_squared() > 0.001:
				face_instantly(d.normalized())
		set_physics_process(true)
		state_machine.transition_to(&"BearWakeIntro")
		return true
	if move_id == MOVE_STUN_PREVIEW:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		pending_stun_duration = 2.2
		set_physics_process(true)
		state_machine.transition_to(&"BearStunned")
		return true
	if move_id == MOVE_DEATH_PREVIEW:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		set_physics_process(true)
		state_machine.transition_to(EnemyState.DEAD)
		return true
	return super(move_id, viewer)


func enter_stun(duration: float) -> void:
	pending_stun_duration = maxf(duration, 0.5)
	state_machine.transition_to(&"BearStunned")


func finish_special_state() -> void:
	if _preview_active:
		complete_skill(null, true, true)
		return
	state_machine.transition_to(chase_state if has_target() else &"Idle")


func notify_death_presented() -> void:
	if _preview_active or _death_emitted:
		return
	_death_emitted = true
	died.emit(self)


func finish_death_preview() -> void:
	if not _preview_active:
		return
	vfx.reset_visuals()
	set_dormant(false)
	complete_skill(null, true, true)


func reset_combat() -> void:
	cancel_introduction()
	if death_framing != null and death_framing.is_processing():
		death_framing.cancel_playback()
	_introduced = false
	_death_emitted = false
	super()


func _on_died() -> void:
	_area_speed_factors.clear()
	_area_speed_factor = 1.0
	_death_emitted = false
	state_machine.transition_to(EnemyState.DEAD)


func _on_reset_visuals() -> void:
	if vfx != null:
		vfx.reset_visuals()


func apply_preview_materials(visual_root: Node3D) -> void:
	var preview_vfx := WindBearVfx.new()
	preview_vfx._prepare_rig_materials(visual_root)
	preview_vfx.free()
