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

@export_group("Âm thanh")
@export_range(0.5, 8.0, 0.1) var footstep_stride_distance: float = 2.6

var pending_stun_duration: float = 2.0
var intro_base_offset: Vector3 = Vector3(3.8, 3.2, 7.6)
var death_base_offset: Vector3 = Vector3(4.4, 3.4, 7.4)

var _introduced: bool = false
var _death_emitted: bool = false
var _footstep_distance: float = 0.0
var _footstep_alt: bool = false

@onready var vfx: WindBearVfx = $WindBearVfx
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfxComponent") as ActionSfxComponent
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent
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
	WindBearDeathRig.install(_rig, _anim)
	if introduction != null and introduction.data != null:
		intro_base_offset = introduction.data.shot_offset
	if death_framing != null and death_framing.data != null:
		death_base_offset = death_framing.data.shot_offset
	vfx.setup(_rig, model)
	if hurtbox != null:
		hurtbox.hurt.connect(_on_hurt_sfx)
	call_deferred(&"_sync_initial_music")


func move_toward_direction(direction: Vector3, delta: float) -> void:
	super(direction, delta)
	if direction.length_squared() <= 0.001 or not is_on_floor() or is_dead():
		_footstep_distance = 0.0
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed <= 0.2:
		return
	_footstep_distance += horiz_speed * delta
	if _footstep_distance >= footstep_stride_distance:
		_footstep_distance = 0.0
		_footstep_alt = not _footstep_alt
		play_sfx(&"footstep_heavy_v1" if _footstep_alt else &"footstep_heavy_v2", 0.0, 0.0, 0.22)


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
		start_boss_music()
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
		stop_boss_music()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		set_physics_process(true)
		state_machine.transition_to(EnemyState.DEAD)
		return true
	start_boss_music()
	return super(move_id, viewer)


func play_sfx(event: StringName, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0) -> bool:
	if sfx == null:
		return false
	return sfx.play(event, volume_offset_db, pitch_offset, min_interval)


func play_sfx_at(event: StringName, world_pos: Vector3, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0) -> bool:
	if sfx == null:
		return false
	return sfx.play_at(event, world_pos, volume_offset_db, pitch_offset, min_interval)


func stop_sfx(event: StringName) -> void:
	if sfx != null:
		sfx.stop(event)


func stop_all_sfx() -> void:
	if sfx != null:
		sfx.stop_all()


func is_sfx_playing(event: StringName) -> bool:
	return sfx != null and sfx.is_playing_event(event)


func start_boss_music(fade_override: float = -1.0) -> bool:
	if boss_music == null:
		return false
	return boss_music.play_phase(0, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func stop_lab_move() -> void:
	stop_all_sfx()
	_footstep_distance = 0.0
	super()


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
	stop_all_sfx()
	_footstep_distance = 0.0
	cancel_introduction()
	if death_framing != null and death_framing.is_processing():
		death_framing.cancel_playback()
	_introduced = false
	_death_emitted = false
	super()


func _on_died() -> void:
	stop_boss_music()
	_area_speed_factors.clear()
	_area_speed_factor = 1.0
	_death_emitted = false
	state_machine.transition_to(EnemyState.DEAD)


func _sync_initial_music() -> void:
	if not is_inside_tree() or process_mode == Node.PROCESS_MODE_DISABLED or is_dead() or is_dormant() or not has_target():
		return
	start_boss_music()


func _on_target_changed(new_target: Node3D) -> void:
	if new_target is Player and not is_dead() and not is_dormant():
		start_boss_music()


func _on_target_entered(body: Node3D) -> void:
	super(body)
	if not is_dead() and not is_dormant():
		start_boss_music()


func _on_hurt_sfx(_info: DamageInfo, damage: int) -> void:
	if damage > 0 and not is_dead():
		play_sfx(&"hit_spirit", 0.0, 0.0, 0.20)


func _on_reset_visuals() -> void:
	if vfx != null:
		vfx.reset_visuals()


func apply_preview_materials(visual_root: Node3D) -> void:
	var preview_vfx := WindBearVfx.new()
	preview_vfx._prepare_rig_materials(visual_root)
	preview_vfx.free()
