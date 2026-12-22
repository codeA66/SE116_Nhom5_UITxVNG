class_name WindBear
extends WindBeastBoss
## Tier 2 Mini-Boss Map Gió — VÂN HÙNG LINH THỦ (Fujinclaw).
## Hệ thống 3 pha (3600 máu = 14 / 14 / 8):
## - Pha 1 (3600 -> 2201): loop GaleSwipe (2 nhịp, phản được bằng E), FujinRoar (3 đợt), CloudSlam (1 lần nhảy cao).
## - Pha 2 (2200 -> 801): gầm đẩy lùi -> chỉ loop GaleSwipe (4 nhịp, slash dài/rộng hơn) & CloudSlam (nhảy 3 lần).
## - Pha 3 (800 -> 0): gầm đẩy lùi -> chỉ loop DivineBeams (4 beam đơn + 4 tia hội tụ 3s) & FujinRoar (toàn phòng, chờ chạm tường).

const MOVE_WAKE_INTRO := &"wake_intro"
const MOVE_PHASE2_ROAR_PREVIEW := &"phase2_roar_preview"
const MOVE_PHASE3_ROAR_PREVIEW := &"phase3_roar_preview"
const MOVE_P2_SWIPE_PREVIEW := &"p2_swipe_preview"
const MOVE_P2_SLAM_PREVIEW := &"p2_slam_preview"
const MOVE_P3_ROAR_PREVIEW := &"p3_roar_preview"
const MOVE_STUN_PREVIEW := &"stun_preview"
const MOVE_DEATH_PREVIEW := &"death_preview"

@export var auto_introduction: bool = true
@export_range(0.1, 1.0, 0.05) var true_death_time_scale: float = 0.55
@export var phases: Array[WindBearPhaseData] = []

@export_group("Âm thanh")
@export_range(0.5, 8.0, 0.1) var footstep_stride_distance: float = 2.6

var pending_stun_duration: float = 2.0
var current_phase_index: int = 0
var intro_base_offset: Vector3 = Vector3(3.8, 3.2, 7.6)
var death_base_offset: Vector3 = Vector3(4.4, 3.4, 7.4)

var _introduced: bool = false
var _death_emitted: bool = false
var _footstep_distance: float = 0.0
var _footstep_alt: bool = false
var _pending_phase_index: int = -1
var _saved_body_layer_for_leap: int = 0
var _saved_body_mask_for_leap: int = 0
var _airborne_passthrough: bool = false
var _active_gale_waves: Array[BearGaleWave] = []

@onready var vfx: WindBearVfx = $WindBearVfx
@onready var beam_fx: BearDivineBeamFx = get_node_or_null(^"BearDivineBeamFx") as BearDivineBeamFx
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
	if WindBearDeathRig.install(_rig, _anim) and wildlife != null:
		wildlife.run_animation = WindBearDeathRig.RUN_CLIP
		wildlife.walk_animation = WindBearDeathRig.WALK_CLIP
	if introduction != null and introduction.data != null:
		intro_base_offset = introduction.data.shot_offset
	if death_framing != null and death_framing.data != null:
		death_base_offset = death_framing.data.shot_offset
	vfx.setup(_rig, model)
	if beam_fx != null:
		beam_fx.setup(_rig, model, _anim)
	if hurtbox != null:
		hurtbox.hurt.connect(_on_hurt_sfx)
	if health != null and not health.health_changed.is_connected(_on_health_changed):
		health.health_changed.connect(_on_health_changed)
	call_deferred(&"_sync_initial_music")


## Ghi đè cho rig Armature (+90°X) của wind_bear.glb:
## Trong không gian cục bộ Root_M của gấu, Y là tiến/lùi còn Z là độ cao -> chỉ khóa X và Y, giữ nguyên Z.
func _remove_ground_motion(animation: Animation) -> void:
	for index: int in animation.get_track_count():
		if animation.track_get_type(index) != Animation.TYPE_POSITION_3D:
			continue
		var path := animation.track_get_path(index)
		if path.get_subname_count() != 1 or path.get_subname(0) != ground_motion_bone:
			continue
		if animation.track_get_key_count(index) == 0:
			continue
		var start: Vector3 = animation.track_get_key_value(index, 0)
		for key: int in animation.track_get_key_count(index):
			var value: Vector3 = animation.track_get_key_value(index, key)
			value.x = start.x
			value.y = start.y
			animation.track_set_key_value(index, key, value)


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


func get_active_phase() -> WindBearPhaseData:
	if phases.is_empty():
		return null
	var idx := clampi(current_phase_index, 0, phases.size() - 1)
	return phases[idx]


func get_phase_idle_glow() -> float:
	var p := get_active_phase()
	return p.phase_fujin_glow if p != null else 0.0


func get_gale_swipe_count(skill: WindBeastSkill) -> int:
	var p := get_active_phase()
	if p != null:
		return maxi(p.gale_swipe_count, 1)
	return maxi(skill.wave_count, 1) if skill != null else 2


func get_gale_wave_width(skill: WindBeastSkill) -> float:
	var p := get_active_phase()
	if p != null:
		return maxf(p.gale_wave_width, 1.5)
	return skill.wave_width if skill != null else 4.0


func get_gale_wave_range(skill: WindBeastSkill) -> float:
	var p := get_active_phase()
	if p != null:
		return maxf(p.gale_wave_range, 4.0)
	return skill.wave_range if skill != null else 14.5


func get_cloud_slam_leap_count() -> int:
	var p := get_active_phase()
	return maxi(p.cloud_slam_leaps, 1) if p != null else 1


func get_cloud_slam_chain_anticipation() -> float:
	var p := get_active_phase()
	return maxf(p.cloud_slam_chain_anticipation, 0.25) if p != null else 0.52


func is_fujin_roar_full_arena() -> bool:
	var p := get_active_phase()
	return p != null and p.fujin_roar_full_arena


func get_fujin_roar_wave_speed(skill: WindBeastSkill) -> float:
	var p := get_active_phase()
	if p != null and p.fujin_roar_full_arena:
		return maxf(p.fujin_roar_wave_speed, 3.0)
	return maxf(skill.wave_speed, 3.0) if skill != null else 10.5


func is_fujin_roar_wait_for_wall() -> bool:
	var p := get_active_phase()
	return p != null and p.fujin_roar_wait_for_wall


func get_fujin_roar_wall_pause() -> float:
	var p := get_active_phase()
	return maxf(p.fujin_roar_wall_pause, 0.0) if p != null else 0.35


func choose_skill() -> EnemySkillData:
	var phase := get_active_phase()
	if phase == null or phase.allowed_skill_ids.is_empty():
		return super()
	var candidates: Array[EnemySkillData] = []
	var fallback: EnemySkillData = null
	for entry: EnemySkillData in wildlife.skills:
		if not (entry.skill_id in phase.allowed_skill_ids):
			continue
		if not skill_ready(entry):
			continue
		if entry.skill_id == last_skill_id:
			fallback = entry
		else:
			candidates.append(entry)
	if not candidates.is_empty():
		return candidates[_rng.randi_range(0, candidates.size() - 1)]
	return fallback


func find_phase_opener_skill() -> WindBeastSkill:
	var phase := get_active_phase()
	if phase != null and not phase.opener_skill_id.is_empty():
		var opener := find_skill(phase.opener_skill_id)
		if opener != null:
			return opener
	return choose_skill() as WindBeastSkill


func reset_phase_cooldowns() -> void:
	for entry: EnemySkillData in wildlife.skills:
		_cooldowns[entry.skill_id] = 0.0
	_attack_cooldown_left = 0.0


## Bật/tắt va chạm thân với Player trong lúc nhảy CloudSlam (HurtboxComponent vẫn giữ nguyên để nhận sát thương).
func set_airborne_player_passthrough(enabled: bool) -> void:
	if _airborne_passthrough == enabled:
		return
	_airborne_passthrough = enabled
	if enabled:
		_saved_body_layer_for_leap = collision_layer
		_saved_body_mask_for_leap = collision_mask
		set_collision_layer_value(3, false)
		set_collision_mask_value(2, false)
	else:
		if _saved_body_layer_for_leap != 0 or _saved_body_mask_for_leap != 0:
			collision_layer = _saved_body_layer_for_leap
			collision_mask = _saved_body_mask_for_leap
		else:
			set_collision_layer_value(3, true)
			set_collision_mask_value(2, true)


func is_airborne_passthrough() -> bool:
	return _airborne_passthrough


## Sinh projectile lưỡi gió `BearGaleWave` phản ngược được bằng chiêu Gió E của người chơi.
func spawn_gale_wave(
	origin: Vector3, dir: Vector3, speed: float, max_dist: float,
	width: float, height: float, damage: int, knockback: float,
	primary: Color, secondary: Color, tilt_rad: float = 0.0
) -> BearGaleWave:
	var wave := BearGaleWave.new()
	wave.name = &"BearGaleWave"
	var parent_node := get_parent() if get_parent() != null else self
	parent_node.add_child(wave)
	wave.setup_and_launch(
		self, fx.get_crescent_mesh(), origin, dir, speed, max_dist,
		width, height, damage, knockback, primary, secondary, tilt_rad, 100
	)
	_active_gale_waves.append(wave)
	wave.finished.connect(_on_gale_wave_finished, CONNECT_ONE_SHOT)
	return wave


func clear_gale_waves() -> void:
	var snapshot := _active_gale_waves.duplicate()
	_active_gale_waves.clear()
	for w: BearGaleWave in snapshot:
		if is_instance_valid(w):
			w.cancel_and_free()


func get_active_gale_waves() -> Array[BearGaleWave]:
	return _active_gale_waves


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


func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = [{&"id": MOVE_WAKE_INTRO, &"title": "Intro gầm mở màn"}]
	moves.append_array(super())
	moves.append({&"id": MOVE_PHASE2_ROAR_PREVIEW, &"title": "Gầm chuyển Pha 2 (đẩy lùi)"})
	moves.append({&"id": MOVE_P2_SWIPE_PREVIEW, &"title": "Chưởng gió 4 nhịp (Pha 2)"})
	moves.append({&"id": MOVE_P2_SLAM_PREVIEW, &"title": "Nhảy đè 3 lần (Pha 2)"})
	moves.append({&"id": MOVE_PHASE3_ROAR_PREVIEW, &"title": "Gầm chuyển Pha 3 (đẩy lùi)"})
	moves.append({&"id": MOVE_P3_ROAR_PREVIEW, &"title": "Gầm bão toàn phòng (Pha 3)"})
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
	if move_id == MOVE_PHASE2_ROAR_PREVIEW:
		return _play_phase_roar_preview(1, viewer)
	if move_id == MOVE_PHASE3_ROAR_PREVIEW:
		return _play_phase_roar_preview(2, viewer)
	if move_id == MOVE_P2_SWIPE_PREVIEW:
		stop_lab_move()
		start_boss_music()
		current_phase_index = mini(1, maxi(phases.size() - 1, 0))
		return super(&"gale_swipe", viewer)
	if move_id == MOVE_P2_SLAM_PREVIEW:
		stop_lab_move()
		start_boss_music()
		current_phase_index = mini(1, maxi(phases.size() - 1, 0))
		return super(&"cloud_slam", viewer)
	if move_id == MOVE_P3_ROAR_PREVIEW:
		stop_lab_move()
		start_boss_music()
		current_phase_index = mini(2, maxi(phases.size() - 1, 0))
		return super(&"fujin_roar", viewer)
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
	clear_gale_waves()
	set_airborne_player_passthrough(false)
	if beam_fx != null:
		beam_fx.hide_all()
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
	clear_gale_waves()
	set_airborne_player_passthrough(false)
	if beam_fx != null:
		beam_fx.hide_all()
	_footstep_distance = 0.0
	cancel_introduction()
	if death_framing != null and death_framing.is_processing():
		death_framing.cancel_playback()
	current_phase_index = 0
	_pending_phase_index = -1
	_introduced = false
	_death_emitted = false
	super()
	if vfx != null:
		vfx.set_fujin_charge(get_phase_idle_glow())


func _on_died() -> void:
	stop_boss_music()
	clear_gale_waves()
	set_airborne_player_passthrough(false)
	if beam_fx != null:
		beam_fx.hide_all()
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
		vfx.set_fujin_charge(get_phase_idle_glow())
	if beam_fx != null:
		beam_fx.hide_all()


func _on_gale_wave_finished(wave: BearGaleWave) -> void:
	_active_gale_waves.erase(wave)


func _on_health_changed(current: int, _maximum: int) -> void:
	if phases.is_empty() or health == null or health.is_dead() or is_dead() or _preview_active:
		return
	var cur_state := state_machine.current_state
	var cur_name := cur_state.name if cur_state != null else &""
	if cur_name == EnemyState.DEAD or cur_name == &"BearWakeIntro" or cur_name == &"Display" or cur_name == &"BearPhaseRoar":
		return
	var target_phase := _resolve_phase_for_hp(current)
	if target_phase <= current_phase_index:
		return
	# Quy tắc 3.A: đang giữa chiêu (nhảy trên không / đang cào / đang gầm wave / đang bắn beam) thì hoàn tất nhịp rồi mới chuyển pha.
	if cur_state != null and cur_state.has_method(&"is_actively_attacking") and bool(cur_state.call(&"is_actively_attacking")):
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
	state_machine.transition_to(&"BearPhaseRoar")


func _play_phase_roar_preview(phase_idx: int, viewer: Node3D) -> bool:
	stop_lab_move()
	start_boss_music()
	_preview_active = true
	_preview_saved_ai_target = target
	target = viewer
	current_phase_index = clampi(phase_idx, 0, maxi(phases.size() - 1, 0))
	set_physics_process(true)
	state_machine.transition_to(&"BearPhaseRoar")
	return true


func apply_preview_materials(visual_root: Node3D) -> void:
	var preview_vfx := WindBearVfx.new()
	preview_vfx._prepare_rig_materials(visual_root)
	preview_vfx.free()
