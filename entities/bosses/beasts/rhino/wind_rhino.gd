class_name WindRhino
extends WindBeastBoss
## Tier 1 Mini-Boss Map Gió — PHONG TÊ CỔ ĐẠI (Zephyrion).
## Boss đầu tiên của Map Gió với vòng lặp ngắn gọn, rõ nhịp:
## - Mở màn zoom cận cảnh gầm `shout` phát sóng âm -> lập tức húc đòn đầu tiên
## - Duy nhất 1 đòn húc phản lực gió (mũi khoan 3 lớp + trail gió động nhiều tầng)
## - Nghỉ 2.0 giây đi bộ thường về phía player giữa mỗi lần húc
## - Mỗi lần húc giảm 0.1s thời gian charging cảnh báo (1.0s -> tối thiểu 0.6s)
## - Va tường bật lùi, chạy `Get_Hit` + chờ 0.5s, nổ gió 0 sát thương tại điểm va
## - Chết zoom cận cảnh chạy `Dead`, giữ xác có collision 3.0s sau khi hết clip rồi tan thành tia sáng xanh-trắng bay lên trời.

const MOVE_INTRO_PREVIEW := &"intro_preview"
const MOVE_STUN_PREVIEW := &"stun_preview"
const MOVE_DEATH_PREVIEW := &"death_preview"

@export var auto_introduction: bool = true
@export_range(0.1, 1.0, 0.05) var true_death_time_scale: float = 0.5

var charge_count: int = 0
var pending_stun_extra_wait: float = 0.5
var intro_base_offset: Vector3 = Vector3(3.6, 3.0, 7.2)
var death_base_offset: Vector3 = Vector3(4.2, 3.3, 6.8)

var _introduced: bool = false
var _death_emitted: bool = false

@onready var vfx: WindRhinoVfx = $WindRhinoVfx
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfxComponent") as ActionSfxComponent
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent
@onready var introduction: CameraCutscene = $Introduction
@onready var death_framing: CameraCutscene = $DeathFraming


func _ready() -> void:
	super()
	if _anim.has_animation(&"Eats"):
		_anim.get_animation(&"Eats").loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [&"Attack", &"shout", &"Get_Hit", &"Dead"]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_NONE
	if introduction != null and introduction.data != null:
		intro_base_offset = introduction.data.shot_offset
	if death_framing != null and death_framing.data != null:
		death_base_offset = death_framing.data.shot_offset
	vfx.setup(_rig, model)
	call_deferred(&"_sync_initial_music")


func intro_pending() -> bool:
	return auto_introduction and not _introduced and not _preview_active and has_target()


func mark_introduced() -> void:
	_introduced = true


func cancel_introduction() -> void:
	if introduction != null and introduction.is_processing():
		introduction.cancel_playback()


func get_rest_walk_duration() -> float:
	if beast_data != null:
		return maxf(beast_data.rest_walk_duration, 0.1)
	return 2.0


func get_corpse_solid_duration() -> float:
	if beast_data != null:
		return maxf(beast_data.corpse_solid_duration, 0.0)
	return 3.0


func get_corpse_dissolve_duration() -> float:
	if beast_data != null:
		return maxf(beast_data.corpse_dissolve_duration, 0.25)
	return 1.6


## Tính thời gian charging cảnh báo cho lần húc hiện tại (1.0s -> giảm 0.1s/lần -> tối thiểu 0.6s).
func get_charge_anticipation_time(skill: WindBeastSkill) -> float:
	if skill == null:
		return 1.0
	var reduction := float(charge_count) * maxf(skill.anticipation_reduction_per_charge, 0.0)
	var floor_time := clampf(skill.anticipation_min_time, 0.15, skill.anticipation_time)
	return maxf(skill.anticipation_time - reduction, floor_time)


func record_charge_completed() -> void:
	if not _preview_active:
		charge_count += 1


func begin_charge_attack() -> bool:
	var charge := find_skill(&"gale_charge")
	if charge == null and wildlife != null and not wildlife.skills.is_empty():
		charge = wildlife.skills[0] as WindBeastSkill
	if charge == null:
		return false
	begin_skill(charge)
	return true


func resolve_viewer_player() -> Player:
	if target is Player and is_instance_valid(target):
		return target as Player
	var players := get_tree().get_nodes_in_group(&"player")
	for node: Node in players:
		if node is Player and is_instance_valid(node):
			return node as Player
	return null


## Tính offset đặt camera cận cảnh trước mặt 3/4 Tê Giác và dò tường để không bị kẹt ngoài vách phòng.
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
			var safe_pos := look_origin + dir * maxf(hit_dist - 0.65, 2.2)
			best_offset = safe_pos - global_position
	return best_offset


func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = [{&"id": MOVE_INTRO_PREVIEW, &"title": "Intro gầm mở màn"}]
	moves.append_array(super())
	moves.append({&"id": MOVE_STUN_PREVIEW, &"title": "Va tường bật lùi"})
	moves.append({&"id": MOVE_DEATH_PREVIEW, &"title": "Chết & tan biến"})
	return moves


func play_lab_move(move_id: StringName, viewer: Node3D) -> bool:
	if move_id == MOVE_INTRO_PREVIEW:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		set_physics_process(true)
		state_machine.transition_to(&"RhinoIntro")
		return true
	if move_id == MOVE_STUN_PREVIEW:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		pending_stun_extra_wait = 0.5
		velocity = -forward_flat() * 6.8
		set_physics_process(true)
		state_machine.transition_to(&"RhinoStunned")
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


func enter_wall_stun(extra_wait: float) -> void:
	pending_stun_extra_wait = maxf(extra_wait, 0.0)
	state_machine.transition_to(&"RhinoStunned")


func finish_stun() -> void:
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


func play_sfx(event: StringName, volume_offset_db: float = 0.0) -> bool:
	if sfx == null:
		return false
	return sfx.play(event, volume_offset_db)


func stop_sfx(event: StringName) -> void:
	if sfx != null:
		sfx.stop(event)


func stop_all_sfx() -> void:
	if sfx != null:
		sfx.stop_all()


func start_boss_music(fade_override: float = -1.0) -> bool:
	if boss_music == null:
		return false
	return boss_music.play_phase(0, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func stop_lab_move() -> void:
	stop_all_sfx()
	super()


func reset_combat() -> void:
	stop_all_sfx()
	cancel_introduction()
	if death_framing != null and death_framing.is_processing():
		death_framing.cancel_playback()
	charge_count = 0
	_introduced = false
	_death_emitted = false
	super()


func _on_died() -> void:
	stop_boss_music()
	_area_speed_factors.clear()
	_area_speed_factor = 1.0
	_death_emitted = false
	# Ghi đè Enemy._on_died để giữ khung hình zoom animation `Dead` trọn vẹn trước khi Encounter mở cửa & rơi chìa.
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


func _on_reset_visuals() -> void:
	if vfx != null:
		vfx.reset_visuals()


func apply_preview_materials(visual_root: Node3D) -> void:
	var preview_vfx := WindRhinoVfx.new()
	preview_vfx._prepare_rig_materials(visual_root)
	preview_vfx.free()
