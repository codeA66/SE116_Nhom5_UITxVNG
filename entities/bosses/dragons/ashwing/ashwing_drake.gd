class_name AshwingDrake
extends PreviewFireBoss
## Boss Rồng Gió Ashwing: collider ôm sát xương thực, gió đẩy hướng tâm khi cất/hạ cánh, mở màn, Phase 1 5 đòn và chuyển pha 2.

signal preview_finished

const LOOP_CLIPS: Array[StringName] = [&"idle", &"walk", &"fly"]
const DEATH_MOVE_ID: StringName = &"p2_petrify_death"
const DEATH_MOVE_TITLE: String = "P2 · Chết hóa đá"
const PHASE2_DATA_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const PHASE2_FIELD_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_field.gd")
const PHASE1_STATES: Array[StringName] = [
	&"AshwingCastPortal",
	&"AshwingCastTornadoes",
	&"AshwingBiteCone",
	&"AshwingBeamSplit",
	&"AshwingWingBolt",
]
const PHASE1_MOVE_TO_STATE := {
	&"p1_portal_rain": &"AshwingCastPortal",
	&"p1_tornado_ring": &"AshwingCastTornadoes",
	&"p1_bite_cone": &"AshwingBiteCone",
	&"p1_beam_split": &"AshwingBeamSplit",
	&"p1_wing_bolt": &"AshwingWingBolt",
}
const PHASE1_MOVE_TITLES := {
	&"p1_portal_rain": "P1 · Cổng trời mưa orb (5s)",
	&"p1_tornado_ring": "P1 · 15 Lốc xoáy gió",
	&"p1_bite_cone": "P1 · Ngoạm sóng gió hình nón",
	&"p1_beam_split": "P1 · Beam gió & 8 orb xoáy (4+4)",
	&"p1_wing_bolt": "P1 · Lùi rìa bắn tia gió nổ tường",
}
const PHASE2_MOVE_TO_STATE := {
	&"p2_merging_tornadoes": &"AshwingP2Tornadoes",
	&"p2_sweep_beam": &"AshwingP2SweepBeam",
	&"p2_portal_prison": &"AshwingP2PortalPrison",
	&"p2_tri_wing_laser": &"AshwingP2TriLaser",
	&"p2_spirit_weapons": &"AshwingP2SpiritWeapons",
	&"p2_tail_rasenshuriken": &"AshwingP2TailShuriken",
}
const PHASE2_MOVE_TITLES := {
	&"p2_merging_tornadoes": "P2 · 4 Lốc hợp thể & 8 Lưỡi gió",
	&"p2_sweep_beam": "P2 · Beam 3 đợt & 10 Orb",
	&"p2_portal_prison": "P2 · Cổng trời 1.2x & Hộp giam lục giác",
	&"p2_tri_wing_laser": "P2 · Tia laser cánh nảy tường 3 lần",
	&"p2_spirit_weapons": "P2 · Sương gió ~ & 4 Thần khí",
	&"p2_tail_rasenshuriken": "P2 · Đuôi Rasenshuriken (4 phát)",
}
const PHASE2_CYCLE_FIRST: Array[StringName] = [
	&"AshwingP2Tornadoes",
	&"AshwingP2SweepBeam",
	&"AshwingP2PortalPrison",
	&"AshwingP2TriLaser",
	&"AshwingP2SpiritWeapons",
	&"AshwingP2TailShuriken",
]
const PHASE2_CYCLE_REPEAT: Array[StringName] = [
	&"AshwingP2Tornadoes",
	&"AshwingP2SweepBeam",
	&"AshwingP2PortalPrison",
	&"AshwingP2TriLaser",
	&"AshwingP2SpiritWeapons",
]

@export var intro_data: AshwingIntroData
@export var wing_gust_data: AshwingWingGustData
@export var cyclone_data: AshwingCycloneData
@export var phase1_data: AshwingPhase1Data
@export var phase2_data: PHASE2_DATA_SCRIPT

var encounter_complete: bool = false
var _skeleton: Skeleton3D
var _last_phase1_move: StringName = &""
var _preview_move: StringName = &""
var _phase2_seq_idx: int = 0
var _airborne: bool = false
var _saved_invulnerable_before_air: bool = false
var _phase_two_transforming: bool = false
var _petrified: bool = false
var _preview_death: bool = false
var _loot_drop: LootDropComponent

@onready var body_colliders: AshwingBodyColliders = $BodyColliders
@onready var wing_gust: AshwingWingGust = $WingGust
@onready var intro: AshwingIntro = $Intro
@onready var cyclone_surge: AshwingCycloneSurge = $CycloneSurge
@onready var wind_field: AshwingWindField = $WindField
@onready var phase2_field: PHASE2_FIELD_SCRIPT = get_node_or_null("Phase2Field") as PHASE2_FIELD_SCRIPT
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfxComponent") as ActionSfxComponent
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent
@onready var damage_cracks: BossDamageCracksComponent = get_node_or_null(^"BossDamageCracks") as BossDamageCracksComponent


func _ready() -> void:
	super()
	_configure_clip_loops()
	if phase1_data == null:
		phase1_data = AshwingPhase1Data.new()
	if phase2_data == null:
		phase2_data = PHASE2_DATA_SCRIPT.new()
	if health != null:
		health.max_health = maxi(phase1_data.phase1_max_health, 1)
		health.heal_full()
	# Ngắt hiệu ứng co biến mất & rơi đồ sớm từ scene quái gốc để Phase 1 -> 2 không bị tàng hình và chỉ rơi loot sau khi hóa đá Phase 2.
	var death_fx := get_node_or_null("DeathEffectComponent") as DeathEffectComponent
	if death_fx != null and health != null and health.died.is_connected(death_fx._on_died):
		health.died.disconnect(death_fx._on_died)
	_loot_drop = get_node_or_null("LootDropComponent") as LootDropComponent
	if _loot_drop != null and health != null and health.died.is_connected(_loot_drop._on_died):
		health.died.disconnect(_loot_drop._on_died)
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi != null:
			# Giữ margin lớn để rồng không bị frustum-cull khi clip landing/fly nâng root lên cao khỏi AABB tĩnh.
			mi.extra_cull_margin = 12.0
	if body_colliders != null:
		body_colliders.setup(self)
	if wing_gust != null:
		wing_gust.setup(self, wing_gust_data)
	if intro != null:
		intro.setup(self, intro_data)
	cyclone_surge.setup(self, _skeleton, cyclone_data)
	if not cyclone_surge.phase_surge_started.is_connected(_on_phase_surge_started):
		cyclone_surge.phase_surge_started.connect(_on_phase_surge_started)
	if not cyclone_surge.phase_reset.is_connected(_on_phase_reset):
		cyclone_surge.phase_reset.connect(_on_phase_reset)
	if wind_field != null:
		wind_field.setup(self, phase1_data)
	if phase2_field != null:
		phase2_field.setup(self, wind_field, phase2_data)
	# Chốt sẵn tư thế idle ở frame 0 để rồng không bao giờ hiện T-pose kể cả khi tạm dừng xử lý trước trận.
	if _anim != null and _anim.has_animation(&"idle"):
		_anim.play(&"idle", 0.0)
		_anim.advance(0.0)
	died.connect(_on_drake_died)
	call_deferred(&"_sync_initial_music")


func play_introduction(viewer: Player) -> void:
	start_boss_music(0)
	if intro != null:
		intro.play_for(viewer)


func cancel_introduction() -> void:
	if intro != null:
		intro.cancel_playback()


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


func start_boss_music(phase_index: int = 0, fade_override: float = -1.0) -> bool:
	if boss_music == null:
		return false
	return boss_music.play_phase(phase_index, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func cancel_phase1_attacks(reset_auto_tail: bool = false) -> void:
	_preview_move = &""
	if _anim != null:
		_anim.speed_scale = 1.0
	if wind_field != null:
		wind_field.clear_all()
	if phase2_field != null:
		phase2_field.clear_all(reset_auto_tail)
	stop_all_sfx()


func reset_combat(reset_phase: bool = true) -> void:
	stop_all_sfx()
	cancel_introduction()
	if wing_gust != null:
		wing_gust.stop()
	set_airborne(false)
	model.position = Vector3.ZERO
	model.scale = Vector3.ONE
	model.visible = true
	if _flash_tween:
		_flash_tween.kill()
	_set_overlay(null)
	_preview_death = false
	_petrified = false
	_phase_two_transforming = false
	encounter_complete = false
	external_forces_enabled = true
	if _anim != null:
		_anim.speed_scale = 1.0
	cancel_phase1_attacks(reset_phase)
	if cyclone_surge != null:
		cyclone_surge.clear_petrification()
	if body_colliders != null:
		body_colliders.restore_live_mode()
	if hurtbox != null:
		hurtbox.invulnerable = false
		hurtbox.set_deferred(&"monitorable", true)
	set_dormant(false)
	set_physics_process(true)
	if wind_field != null and wind_field.arena_center != Vector3.ZERO:
		if global_position.distance_to(wind_field.arena_center) > wind_field.wall_radius - 0.8:
			global_position = wind_field.clamp_to_arena(global_position, 1.4)
	if state_machine != null and state_machine.current_state != null and state_machine.current_state.name != &"Idle":
		state_machine.transition_to(&"Idle")
	if reset_phase:
		_phase2_seq_idx = 0
		cyclone_surge.reset()
		if health != null and phase1_data != null:
			health.max_health = maxi(phase1_data.phase1_max_health, 1)
			health.heal_full()
	elif health != null:
		var hp_cap := phase2_data.phase2_max_health if is_phase_two() else phase1_data.phase1_max_health
		health.max_health = maxi(hp_cap, 1)
		health.heal_full()
	if damage_cracks != null:
		damage_cracks.set_phase_index(1 if is_phase_two() else 0)


func is_petrified() -> bool:
	return _petrified


func is_previewing_death() -> bool:
	return _preview_death


func play_petrify_death_preview(viewer: Node3D) -> void:
	reset_combat(false)
	stop_boss_music()
	_preview_move = DEATH_MOVE_ID
	_preview_death = true
	encounter_complete = false
	target = viewer
	set_physics_process(true)
	if wind_field != null:
		wind_field.ensure_arena_bounds()
	state_machine.transition_to(&"AshwingP2Death")


func mark_petrified_complete() -> void:
	_petrified = true
	if damage_cracks != null:
		damage_cracks.set_suppressed(true)
	_phase_two_transforming = false
	set_physics_process(false)
	set_dormant(true)
	if _preview_death:
		_preview_death = false
		_preview_move = &""
		target = null
		preview_finished.emit()
		return
	_preview_move = &""
	if _loot_drop != null:
		_loot_drop._on_died()
	died.emit(self)


func get_skeleton() -> Skeleton3D:
	return _skeleton


func is_phase_two() -> bool:
	return cyclone_surge != null and cyclone_surge.is_phase_two()


func is_airborne() -> bool:
	return _airborne


func set_airborne(active: bool) -> void:
	if _airborne == active:
		return
	_airborne = active
	if active:
		if hurtbox != null:
			_saved_invulnerable_before_air = hurtbox.invulnerable
			hurtbox.invulnerable = true
	else:
		if hurtbox != null:
			hurtbox.invulnerable = _saved_invulnerable_before_air


func is_previewing_move() -> bool:
	return not _preview_move.is_empty()


func play_phase1_move(id: StringName, viewer: Node3D) -> void:
	if not PHASE1_MOVE_TO_STATE.has(id):
		return
	reset_combat(false)
	start_boss_music(1 if is_phase_two() else 0)
	_preview_move = id
	target = viewer
	set_physics_process(true)
	if wind_field != null:
		wind_field.ensure_arena_bounds()
	if is_instance_valid(viewer) and id != &"p1_wing_bolt":
		var dir := (viewer.global_position - global_position).slide(Vector3.UP)
		if dir.length_squared() > 0.01:
			face_instantly(dir.normalized())
	var target_state: StringName = PHASE1_MOVE_TO_STATE[id]
	state_machine.transition_to(target_state)


func play_phase2_move(id: StringName, viewer: Node3D) -> void:
	if not PHASE2_MOVE_TO_STATE.has(id):
		return
	reset_combat(false)
	if id == &"p2_tail_rasenshuriken" and not is_phase_two():
		cyclone_surge.activate_instant_phase_two()
	start_boss_music(1 if is_phase_two() else 0)
	_preview_move = id
	target = viewer
	set_physics_process(true)
	if wind_field != null:
		wind_field.ensure_arena_bounds()
	if is_instance_valid(viewer) and id != &"p2_tri_wing_laser" and id != &"p2_tail_rasenshuriken":
		var dir := (viewer.global_position - global_position).slide(Vector3.UP)
		if dir.length_squared() > 0.01:
			face_instantly(dir.normalized())
	var target_state: StringName = PHASE2_MOVE_TO_STATE[id]
	state_machine.transition_to(target_state)


func finish_phase2_move() -> void:
	finish_phase1_move()


func choose_phase2_move() -> StringName:
	var seq := PHASE2_CYCLE_REPEAT if (phase2_field != null and phase2_field.is_autonomous_tail_enabled()) else PHASE2_CYCLE_FIRST
	var picked: StringName = seq[_phase2_seq_idx % seq.size()]
	_phase2_seq_idx = (_phase2_seq_idx + 1) % seq.size()
	return picked


func choose_phase1_move() -> StringName:
	var pool: Array[StringName] = []
	for state_name: StringName in PHASE1_STATES:
		if state_name != _last_phase1_move:
			pool.append(state_name)
	if pool.is_empty():
		pool = PHASE1_STATES.duplicate()
	var picked := pool[_rng.randi_range(0, pool.size() - 1)]
	_last_phase1_move = picked
	return picked


func finish_phase1_move() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if not _preview_move.is_empty():
		_preview_move = &""
		target = null
		set_physics_process(false)
		state_machine.transition_to(&"Idle")
		play_anim(&"Idle")
		preview_finished.emit()
		return
	if is_phase_two():
		state_machine.transition_to(&"AshwingPhase2Advance")
		return
	state_machine.transition_to(chase_state)


func restore_move_speed() -> void:
	if movement != null and _base_move_speed > 0.0:
		movement.max_speed = _base_move_speed


func turn_toward_target(delta: float, weight: float = 1.0) -> void:
	if not is_instance_valid(target):
		return
	var dir := (target.global_position - global_position).slide(Vector3.UP)
	if dir.length_squared() < 0.005:
		return
	var target_yaw := atan2(dir.x, dir.z)
	var rate := (phase1_data.turn_speed if phase1_data != null else 2.8) * weight
	model.rotation.y = rotate_toward(model.rotation.y, target_yaw, rate * delta)


func get_mouth_charge_position() -> Vector3:
	var head_pos := get_bone_world_position(&"head")
	var socket_pos := get_bone_world_position(&"breath_socket")
	var fwd := get_facing_direction()
	var right := Vector3.UP.cross(fwd).normalized()
	return socket_pos - right * (socket_pos - head_pos).dot(right) + fwd * 0.18


## Lấy điểm chính giữa hàm rồng (khử lệch ngang của breath_socket) để beam bám khít miệng.
func get_mouth_beam_origin() -> Vector3:
	var head_pos := get_bone_world_position(&"head")
	var jaw_pos := get_bone_world_position(&"jaw")
	var socket_pos := get_bone_world_position(&"breath_socket")
	var raw := jaw_pos.lerp(socket_pos, 0.72)
	var fwd := get_facing_direction()
	var right := Vector3.UP.cross(fwd).normalized()
	var lat := (raw - head_pos).dot(right)
	return raw - right * lat


func get_bone_world_position(bone_name: StringName) -> Vector3:
	if _skeleton == null:
		return global_position
	var idx: int = _skeleton.find_bone(bone_name)
	if idx < 0:
		return global_position
	# Tránh ghi đè global pose của SkeletonModifier3D (đuôi 360°) khi đang uốn đuôi.
	if phase2_field == null or phase2_field.tail_rig == null or not phase2_field.tail_rig.active:
		_skeleton.force_update_all_bone_transforms()
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(idx).origin


func _on_hurt(info: DamageInfo, damage_taken: int) -> void:
	if _phase_two_transforming or _petrified or encounter_complete:
		return
	super(info, damage_taken)


func _on_died() -> void:
	if _phase_two_transforming or encounter_complete or _petrified:
		return
	if _flash_tween:
		_flash_tween.kill()
	_set_overlay(null)
	if damage_cracks != null:
		damage_cracks.set_suppressed(true)
	_area_speed_factors.clear()
	_area_speed_factor = 1.0
	if not is_phase_two():
		_phase_two_transforming = true
		_phase2_seq_idx = 0
		if health != null and phase2_data != null:
			health.max_health = maxi(phase2_data.phase2_max_health, 1)
			health.heal_full()
		state_machine.transition_to(&"AshwingPhaseTransition")
		return
	encounter_complete = true
	_preview_death = false
	stop_boss_music()
	state_machine.transition_to(&"AshwingP2Death")


func _on_drake_died(_enemy: Enemy) -> void:
	cancel_phase1_attacks()
	stop_boss_music()
	if wing_gust != null:
		wing_gust.stop()


func _sync_initial_music() -> void:
	if not is_inside_tree() or process_mode == Node.PROCESS_MODE_DISABLED or is_dead() or _petrified or is_dormant() or not has_target():
		return
	start_boss_music(1 if is_phase_two() else 0)


func _on_target_changed(new_target: Node3D) -> void:
	if new_target is Player and not is_dead() and not _petrified and not encounter_complete and not is_dormant():
		start_boss_music(1 if is_phase_two() else 0)


func _on_target_entered(body: Node3D) -> void:
	super(body)
	if not is_dead() and not _petrified and not encounter_complete and not is_dormant():
		start_boss_music(1 if is_phase_two() else 0)


func _on_phase_surge_started() -> void:
	if not _petrified and not encounter_complete and not _preview_death:
		start_boss_music(1)
	if damage_cracks != null:
		damage_cracks.set_phase_index(1)


func _on_phase_reset() -> void:
	if boss_music != null and boss_music.is_playing_music() and not _petrified and not encounter_complete and not _preview_death:
		start_boss_music(0, 0.8)
	if damage_cracks != null:
		damage_cracks.set_phase_index(1 if is_phase_two() else 0)


func _configure_clip_loops() -> void:
	if _anim == null:
		return
	for clip_name: StringName in _anim.get_animation_list():
		var anim: Animation = _anim.get_animation(clip_name)
		if anim == null:
			continue
		anim.loop_mode = Animation.LOOP_LINEAR if clip_name in LOOP_CLIPS else Animation.LOOP_NONE
