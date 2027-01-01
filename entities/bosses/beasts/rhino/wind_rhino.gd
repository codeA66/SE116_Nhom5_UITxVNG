class_name WindRhino
extends WindBeastBoss
## Tier 1 Mini-Boss Map Gió — PHONG TÊ CỔ ĐẠI (Zephyhorn).
## Hệ thống 3 pha (3000 máu, cấu hình qua WindRhinoPhaseData):
## - Pha 1 (3000 -> 2001): nhịp gốc, không phá cột
## - Pha 2 (2000 -> 1001): gầm đẩy lùi xa (không zoom, không khóa player), tăng tốc & giảm charge/stun/nghỉ, húc vỡ cột
## - Pha 3 (1000 -> 0): tua ngược hồi phục cột vỡ rồi gầm đẩy lùi xa, đổi VFX + cơ thể sang tông đỏ, tiếp tục tăng nhịp.

## Hướng húc vừa chốt, từ đây tới hết cú húc không đổi nữa (đấu trường online gửi hướng này cho máy khác)
@warning_ignore("unused_signal")
signal charge_aimed(direction: Vector3)

const MOVE_INTRO_PREVIEW := &"intro_preview"
const MOVE_PHASE2_ROAR_PREVIEW := &"phase2_roar_preview"
const MOVE_PHASE3_ROAR_PREVIEW := &"phase3_roar_preview"
const MOVE_PHASE3_CHARGE_PREVIEW := &"phase3_charge_preview"
const MOVE_STUN_PREVIEW := &"stun_preview"
const MOVE_DEATH_PREVIEW := &"death_preview"

@export var auto_introduction: bool = true
@export_range(0.1, 1.0, 0.05) var true_death_time_scale: float = 0.5
@export var phases: Array[WindRhinoPhaseData] = []

var charge_count: int = 0
var pending_stun_extra_wait: float = 0.5
var current_phase_index: int = 0
var intro_base_offset: Vector3 = Vector3(3.6, 3.0, 7.2)
var death_base_offset: Vector3 = Vector3(4.2, 3.3, 6.8)

var _introduced: bool = false
var _death_emitted: bool = false
var _pending_phase_index: int = -1

@onready var vfx: WindRhinoVfx = $WindRhinoVfx
@onready var pillars: RhinoPillarController = get_node_or_null(^"RhinoPillarController") as RhinoPillarController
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
	apply_current_phase_visuals()
	if health != null and not health.health_changed.is_connected(_on_health_changed):
		health.health_changed.connect(_on_health_changed)
	call_deferred(&"_bind_arena_pillars")
	call_deferred(&"_sync_initial_music")


func intro_pending() -> bool:
	return auto_introduction and not _introduced and not _preview_active and has_target()


func mark_introduced() -> void:
	_introduced = true


func cancel_introduction() -> void:
	if introduction != null and introduction.is_processing():
		introduction.cancel_playback()


func get_active_phase() -> WindRhinoPhaseData:
	if phases.is_empty():
		return null
	var idx := clampi(current_phase_index, 0, phases.size() - 1)
	return phases[idx]


func get_rest_walk_duration() -> float:
	var phase := get_active_phase()
	if phase != null:
		return maxf(phase.rest_walk_duration, 0.1)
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


## Tính thời gian charging cảnh báo cho lần húc hiện tại theo thông số pha hiện hành.
func get_charge_anticipation_time(skill: WindBeastSkill) -> float:
	var phase := get_active_phase()
	if phase != null:
		var phase_reduction := float(charge_count) * maxf(phase.anticipation_reduction_per_charge, 0.0)
		var phase_floor := clampf(phase.anticipation_min_time, 0.15, phase.anticipation_time)
		return maxf(phase.anticipation_time - phase_reduction, phase_floor)
	if skill == null:
		return 1.0
	var reduction := float(charge_count) * maxf(skill.anticipation_reduction_per_charge, 0.0)
	var floor_time := clampf(skill.anticipation_min_time, 0.15, skill.anticipation_time)
	return maxf(skill.anticipation_time - reduction, floor_time)


## Báo trước xong rồi còn nán lại bao lâu mới lao, hướng húc đã chốt từ trước (đấu trường online chờ tin tới máy bạn)
func get_charge_launch_delay() -> float:
	return 0.0


func get_charge_move_speed(skill: WindBeastSkill) -> float:
	var phase := get_active_phase()
	if phase != null:
		return maxf(phase.move_speed, 5.0)
	return skill.move_speed if skill != null else 17.0


## Vệt báo trước dài bao nhiêu
func get_lane_length(skill: WindBeastSkill, _direction: Vector3) -> float:
	return skill.move_distance


func get_wall_hit_extra_wait(skill: WindBeastSkill) -> float:
	var phase := get_active_phase()
	if phase != null:
		return maxf(phase.wall_hit_extra_wait, 0.0)
	return maxf(skill.wall_hit_extra_wait, 0.0) if skill != null else 0.5


func get_stun_anim_speed() -> float:
	var phase := get_active_phase()
	if phase != null:
		return maxf(phase.stun_anim_speed, 0.5)
	return 1.0


func can_break_pillars() -> bool:
	var phase := get_active_phase()
	return phase != null and phase.can_break_pillars


## Trả mảng 4 màu: [telegraph_primary, telegraph_secondary, vfx_primary, vfx_core].
func get_charge_colors(skill: WindBeastSkill) -> Array[Color]:
	var phase := get_active_phase()
	if phase != null:
		return [phase.telegraph_primary, phase.telegraph_secondary, phase.vfx_primary, phase.vfx_core]
	var p := skill.vfx_color_primary if skill != null else Color(0.12, 0.92, 0.92, 1.0)
	var s := skill.vfx_color_secondary if skill != null else Color(0.88, 1.0, 0.99, 1.0)
	return [p, s, p, s]


func apply_current_phase_visuals() -> void:
	if vfx == null:
		return
	var phase := get_active_phase()
	if phase == null:
		vfx.reset_default_palette()
		return
	vfx.set_phase_palette(
		phase.vfx_primary,
		phase.vfx_core,
		phase.body_glow_color,
		phase.pennant_base_color,
		phase.pennant_glow_color
	)


## Đẩy lùi player ra xa không gây sát thương và không khóa quyền di chuyển (tự chặn tường qua WindReceiverComponent).
func push_player_away(radius: float, push_speed: float) -> bool:
	var viewer := resolve_viewer_player()
	if viewer == null or viewer.wind_receiver == null:
		return false
	var offset := (viewer.global_position - global_position).slide(Vector3.UP)
	if offset.length() > radius:
		return false
	var dir := offset.normalized() if offset.length_squared() > 0.0025 else forward_flat()
	if dir.is_zero_approx():
		dir = Vector3.BACK
	viewer.wind_receiver.clear_push()
	viewer.wind_receiver.push(dir * push_speed)
	return true


func has_pending_phase_transition() -> bool:
	return _pending_phase_index > current_phase_index


func consume_pending_phase_transition() -> bool:
	if _pending_phase_index <= current_phase_index or is_dead():
		return false
	var target_idx := _pending_phase_index
	_pending_phase_index = -1
	_enter_phase_transition(target_idx)
	return true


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
	var desired := right * base_offset.x + Vector3.UP * base_offset.y + forward * base_offset.z
	return CutsceneCameraWallGuard.resolve_clear_shot_offset(
		get_world_3d() if is_inside_tree() else null,
		global_position,
		desired,
		look_height,
		7.0,
		[get_rid()],
		2.4,
		0.65
	)


func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = [{&"id": MOVE_INTRO_PREVIEW, &"title": "Intro gầm mở màn"}]
	moves.append_array(super())
	moves.append({&"id": MOVE_PHASE2_ROAR_PREVIEW, &"title": "Gầm chuyển Pha 2 (đẩy lùi)"})
	moves.append({&"id": MOVE_PHASE3_ROAR_PREVIEW, &"title": "Gầm chuyển Pha 3 (tua cột + đỏ)"})
	moves.append({&"id": MOVE_PHASE3_CHARGE_PREVIEW, &"title": "Húc Pha 3 (tông đỏ)"})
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
	if move_id == MOVE_PHASE2_ROAR_PREVIEW:
		return _play_phase_roar_preview(1, viewer)
	if move_id == MOVE_PHASE3_ROAR_PREVIEW:
		return _play_phase_roar_preview(2, viewer)
	if move_id == MOVE_PHASE3_CHARGE_PREVIEW:
		stop_lab_move()
		start_boss_music()
		current_phase_index = mini(2, maxi(phases.size() - 1, 0))
		charge_count = 0
		apply_current_phase_visuals()
		return super(&"gale_charge", viewer)
	if move_id == MOVE_STUN_PREVIEW:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		pending_stun_extra_wait = get_wall_hit_extra_wait(find_skill(&"gale_charge"))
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
	current_phase_index = 0
	_pending_phase_index = -1
	_introduced = false
	_death_emitted = false
	if pillars != null:
		pillars.reset_all_immediate()
	super()
	apply_current_phase_visuals()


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
		apply_current_phase_visuals()


func _bind_arena_pillars() -> void:
	if pillars != null and is_inside_tree():
		pillars.bind_arena_pillars(self, home_position, 18.0)


func _on_health_changed(current: int, _maximum: int) -> void:
	if phases.is_empty() or health == null or health.is_dead() or is_dead() or _preview_active:
		return
	var cur_state_name := state_machine.current_state.name if state_machine.current_state != null else &""
	if cur_state_name == EnemyState.DEAD or cur_state_name == &"RhinoIntro" or cur_state_name == &"RhinoPhaseRoar":
		return
	var target_phase := _resolve_phase_for_hp(current)
	if target_phase <= current_phase_index:
		return
	# Đang lao húc hoặc phanh cuối cú lao (lựa chọn 2.A): chờ xong cú lao mới gầm chuyển pha.
	if cur_state_name == &"RhinoGaleCharge":
		var charge_state := state_machine.current_state
		if charge_state != null and charge_state.has_method(&"is_actively_charging") and bool(charge_state.call(&"is_actively_charging")):
			_pending_phase_index = maxi(_pending_phase_index, target_phase)
			return
	_enter_phase_transition(target_phase)


func _resolve_phase_for_hp(current_hp: int) -> int:
	var best := current_phase_index
	for i: int in phases.size():
		var p := phases[i]
		if p != null and current_hp <= p.enter_hp_threshold:
			best = maxi(best, i)
	return best


func _enter_phase_transition(target_idx: int) -> void:
	current_phase_index = clampi(target_idx, 0, maxi(phases.size() - 1, 0))
	_pending_phase_index = -1
	charge_count = 0
	state_machine.transition_to(&"RhinoPhaseRoar")


func _play_phase_roar_preview(phase_idx: int, viewer: Node3D) -> bool:
	stop_lab_move()
	start_boss_music()
	_preview_active = true
	_preview_saved_ai_target = target
	target = viewer
	current_phase_index = clampi(phase_idx, 0, maxi(phases.size() - 1, 0))
	charge_count = 0
	set_physics_process(true)
	state_machine.transition_to(&"RhinoPhaseRoar")
	return true


func apply_preview_materials(visual_root: Node3D) -> void:
	var preview_vfx := WindRhinoVfx.new()
	preview_vfx._prepare_rig_materials(visual_root)
	preview_vfx.free()
