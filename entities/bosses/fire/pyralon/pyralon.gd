class_name Pyralon
extends PreviewFireBoss

signal preview_finished
signal phase_three_changed(active: bool)

const SLAM := &"axe_slam"
const SLAM_P2 := &"axe_slam_p2"
const REAR := &"axe_sweep"
const BARRAGE := &"wing_barrage"
const BARRAGE_P2 := &"wing_barrage_p2"
const COMMAND := &"axe_command"
const SKY_DIVE := &"sky_dive"
const RESONANCE_SLAM := &"resonance_slam"
const P3_FEATHER_STORM := &"p3_feather_storm"
const P3_CRIMSON_GRID := &"p3_crimson_grid"
const P3_SOLAR_SWOOP := &"p3_solar_swoop"
const P3_CYCLE := &"p3_full_cycle"
const CYCLE := &"pyralon_cycle"
const CYCLE_P2 := &"pyralon_p2_combo"
const MOVE_TITLES := {
	SLAM: "Bổ rìu, vòng lông và khe nứt",
	REAR: "Xoay chém lửa",
	BARRAGE: "Mưa lông",
	COMMAND: "Hiệu lệnh lông vàng",
	SKY_DIVE: "P2 · Oanh kích thiên thạch (5 đợt)",
	RESONANCE_SLAM: "P2 · Giậm rìu chấn động & Domino",
	SLAM_P2: "P2 · Bổ rìu lông đỏ & Cổng Xích",
	BARRAGE_P2: "P2 · Mưa lông đỏ 5s & Bứng lông bắn lại",
	CYCLE_P2: "P2 · Combo Sky Dive -> Resonance",
	P3_FEATHER_STORM: "P3 · Đòn 1: Mưa lông vàng 6s",
	P3_CRIMSON_GRID: "P3 · Đòn 2: Lưới lông đỏ bát giác",
	P3_SOLAR_SWOOP: "P3 · Đòn 3: Lao chéo & 4 đợt lướt lửa",
	P3_CYCLE: "P3 · Vòng lặp đầy đủ Phase 3",
	CYCLE: "Chạy cả chuỗi chiêu",
}

@export var p3_move_states: Array[StringName] = [&"PyralonP3FeatherStorm", &"PyralonP3CrimsonGrid", &"PyralonP3SolarSwoop"]

var profile: PyralonData
var rear_check_pending: bool = false
var encounter_complete: bool = false
var _phase_two_started: bool = false
var _phase_three_started: bool = false
var _p3_move_index: int = 0
var _p3_skip_opening_coil: bool = false
var _next_move := SLAM
var _preview := &""
var _airborne := false
var _was_invulnerable := false
var _body_home: Vector3
var _hurt_home: Vector3
var _floor_snap: float

@onready var pose: PyralonRig = $RigControl
@onready var field: PyralonField = $Field
@onready var phase: PyralonPhase = $Phase
@onready var phase_three: PyralonPhaseThree = $PhaseThree
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfxComponent") as ActionSfxComponent
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent
@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _hurt_shape: CollisionShape3D = $HurtboxComponent/CollisionShape3D
@onready var _attack_shape: CollisionShape3D = $Model/Hitbox/CollisionShape3D


func _ready() -> void:
	profile = data as PyralonData
	super()
	_body_home = _body_shape.position
	_hurt_home = _hurt_shape.position
	_floor_snap = floor_snap_length
	_attack_shape.shape = _attack_shape.shape.duplicate()
	pose.setup(self)
	field.setup(self)
	phase.transform_duration = profile.transform_duration
	died.connect(_clear_after_death)
	call_deferred(&"_sync_initial_music")


## Trả về tâm mặt sàn đấu trường Pyralon trong scene hiện tại (hỗ trợ cả pyralon_arena.tscn và fire_pyralon_lab.tscn).
func get_p3_arena_center() -> Vector3:
	var root := _find_arena_root()
	if root != null:
		var arena_model := root.find_child("ArenaModel", true, false) as Node3D
		if arena_model != null:
			var center_probe := Vector3(arena_model.global_position.x, global_position.y, arena_model.global_position.z)
			return field.floor_at(center_probe) if field != null else center_probe
	var fallback := Vector3(0.0, global_position.y, 0.0)
	return field.floor_at(fallback) if field != null else fallback


## Trả về hướng ngang cố định nhìn thẳng ra cánh cổng phòng boss (+Z).
func get_p3_gate_facing() -> Vector3:
	var center := get_p3_arena_center()
	var root := _find_arena_root()
	if root != null:
		var gate: Node3D = root.get_node_or_null(^"EntryGate") as Node3D
		if gate == null:
			gate = root.find_child("EntryGateVisual", true, false) as Node3D
		if gate != null:
			var dir := (gate.global_position - center).slide(Vector3.UP)
			if dir.length_squared() > 0.01:
				return dir.normalized()
	return Vector3.BACK


## Khóa hướng mặt Pyralon về phía cánh cổng phòng boss trong suốt Phase 3.
func lock_p3_gate_facing() -> void:
	face_instantly(get_p3_gate_facing())


func _find_arena_root() -> Node:
	var cur := get_parent()
	while cur != null:
		if cur.get_node_or_null(^"Architecture/ArenaModel") != null or cur.get_node_or_null(^"EntryGate") != null:
			return cur
		cur = cur.get_parent()
	return get_parent()


func set_air_pose(active: bool) -> void:
	var offset := pose.displacement() if active else Vector3.ZERO
	_body_shape.position = _body_home + global_basis.inverse() * offset
	_hurt_shape.position = _hurt_home + hurtbox.global_basis.inverse() * offset
	if active == _airborne:
		return
	_airborne = active
	if active:
		# Giữ gốc ở sàn; floor snap sẽ kéo gốc xuống nếu collider đã bay lên cùng rig.
		floor_snap_length = 0.0
		_was_invulnerable = hurtbox.invulnerable
		hurtbox.invulnerable = true
	else:
		floor_snap_length = _floor_snap
		hurtbox.invulnerable = _was_invulnerable


func update_axe_hit(strike: FireBossStrike, time: float) -> void:
	strike.update_hitbox(hitbox, time, 1.0)
	if hitbox.is_active():
		_attack_shape.position = hitbox.to_local(pose.axe_edge())


func player_speed() -> float:
	var player := target as Character
	return player.movement.max_speed if player and player.movement else 6.0


func is_phase_two() -> bool:
	return phase != null and phase.is_in_phase_two


func is_phase_three() -> bool:
	return phase_three != null and phase_three.is_in_phase_three


func notify_phase_three_changed(active: bool) -> void:
	phase_three_changed.emit(active)


func get_active_preview_id() -> StringName:
	return _preview


func end_move_preview() -> void:
	_end_preview()


func get_p3_move_index() -> int:
	return _p3_move_index


func get_current_p3_move_state() -> StringName:
	if p3_move_states.is_empty():
		return &"PyralonP3FeatherStorm"
	return p3_move_states[posmod(_p3_move_index, p3_move_states.size())]


func launch_next_p3_move() -> void:
	if not p3_move_states.is_empty():
		_p3_move_index = (_p3_move_index + 1) % p3_move_states.size()
	var next_state := get_current_p3_move_state()
	state_machine.transition_to(next_state if state_machine.has_state(next_state) else &"PyralonP3FeatherStorm")


func mark_p3_skip_opening_coil(skip: bool) -> void:
	_p3_skip_opening_coil = skip


func consume_p3_skip_opening_coil() -> bool:
	var skip := _p3_skip_opening_coil
	_p3_skip_opening_coil = false
	return skip


func play_move(id: StringName, viewer: Node3D) -> void:
	restore_preview()
	_preview = id
	target = viewer
	set_physics_process(true)
	if id == P3_FEATHER_STORM:
		_enter_p3_move_preview(&"PyralonP3FeatherStorm")
		return
	if id == P3_CRIMSON_GRID:
		_enter_p3_move_preview(&"PyralonP3CrimsonGrid")
		return
	if id == P3_SOLAR_SWOOP:
		_enter_p3_move_preview(&"PyralonP3SolarSwoop")
		return
	if id == P3_CYCLE:
		_preview = &""
		_phase_two_started = true
		_phase_three_started = true
		_p3_move_index = 0
		_p3_skip_opening_coil = false
		if phase_three:
			phase_three.set_phase_three_form(false)
		if phase:
			phase.show_phase_two_form(true)
		health.max_health = maxi(1, profile.phase_three_health) if profile else 1500
		health.heal_full()
		start_boss_music(2)
		face_instantly((viewer.global_position - global_position).slide(Vector3.UP).normalized())
		state_machine.transition_to(&"PyralonP3Transform")
		return
	_next_move = SKY_DIVE if id == CYCLE_P2 else SLAM
	var is_p2_move := id in [SKY_DIVE, RESONANCE_SLAM, SLAM_P2, BARRAGE_P2, CYCLE_P2]
	if is_p2_move and phase:
		phase.show_phase_two_form(true)
	start_boss_music(1 if (is_p2_move or is_phase_two()) else 0)
	if id == COMMAND and field.gold_count() == 0:
		var preview_gold := maxi(0, profile.command_preview_gold_count)
		if preview_gold > 0:
			for landing: Vector3 in field.gold_spots(preview_gold):
				field.drop_gold(global_position + Vector3.UP * 2.3, landing)
	elif id == RESONANCE_SLAM and field.gold_count() == 0:
		var resonance_gold := maxi(0, profile.sky_dive_final_gold_count)
		if resonance_gold > 0:
			field.scatter_gold_ring(global_position, resonance_gold)
	if id != REAR:
		face_instantly((viewer.global_position - global_position).slide(Vector3.UP).normalized())
	var first_id := id
	if id == CYCLE:
		first_id = SLAM
	elif id == CYCLE_P2:
		first_id = SKY_DIVE
	elif id == SLAM_P2:
		first_id = SLAM
	elif id == BARRAGE_P2:
		first_id = BARRAGE
	begin_skill(_get_move(first_id))


func _enter_p3_move_preview(state_name: StringName) -> void:
	_phase_two_started = true
	_phase_three_started = true
	_p3_skip_opening_coil = false
	if phase_three:
		phase_three.set_phase_three_form(true, true)
	start_boss_music(2)
	global_position = get_p3_arena_center()
	reset_physics_interpolation()
	lock_p3_gate_facing()
	state_machine.transition_to(state_name)


func is_previewing() -> bool:
	return not _preview.is_empty()


func reset_combat() -> void:
	var was_previewing := is_previewing()
	_preview = &""
	_next_move = SLAM
	_phase_three_started = false
	_p3_move_index = 0
	_p3_skip_opening_coil = false
	rear_check_pending = false
	if phase:
		phase.cancel_preview()
	if phase_three:
		phase_three.cancel_preview()
		phase_three.set_phase_three_form(false)
	restore_preview()
	if was_previewing or pending_skill:
		state_machine.transition_to(&"Idle")
	pending_skill = null
	for skill: EnemySkillData in wildlife.skills:
		_cooldowns[skill.skill_id] = 0.0
	_cleanup_p3_grid()
	field.clear()
	if sfx != null:
		sfx.stop_all()
	_sync_initial_music()


func start_boss_music(phase_index: int = -1, fade_override: float = -1.0) -> bool:
	if boss_music == null:
		return false
	var target_phase := phase_index if phase_index >= 0 else (2 if is_phase_three() else (1 if is_phase_two() else 0))
	return boss_music.play_phase(target_phase, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func play_sfx(event_name: StringName, volume_offset_db: float = 0.0, pitch_scale: float = 1.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	if sfx == null:
		return false
	return sfx.play(event_name, volume_offset_db, pitch_scale - 1.0, min_interval, randomize_pitch)


func play_sfx_at(event_name: StringName, world_pos: Vector3, volume_offset_db: float = 0.0, pitch_scale: float = 1.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	if sfx == null:
		return false
	return sfx.play_at(event_name, world_pos, volume_offset_db, pitch_scale - 1.0, min_interval, randomize_pitch)


func stop_sfx(event_name: StringName) -> void:
	if sfx != null:
		sfx.stop(event_name)


func body_set_collision(active: bool) -> void:
	_body_shape.set_deferred(&"disabled", not active)
	hurtbox.set_deferred(&"monitorable", active)


func restore_preview() -> void:
	var death_framing := get_node_or_null("DeathFraming") as CameraCutscene
	if death_framing and death_framing.is_processing():
		death_framing.cancel_playback()
	animation_player().speed_scale = 1.0
	set_air_pose(false)
	var visual := get_node_or_null("Model/Visual") as Node3D
	if visual:
		visual.position = Vector3.ZERO
	if sfx != null:
		sfx.stop_all()
	body_set_collision(true)
	if not encounter_complete:
		return
	encounter_complete = false
	_phase_three_started = phase_three != null and phase_three.is_in_phase_three
	_p3_move_index = 0
	_p3_skip_opening_coil = false
	_phase_two_started = phase != null and phase.is_in_phase_two
	set_dormant(false)
	hurtbox.invulnerable = false
	model.show()
	if _phase_three_started:
		health.max_health = profile.phase_three_health
	elif phase and phase.is_in_phase_two:
		health.max_health = profile.phase_two_health
	else:
		health.max_health = profile.max_health
	health.heal_full()
	external_forces_enabled = true
	set_physics_process(true)
	state_machine.transition_to(&"Idle")


func try_rear_slash() -> bool:
	if not has_target() or not _target_behind():
		return false
	begin_skill(_get_move(REAR))
	return true


func begin_immediate_sky_dive() -> void:
	# Ngay sau khi chuyển Phase 2: bay thẳng lên trời dùng Sky Dive không đi bộ, không xoay người!
	_next_move = SKY_DIVE
	rear_check_pending = false
	var sky_skill := _get_move(SKY_DIVE)
	if sky_skill:
		begin_skill(sky_skill)
	else:
		state_machine.transition_to(chase_state)


func try_next_move() -> bool:
	if not has_target():
		return false
	if _next_move == COMMAND and field.gold_count() == 0:
		_next_move = SKY_DIVE if (phase and phase.is_in_phase_two) else SLAM
		if _preview == CYCLE:
			_end_preview()
			return true
	var skill := _get_move(_next_move)
	if skill == null:
		return false
	# Ra chiêu lần lượt đúng thứ tự ngay sau nhịp chờ 1s (không bị kẹt đứng chờ cooldown riêng dài của từng chiêu),
	# chỉ giữ kiểm tra tầm đánh để chim bước lại gần khi player đứng ngoài tầm bổ rìu.
	var dist := distance_to_target()
	if not is_previewing() and (dist < skill.minimum_range or dist > skill.maximum_range):
		return false
	face_instantly((target.global_position - global_position).slide(Vector3.UP).normalized())
	begin_skill(skill)
	return true


func finish_move(skill: EnemySkillData) -> void:
	complete_skill(skill, true)
	if is_previewing():
		var cycle_done := (_preview == CYCLE and skill.skill_id == COMMAND) or (_preview == CYCLE_P2 and skill.skill_id == RESONANCE_SLAM)
		if (_preview != CYCLE and _preview != CYCLE_P2) or cycle_done:
			_end_preview()
			return
	# Vòng lặp Phase 2: chạy combo mới (SKY_DIVE -> RESONANCE_SLAM) rồi chạy trọn bộ chiêu cũ (SLAM -> BARRAGE -> COMMAND) rồi lặp lại combo mới!
	match skill.skill_id:
		SKY_DIVE:
			_next_move = RESONANCE_SLAM
			rear_check_pending = false
		RESONANCE_SLAM:
			_next_move = SLAM
			rear_check_pending = true
		SLAM:
			_next_move = BARRAGE
			rear_check_pending = true
		REAR:
			rear_check_pending = false
		BARRAGE:
			_next_move = COMMAND
			rear_check_pending = true
		COMMAND:
			_next_move = SKY_DIVE if (phase and phase.is_in_phase_two) else SLAM
			rear_check_pending = true
	state_machine.transition_to(chase_state)


func _get_move(id: StringName) -> EnemySkillData:
	for skill: EnemySkillData in wildlife.skills:
		if skill.skill_id == id:
			return skill
	return null


func _target_behind() -> bool:
	if not has_target():
		return false
	var to_target := (target.global_position - global_position).slide(Vector3.UP)
	var back := -get_facing_direction().slide(Vector3.UP).normalized()
	var right := Vector3.UP.cross(back).normalized()
	# Vùng hộp chữ nhật dài & rộng phía sau lưng giúp Pyralon vẫn phát hiện để xoay chém kể cả khi player đứng xa hoặc lệch sang 2 bên.
	var behind_dist := to_target.dot(back)
	var side_dist := absf(to_target.dot(right))
	return behind_dist >= profile.rear_min_back_offset and behind_dist <= profile.rear_detect_length and side_dist <= profile.rear_detect_half_width


func _end_preview() -> void:
	_preview = &""
	state_machine.transition_to(&"Idle")
	preview_finished.emit()


func _on_died() -> void:
	if not _phase_two_started and not _phase_three_started and phase and not phase.is_in_phase_two:
		_phase_two_started = true
		_next_move = SKY_DIVE
		rear_check_pending = false
		field.clear()
		health.max_health = profile.phase_two_health
		health.heal_full()
		state_machine.transition_to(&"PyralonTransformation")
		return
	if not _phase_three_started and state_machine.has_state(&"PyralonP3Transform"):
		_phase_three_started = true
		_p3_move_index = 0
		_p3_skip_opening_coil = false
		rear_check_pending = false
		field.clear()
		health.max_health = maxi(1, profile.phase_three_health) if profile else 1500
		health.heal_full()
		state_machine.transition_to(&"PyralonP3Transform")
		return
	state_machine.transition_to(&"PyralonTrueDeath")


func _clear_after_death(_enemy: Enemy) -> void:
	_cleanup_p3_grid()
	field.clear()
	if sfx != null:
		sfx.stop_all()


func _cleanup_p3_grid() -> void:
	if state_machine != null:
		for st_name: String in ["PyralonP3CrimsonGrid", "PyralonP3SolarSwoop"]:
			var st_node := state_machine.get_node_or_null(NodePath(st_name))
			if st_node != null and st_node.has_method(&"cleanup_immediate"):
				st_node.call(&"cleanup_immediate")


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
