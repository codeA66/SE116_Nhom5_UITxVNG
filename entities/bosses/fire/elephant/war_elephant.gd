class_name WarElephant
extends PreviewFireBoss

@warning_ignore("unused_signal")
signal corpse_settled
@warning_ignore("unused_signal")
signal stomp_impacted(step_index: int, radius: float, triggers_pools: bool)
@warning_ignore("unused_signal")
signal wave_launched(wave_index: int, speed: float, max_range: float, half_angle_deg: float)
@warning_ignore("unused_signal")
signal dash_charge_ready(slash_index: int)
@warning_ignore("unused_signal")
signal dash_glint_flashed(slash_index: int)
@warning_ignore("unused_signal")
signal dash_slash_executed(slash_index: int, origin: Vector3, heading: Vector3)

const SLEEP := &"sleep"
const WAKE := &"wakeup"
const INTRO_FINISH := &"fight idle01"
const CHARGE_WINDUP_LIBRARY := &"elephant_charge"
const CHARGE_WINDUP := &"elephant_charge/trunk_windup"
const POSE_BLEND: float = 0.24
const WAKE_TURN := Vector2(0.34, 0.62)
const WAKE_STRETCH: float = 0.8

@export var auto_introduction: bool = true
@export var wake_distance: float = 9.0
@export var corpse_distance: float = 48.0
@export var corpse_size: Vector3 = Vector3(2.35, 1.15, 2.95)
@export var corpse_offset: Vector3 = Vector3(-0.43, 0.59, -0.16)
@export var trail_spacing: float = 0.94
@export var charge_stop_distance: float = 2.2
@export_range(0.1, 0.99, 0.01) var charge_player_speed_ratio: float = 0.78
@export_range(0.1, 1.0, 0.05) var true_death_time_scale: float = 0.5
@export_group("Phase 2")
@export var auto_phase_two: bool = true
@export var phase_two_health: int = 3600
@export var phase_two_sfx: ActionSfxSet = preload("res://resources/enemies/war_elephant/war_elephant_p2_sfx.tres")
@export var triple_stomp_data: ElephantTripleStompData = preload("res://resources/enemies/war_elephant/triple_stomp_phase_2.tres")
@export var dash_slash_data: ElephantDashSlashData = preload("res://resources/enemies/war_elephant/dash_slash_phase_2.tres")

var _introduced: bool
var _intro_stage: int
var _preview_intro: bool
var _skill_index: int
var _preview_skill: bool
var _phase_two_started: bool = false
var keep_test_corpse: bool

@onready var lava: ElephantLava = $Lava
@onready var coat: ElephantCoat = $Coat
@onready var phase: ElephantPhase = $Phase
@onready var introduction: CameraCutscene = $Introduction
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var attack_collision: CollisionShape3D = $Model/Hitbox/CollisionShape3D
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfxComponent") as ActionSfxComponent
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent


func _ready() -> void:
	super()
	_align_stationary_clips()
	_soften_wake_turn()
	_prepare_charge_windup()
	_anim.get_animation(SLEEP).loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [&"idle Trumped", &"run attack"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.get_animation(wildlife.death_animation).loop_mode = Animation.LOOP_NONE
	coat.setup(_rig.find_child("Skeleton3D", true, false) as Skeleton3D)
	introduction.shot_reached.connect(_wake)
	introduction.finished.connect(_finish_introduction)
	_anim.animation_finished.connect(_on_intro_clip_finished)
	body_collision.shape = body_collision.shape.duplicate()
	if attack_collision != null and attack_collision.shape != null:
		attack_collision.shape = attack_collision.shape.duplicate()
	if hurtbox != null:
		hurtbox.hurt.connect(_on_hurt_sfx)
	if phase != null and phase.has_signal(&"phase_changed"):
		phase.phase_changed.connect(_on_phase_changed)
	if state_machine != null:
		state_machine.state_changed.connect(_on_state_changed)
	call_deferred(&"_sync_initial_music")


func resists_knockback() -> bool:
	return true


func can_sleep_offscreen() -> bool:
	if _intro_stage > 0:
		return false
	if state_machine != null and state_machine.current_state != null and state_machine.current_state.name in [&"ElephantTransformation", &"ElephantTripleStomp", &"ElephantDashSlash", &"SkillAttack"]:
		return false
	if phase != null and phase.is_playing():
		return false
	if lava != null and lava.is_physics_processing():
		return false
	return super()


func alert_pending() -> bool:
	return auto_introduction and not _introduced and has_target() and distance_to_target() <= wake_distance


func begin_alert() -> float:
	play_introduction(target as Player)
	return introduction.data.travel_time + introduction.data.hold_time + introduction.data.return_time + 0.1


func choose_skill() -> EnemySkillData:
	if auto_introduction and not _introduced:
		return null
	var next := wildlife.skills[_skill_index]
	return next if skill_ready(next) else null


func is_in_phase_two() -> bool:
	return phase != null and phase.is_in_phase_two


func get_triple_stomp_data() -> ElephantTripleStompData:
	if triple_stomp_data != null:
		return triple_stomp_data
	return ElephantTripleStompData.new()


func get_dash_slash_data() -> ElephantDashSlashData:
	if dash_slash_data != null:
		return dash_slash_data
	return ElephantDashSlashData.new()


func begin_skill(skill: EnemySkillData) -> void:
	var es := skill as ElephantSkill
	if es != null and es.kind == ElephantSkill.Kind.STOMP and is_in_phase_two() and state_machine.has_state(&"ElephantTripleStomp"):
		pending_skill = skill
		state_machine.transition_to(&"ElephantTripleStomp")
		return
	if es != null and es.kind == ElephantSkill.Kind.CHARGE and is_in_phase_two() and state_machine.has_state(&"ElephantDashSlash"):
		pending_skill = skill
		state_machine.transition_to(&"ElephantDashSlash")
		return
	super(skill)


func begin_preview_skill(skill: EnemySkillData) -> void:
	_preview_skill = true
	start_boss_music()
	begin_skill(skill)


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


## Trả về file âm thanh Phase 2 nếu đã gắn; nếu để trống (null) thì tự lùi về âm Phase 1 tương ứng.
func resolve_phase_sfx_stream(p2_event: StringName, fallback_p1_event: StringName) -> AudioStream:
	if phase_two_sfx != null:
		var custom_stream := phase_two_sfx.get_stream(p2_event)
		if custom_stream != null:
			return custom_stream
	if sfx != null and sfx.sfx != null and not fallback_p1_event.is_empty():
		return sfx.sfx.get_stream(fallback_p1_event)
	return null


func play_phase_sfx(p2_event: StringName, fallback_p1_event: StringName, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0) -> bool:
	return _play_phase_sfx_internal(p2_event, fallback_p1_event, false, Vector3.ZERO, volume_offset_db, pitch_offset, min_interval)


func play_phase_sfx_at(p2_event: StringName, fallback_p1_event: StringName, world_pos: Vector3, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0) -> bool:
	return _play_phase_sfx_internal(p2_event, fallback_p1_event, true, world_pos, volume_offset_db, pitch_offset, min_interval)


func set_phase_two_instant(enabled: bool) -> void:
	_phase_two_started = enabled
	if lava != null:
		lava.clear()
	if phase != null:
		phase.set_phase_two_form(enabled)
	elif lava != null:
		lava.set_phase_two(enabled)
	if health != null and wildlife != null:
		var target_hp := phase_two_health if enabled else wildlife.max_health
		health.set_max_health(target_hp, false)
		health.heal_full()
	if boss_music != null and boss_music.is_playing_music():
		start_boss_music(1 if enabled else 0)


func start_boss_music(phase_index: int = -1, fade_override: float = -1.0) -> bool:
	if boss_music == null:
		return false
	var target_phase := phase_index if phase_index >= 0 else (1 if is_in_phase_two() else 0)
	return boss_music.play_phase(target_phase, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func complete_skill(skill: EnemySkillData, completed: bool, cooldown_started: bool = false) -> void:
	if _preview_skill:
		_preview_skill = false
		skill_finished.emit(skill, completed)
		if pending_skill == skill:
			pending_skill = null
		return
	if completed and skill == wildlife.skills[_skill_index]:
		_skill_index = (_skill_index + 1) % wildlife.skills.size()
	var queued := pending_skill if pending_skill != skill else null
	super(skill, completed, cooldown_started)
	pending_skill = queued


func play_anim(clip: StringName) -> void:
	# Không cho WildChase/WildIdle ghi đè clip `run`/`idle` lên chuỗi mở màn sleep -> wakeup -> fight idle01.
	if _intro_stage > 0 and clip in [&"Idle", &"Walk", &"Run"]:
		return
	if auto_introduction and not _introduced and _intro_stage == 0 and clip in [&"Idle", &"Walk", &"Run"]:
		super(SLEEP)
	else:
		super(clip)


func move_toward_direction(direction: Vector3, delta: float) -> void:
	var blocked := auto_introduction and not _introduced
	super(Vector3.ZERO if blocked else direction, delta)
	if not blocked and is_on_floor() and Vector2(velocity.x, velocity.z).length_squared() > 2.25:
		var is_running := Vector2(velocity.x, velocity.z).length_squared() > 9.0
		play_sfx(&"heavy_footstep", 0.0 if is_running else -3.0, 0.0, 0.44 if is_running else 0.85)


func play_introduction(viewer: Player, manual: bool = false) -> void:
	if _intro_stage > 0:
		return
	start_boss_music()
	if not is_sfx_playing(&"sleep_breath"):
		play_sfx(&"sleep_breath")
	if viewer == null or get_viewport().get_camera_3d() == null:
		stop_sfx(&"sleep_breath")
		_introduced = not manual
		return
	_preview_intro = manual
	_intro_stage = 1
	_anim.speed_scale = 1.0
	if _anim.current_animation != SLEEP:
		_anim.play(SLEEP, POSE_BLEND)
	_anim.get_animation(INTRO_FINISH).loop_mode = Animation.LOOP_NONE
	introduction.data.hold_time = _anim.get_animation(WAKE).length + _anim.get_animation(INTRO_FINISH).length + 0.36
	introduction.play_for(viewer)


func cancel_introduction() -> void:
	stop_sfx(&"sleep_breath")
	stop_sfx(&"wakeup_heave")
	if _intro_stage == 0:
		return
	_intro_stage = 0
	introduction.cancel_playback()


func _wake() -> void:
	_intro_stage = 2
	stop_sfx(&"sleep_breath")
	play_sfx(&"wakeup_heave")
	_anim.play(WAKE, POSE_BLEND)


func _on_intro_clip_finished(clip: StringName) -> void:
	if _intro_stage == 2 and clip == WAKE:
		_intro_stage = 3
		_anim.play(INTRO_FINISH, POSE_BLEND)


func _finish_introduction() -> void:
	_anim.get_animation(INTRO_FINISH).loop_mode = Animation.LOOP_LINEAR
	if _intro_stage == 0:
		return
	_intro_stage = 0
	if not _preview_intro:
		_introduced = true


func _align_stationary_clips() -> void:
	# Các clip đứng yên được xuất ở các tọa độ khác nhau. Giữ chuyển động dọc khi voi đứng dậy.
	var idle := _anim.get_animation(INTRO_FINISH)
	for index: int in idle.get_track_count():
		var path := idle.track_get_path(index)
		if idle.track_get_type(index) != Animation.TYPE_POSITION_3D or path.get_concatenated_subnames() != ground_motion_bone:
			continue
		var anchor: Vector3 = idle.track_get_key_value(index, 0)
		for clip: StringName in [SLEEP, WAKE, &"idle trumpet", &"idle Trumped"]:
			var animation := _anim.get_animation(clip)
			var track := animation.find_track(path, Animation.TYPE_POSITION_3D)
			if track < 0:
				continue
			for key: int in animation.track_get_key_count(track):
				var at: Vector3 = animation.track_get_key_value(track, key)
				animation.track_set_key_value(track, key, Vector3(anchor.x, at.y, anchor.z))
		break


func _soften_wake_turn() -> void:
	# Đoạn vòi vung ngay sau khi nhấc đầu đổi góc quá nhanh ở clip gốc.
	var wake := _anim.get_animation(WAKE)
	for track: int in wake.get_track_count():
		for key: int in range(wake.track_get_key_count(track) - 1, -1, -1):
			var at := wake.track_get_key_time(track, key)
			if at <= WAKE_TURN.x:
				break
			wake.track_set_key_time(track, key, at + (minf(at, WAKE_TURN.y) - WAKE_TURN.x) * WAKE_STRETCH)
	wake.length += (WAKE_TURN.y - WAKE_TURN.x) * WAKE_STRETCH


func _prepare_charge_windup() -> void:
	for entry: EnemySkillData in wildlife.skills:
		var skill := entry as ElephantSkill
		if skill == null or skill.kind != ElephantSkill.Kind.CHARGE or skill.first_hold_duration <= 0.0:
			continue
		var running := _anim.get_animation(wildlife.run_animation).duplicate() as Animation
		var attack := _anim.get_animation(skill.animation)
		var pose_time := clampf(skill.first_hold_frame, 0.0, attack.length)
		# Cổ, đầu và vòi dùng chung khung hình để nhịp gật đầu của Run không làm lệch dáng lấy đà.
		for track: int in running.get_track_count():
			var path := running.track_get_path(track)
			var bone := String(path.get_concatenated_subnames())
			if not bone.begins_with("proboscis") and bone != "head1_neck" and bone != "head1_head":
				continue
			var type := running.track_get_type(track)
			var source := attack.find_track(path, type)
			if source < 0:
				continue
			var pose: Variant
			match type:
				Animation.TYPE_POSITION_3D: pose = attack.position_track_interpolate(source, pose_time)
				Animation.TYPE_ROTATION_3D: pose = attack.rotation_track_interpolate(source, pose_time)
				Animation.TYPE_SCALE_3D: pose = attack.scale_track_interpolate(source, pose_time)
				_: continue
			for key: int in range(running.track_get_key_count(track) - 1, -1, -1):
				running.track_remove_key(track, key)
			running.track_insert_key(track, 0.0, pose)
		var library := AnimationLibrary.new()
		library.add_animation(&"trunk_windup", running)
		_anim.add_animation_library(CHARGE_WINDUP_LIBRARY, library)
		break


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
		play_sfx(&"armor_hit", 0.0, 0.0, 0.20)


func _on_phase_changed(phase_two: bool) -> void:
	if phase_two:
		_phase_two_started = true
		start_boss_music(1)


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	offscreen_sleep_blockers_changed.emit()


func _play_phase_sfx_internal(
	p2_event: StringName,
	fallback_p1_event: StringName,
	use_world_pos: bool,
	world_pos: Vector3,
	volume_offset_db: float,
	pitch_offset: float,
	min_interval: float
) -> bool:
	if sfx == null:
		return false
	if phase_two_sfx != null and phase_two_sfx.get_stream(p2_event) != null:
		var base_set := sfx.sfx
		sfx.sfx = phase_two_sfx
		var played := sfx.play_at(p2_event, world_pos, volume_offset_db, pitch_offset, min_interval) if use_world_pos else sfx.play(p2_event, volume_offset_db, pitch_offset, min_interval)
		sfx.sfx = base_set
		return played
	if fallback_p1_event.is_empty():
		return false
	return sfx.play_at(fallback_p1_event, world_pos, volume_offset_db, pitch_offset, min_interval) if use_world_pos else sfx.play(fallback_p1_event, volume_offset_db, pitch_offset, min_interval)


func _on_died() -> void:
	if auto_phase_two and not _phase_two_started and phase != null and not phase.is_in_phase_two:
		_phase_two_started = true
		if health != null:
			health.set_max_health(phase_two_health, true)
			health.heal_full()
		state_machine.transition_to(&"ElephantTransformation")
		return
	stop_all_sfx()
	stop_boss_music()
	super()
