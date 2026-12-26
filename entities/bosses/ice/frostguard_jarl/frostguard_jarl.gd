class_name FrostguardJarl
extends WildEnemy
## Boss Gấu Bắc Cực Map Băng (Frostguard Jarl) — Phase 1 dùng 4 nhóm vũ khí kết tinh băng:
## Dao găm 1 tay (1H_slash, 1H_stab), Song dao (Vết nứt chữ X), Rìu 2 tay (2H_attack, 2H_slam) và Khiên Băng (Melee_Block).

signal preview_finished
signal throne_intro_started
@warning_ignore("unused_signal")
signal throne_intro_camera_returned
signal throne_intro_finished(start_combat: bool)
signal phase2_transform_started
@warning_ignore("unused_signal")
signal phase2_transform_camera_returned
signal phase2_transform_finished(start_combat: bool)

const WEAPON_GROUP_1H := &"1H"
const WEAPON_GROUP_DUAL := &"DUAL"
const WEAPON_GROUP_2H := &"2H"
const WEAPON_GROUP_SHIELD := &"SHIELD"

const MOVE_THRONE_INTRO := &"jarl_throne_intro"
const MOVE_1H_SLASH := &"jarl_1h_slash"
const MOVE_1H_STAB := &"jarl_1h_stab"
const MOVE_DUAL_X_RIFT := &"jarl_dual_x_rift"
const MOVE_2H_ATTACK := &"jarl_2h_attack"
const MOVE_2H_SLAM := &"jarl_2h_slam"
const MOVE_SHIELD_BLOCK := &"jarl_shield_block"
const MOVE_PHASE2_TRANSFORM := &"jarl_phase2_transform"
const MOVE_PHASE2_BLINK_TEST := &"jarl_phase2_blink_test"
const MOVE_P2_1H_GIANT_ARC := &"jarl_p2_1h_giant_arc"
const MOVE_P2_DUAL_DASH_XRIFT := &"jarl_p2_dual_dash_x_rift"
const MOVE_P2_2H_DASH_SKY_CLEAVE := &"jarl_p2_2h_dash_sky_cleave"
const MOVE_P2_1H_BLINK_DAGGER_CHAOS := &"jarl_p2_1h_blink_dagger_chaos"
const MOVE_P2_GLACIAL_SEAL := &"jarl_p2_glacial_seal"
const MOVE_P2_2H_GIANT_SLAM := &"jarl_p2_2h_giant_slam"
const MOVE_TRUE_DEATH := &"jarl_true_death"

const PHASE2_ATTACK_STATES: Array[StringName] = [
	&"JarlP2GiantArcSlash",
	&"JarlP2BlinkDaggerChaos",
	&"JarlP2DualDashXRift",
	&"JarlP2DashSkyCleave",
	&"JarlP2GlacialSeal",
	&"JarlP2GiantSlam",
]

const NON_ATTACK_STATES: Array[StringName] = [
	&"Idle", &"Patrol", &"Chase", &"JarlPhase1Advance", &"JarlPhase2Advance", &"JarlPhase2Blink",
	&"Hurt", &"Dead", &"Blown", &"JarlThroneIntro", &"JarlPhase2Transform", &"JarlTrueDeath",
]

const STATE_BY_GROUP := {
	WEAPON_GROUP_1H: [&"Jarl1HSlash", &"Jarl1HStab"],
	WEAPON_GROUP_DUAL: [&"JarlDualXRift"],
	WEAPON_GROUP_2H: [&"Jarl2HAttack", &"Jarl2HSlam"],
	WEAPON_GROUP_SHIELD: [&"JarlShieldBlock"],
}

## Dữ liệu cân bằng Phase 1 (thanh máu Phase 1, tốc độ, sát thương, thời gian chờ, 10 tia quạt, khiên...).
@export var phase1_data: FrostguardJarlPhase1Data
## Dữ liệu cân bằng Phase 2 (thanh máu Phase 2 riêng, cutscene Flexing xoay 360° & chớp nổ giáp băng).
@export var phase2_data: FrostguardJarlPhase2Data
## Dữ liệu cutscene mở màn Ngai Băng (camera, đứng dậy, nhảy vọt, vòng cảnh báo & đáp đất).
@export var intro_data: FrostguardJarlIntroData
## Chọn nhanh vũ khí băng hiển thị khi kiểm tra trong Inspector (mặc định tay không).
@export var preview_weapon: FrostguardJarlVfx.WeaponMode = FrostguardJarlVfx.WeaponMode.NONE:
	set(value):
		preview_weapon = value
		if is_node_ready() and vfx != null:
			vfx.set_weapon_mode(preview_weapon, false)

var _recent_weapon_groups: Array[StringName] = []
var _attacks_since_shield: int = 0
var _recent_states: Array[StringName] = []
var _preview_active: bool = false
var _preview_phase2_blink: bool = false
var _preview_saved_target: Node3D
var _preview_saved_invulnerable: bool = false
var _rng_phase1 := RandomNumberGenerator.new()
var _throne_seat_pos: Vector3 = Vector3(0.0, 2.44, -25.8)
var _throne_stand_pos: Vector3 = Vector3(0.0, 2.44, -25.05)
var _throne_facing: Vector3 = Vector3.BACK
var _intro_viewer: Node3D
var _phase_two_active: bool = false
var _phase_two_transforming: bool = false
var _cracks_dissolve_hidden: bool = false
var _true_death_emitted: bool = false
var _death_fx: DeathEffectComponent
var _loot_drop: LootDropComponent

@onready var vfx: FrostguardJarlVfx = $FrostguardJarlVfx
@onready var ice_fx: JarlIceFx = $JarlIceFx
@onready var _rig_root: Node3D = $Model/Visual/Rig
@onready var _burnable: BurnableComponent = get_node_or_null(^"BurnableComponent") as BurnableComponent
@onready var _shield_state: JarlShieldBlock = get_node_or_null(^"StateMachine/JarlShieldBlock") as JarlShieldBlock
@onready var _throne_intro_state: JarlThroneIntro = get_node_or_null(^"StateMachine/JarlThroneIntro") as JarlThroneIntro
@onready var _phase2_transform_state: JarlPhase2Transform = get_node_or_null(^"StateMachine/JarlPhase2Transform") as JarlPhase2Transform
@onready var _phase2_advance_state: JarlPhase2Advance = get_node_or_null(^"StateMachine/JarlPhase2Advance") as JarlPhase2Advance
@onready var _phase2_blink_state: JarlPhase2Blink = get_node_or_null(^"StateMachine/JarlPhase2Blink") as JarlPhase2Blink
@onready var _true_death_state: JarlTrueDeath = get_node_or_null(^"StateMachine/JarlTrueDeath") as JarlTrueDeath
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent
@onready var damage_cracks: BossDamageCracksComponent = get_node_or_null(^"BossDamageCracks") as BossDamageCracksComponent
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfx") as ActionSfxComponent


func _ready() -> void:
	super()
	_rng_phase1.randomize()
	if phase1_data == null:
		phase1_data = load("res://resources/enemies/bosses/ice/frostguard_jarl_phase1.tres") as FrostguardJarlPhase1Data
	if phase2_data == null:
		phase2_data = load("res://resources/enemies/bosses/ice/frostguard_jarl_phase2.tres") as FrostguardJarlPhase2Data
	if intro_data == null:
		intro_data = load("res://resources/enemies/bosses/ice/frostguard_jarl_intro.tres") as FrostguardJarlIntroData
	if health != null and phase1_data != null:
		health.max_health = maxi(phase1_data.phase1_max_health, 1)
		health.heal_full()
	# Ngắt co biến mất & rơi loot sớm từ scene quái gốc để hết máu Phase 1 kích biến hình Phase 2 thay vì chết ngay.
	_death_fx = get_node_or_null(^"DeathEffectComponent") as DeathEffectComponent
	if _death_fx != null and health != null and health.died.is_connected(_death_fx._on_died):
		health.died.disconnect(_death_fx._on_died)
	_loot_drop = get_node_or_null(^"LootDropComponent") as LootDropComponent
	if _loot_drop != null and health != null and health.died.is_connected(_loot_drop._on_died):
		health.died.disconnect(_loot_drop._on_died)
	if vfx != null:
		vfx.setup(_rig_root)
		if phase1_data != null:
			vfx.set_shield_visual_multiplier(phase1_data.shield_visual_scale)
		if phase2_data != null:
			vfx.configure_phase2_visuals(phase2_data)
		vfx.set_weapon_mode(preview_weapon, false)
		if not vfx.body_dissolve_changed.is_connected(_on_body_dissolve_changed):
			vfx.body_dissolve_changed.connect(_on_body_dissolve_changed)
		if not vfx.weapon_conjured.is_connected(_on_weapon_conjured):
			vfx.weapon_conjured.connect(_on_weapon_conjured)
		if not vfx.weapon_shattered.is_connected(_on_weapon_shattered):
			vfx.weapon_shattered.connect(_on_weapon_shattered)
	if hurtbox != null:
		hurtbox.add_hit_interceptor(_on_hurtbox_intercepted)
	if _burnable != null and not _burnable.ignited.is_connected(_on_burnable_ignited):
		_burnable.ignited.connect(_on_burnable_ignited)
	if state_machine != null and not state_machine.state_changed.is_connected(_on_jarl_state_changed):
		state_machine.state_changed.connect(_on_jarl_state_changed)
	if sensor != null and not sensor.target_entered.is_connected(_on_jarl_target_entered):
		sensor.target_entered.connect(_on_jarl_target_entered)
	call_deferred(&"_sync_initial_music")


func start_boss_music(phase_index: int = -1, fade_override: float = -1.0) -> bool:
	if boss_music == null:
		return false
	var target_phase := phase_index if phase_index >= 0 else (1 if (_phase_two_active or _phase_two_transforming) else 0)
	return boss_music.play_phase(target_phase, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func play_sfx(event_name: StringName, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	if sfx == null:
		return false
	return sfx.play(event_name, volume_offset_db, pitch_offset, min_interval, randomize_pitch)


func play_sfx_at(event_name: StringName, world_pos: Vector3, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	if sfx == null:
		return false
	return sfx.play_at(event_name, world_pos, volume_offset_db, pitch_offset, min_interval, randomize_pitch)


func stop_sfx(event_name: StringName) -> void:
	if sfx != null:
		sfx.stop(event_name)


func stop_all_sfx() -> void:
	if sfx != null:
		sfx.stop_all()


func _on_weapon_conjured(_mode: FrostguardJarlVfx.WeaponMode) -> void:
	play_sfx(&"weapon_conjure", 0.0, 0.0, 0.08, true)


func _on_weapon_shattered(_mode: FrostguardJarlVfx.WeaponMode) -> void:
	play_sfx(&"weapon_shatter", 0.0, 0.0, 0.06, true)


func _sync_initial_music() -> void:
	if not is_inside_tree() or process_mode == Node.PROCESS_MODE_DISABLED or is_dead() or is_dormant() or not has_target():
		return
	start_boss_music()


func _on_jarl_target_entered(_body: Node3D) -> void:
	if not is_dead() and not is_dormant():
		start_boss_music()


func is_dead() -> bool:
	if _phase_two_transforming:
		return false
	return super()


func is_phase_two() -> bool:
	return _phase_two_active


func is_transforming_phase_two() -> bool:
	return _phase_two_transforming


func get_phase2_transform_state() -> JarlPhase2Transform:
	return _phase2_transform_state


func get_phase2_advance_state() -> JarlPhase2Advance:
	return _phase2_advance_state


func get_phase2_blink_state() -> JarlPhase2Blink:
	return _phase2_blink_state


func is_previewing_phase2_blink() -> bool:
	return _preview_phase2_blink


func clear_hit_flash_overlay() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_set_overlay(null)


func resists_knockback() -> bool:
	return true


## Boss đấu trường không kích hoạt trạng thái chạy về nhà bỏ mặc Player khi mất dấu tạm thời.
func forget_target() -> void:
	super()
	_returning_home = false


## Hàm public cho các state hoặc Lab triệu hồi/thu hồi vũ khí băng.
func equip_ice_weapon(mode: FrostguardJarlVfx.WeaponMode, animate: bool = true) -> void:
	preview_weapon = mode
	if vfx != null:
		vfx.set_weapon_mode(mode, animate)


func turn_toward_target(delta: float, turn_rate: float) -> void:
	if not has_target():
		return
	var offset := (target.global_position - global_position).slide(Vector3.UP)
	if offset.length_squared() < 0.001:
		return
	var cur := model.rotation.y
	var want := atan2(offset.x, offset.z)
	var max_step := maxf(turn_rate, 0.1) * delta
	var diff := wrapf(want - cur, -PI, PI)
	model.rotation.y = cur + clampf(diff, -max_step, max_step)


## Xoay tức thời theo cung góc ngắn nhất (không ép về [-PI, PI] để tránh Physics Interpolation xoay 360 độ giật khung).
func face_instantly(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	var want := atan2(direction.x, direction.z)
	model.rotation.y += wrapf(want - model.rotation.y, -PI, PI)


func face_target_instantly() -> void:
	if not has_target():
		return
	var offset := (target.global_position - global_position).slide(Vector3.UP)
	if offset.length_squared() > 0.001:
		face_instantly(offset.normalized())


## Sau đúng attacks_before_shield (mặc định 3) đòn tấn công không phải Khiên sẽ chắc chắn bật Khiên;
## các đòn tấn công thường luân phiên 3 nhóm vũ khí (1H / DUAL / 2H), không trùng 2 vũ khí gần nhất và không trùng 2 đòn gần nhất.
func choose_next_phase1_state() -> StringName:
	var shield_cadence := maxi(phase1_data.attacks_before_shield, 1) if phase1_data != null else 3
	if _attacks_since_shield >= shield_cadence:
		_attacks_since_shield = 0
		var shield_state: StringName = STATE_BY_GROUP[WEAPON_GROUP_SHIELD][0]
		_record_recent_weapon(WEAPON_GROUP_SHIELD)
		_record_recent_state(shield_state)
		return shield_state

	var attack_groups: Array[StringName] = [WEAPON_GROUP_1H, WEAPON_GROUP_DUAL, WEAPON_GROUP_2H]
	var groups: Array[StringName] = []
	for grp: StringName in attack_groups:
		if grp in _recent_weapon_groups:
			continue
		if not _filter_non_recent_states(STATE_BY_GROUP[grp]).is_empty():
			groups.append(grp)
	if groups.is_empty():
		var last_grp: StringName = _recent_weapon_groups[_recent_weapon_groups.size() - 1] if not _recent_weapon_groups.is_empty() else &""
		for grp: StringName in attack_groups:
			if grp != last_grp:
				groups.append(grp)
	if groups.is_empty():
		groups = attack_groups

	var chosen_group: StringName = groups[_rng_phase1.randi_range(0, groups.size() - 1)]
	var valid_states := _filter_non_recent_states(STATE_BY_GROUP[chosen_group])
	if valid_states.is_empty():
		valid_states.assign(STATE_BY_GROUP[chosen_group])
	var chosen_state: StringName = valid_states[_rng_phase1.randi_range(0, valid_states.size() - 1)]

	_record_recent_weapon(chosen_group)
	_attacks_since_shield += 1
	_record_recent_state(chosen_state)
	return chosen_state


func _record_recent_weapon(grp: StringName) -> void:
	_recent_weapon_groups.append(grp)
	if _recent_weapon_groups.size() > 2:
		_recent_weapon_groups.pop_front()


func _record_recent_state(st_name: StringName) -> void:
	_recent_states.append(st_name)
	if _recent_states.size() > 2:
		_recent_states.pop_front()


func _filter_non_recent_states(candidates: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for st: Variant in candidates:
		var st_name := StringName(st)
		if not (st_name in _recent_states):
			out.append(st_name)
	return out


## Chọn đòn tấn công Phase 2: bỏ hẳn Khiên Băng và không lặp lại 2 chiêu đã dùng gần nhất.
func choose_next_phase2_state() -> StringName:
	var valid_states := _filter_non_recent_states(PHASE2_ATTACK_STATES)
	if valid_states.is_empty():
		valid_states.assign(PHASE2_ATTACK_STATES)
	var chosen_state: StringName = valid_states[_rng_phase1.randi_range(0, valid_states.size() - 1)]
	_record_recent_state(chosen_state)
	return chosen_state


## Trả về khoảng bán kính vòng tròn quanh Player tối ưu khi tái kết tinh vào từng chiêu Phase 2.
func get_phase2_blink_radius_for_state(state_name: StringName) -> Vector2:
	if phase2_data == null:
		return Vector2(-1.0, -1.0)
	if state_name == &"JarlP2GiantArcSlash":
		var stop_d := phase2_data.get_effective_arc_dash_stop_distance()
		var r_min := maxf(phase2_data.arc_blink_radius_min, stop_d + 3.6)
		var r_max := maxf(phase2_data.arc_blink_radius_max, r_min + 2.4)
		return Vector2(r_min, r_max)
	if state_name == &"JarlP2DualDashXRift":
		return Vector2(phase2_data.dual_dash_blink_radius_min, phase2_data.dual_dash_blink_radius_max)
	if state_name == &"JarlP2DashSkyCleave":
		return Vector2(phase2_data.dash_cleave_blink_radius_min, phase2_data.dash_cleave_blink_radius_max)
	if state_name == &"JarlP2BlinkDaggerChaos":
		return Vector2(phase2_data.swap_blink_radius_min, phase2_data.swap_blink_radius_max)
	if state_name == &"JarlP2GlacialSeal":
		return Vector2(phase2_data.seal_reform_radius_min, phase2_data.seal_reform_radius_max)
	if state_name == &"JarlP2GiantSlam":
		return Vector2(phase2_data.slam_blink_radius_min, phase2_data.slam_blink_radius_max)
	return Vector2(phase2_data.blink_circle_radius_min, phase2_data.blink_circle_radius_max)


func finish_phase1_move() -> void:
	if _preview_active:
		_preview_active = false
		_preview_phase2_blink = false
		target = _preview_saved_target
		_preview_saved_target = null
		if hurtbox != null:
			hurtbox.invulnerable = _preview_saved_invulnerable
		state_machine.transition_to(&"Idle")
		preview_finished.emit()
		return
	if is_dead():
		return
	if _phase_two_active and _phase2_advance_state != null and has_target():
		state_machine.transition_to(&"JarlPhase2Advance")
		return
	state_machine.transition_to(chase_state if has_target() else &"Idle")


## Kết thúc nút test Menu O cho Phase 2 Né & Tan Băng: dừng gọn về Idle theo đúng yêu cầu.
func finish_phase2_blink_preview() -> void:
	_preview_active = false
	_preview_phase2_blink = false
	target = _preview_saved_target
	_preview_saved_target = null
	if hurtbox != null:
		hurtbox.invulnerable = _preview_saved_invulnerable
		hurtbox.monitorable = true
	if state_machine != null:
		state_machine.transition_to(&"Idle")
	preview_finished.emit()


func is_previewing_move() -> bool:
	return _preview_active


func is_playing_throne_intro() -> bool:
	return state_machine != null and state_machine.current_state == _throne_intro_state


func get_throne_intro_state() -> JarlThroneIntro:
	return _throne_intro_state


## Phòng boss (hoặc IceBossLab) truyền tọa độ Ngai Băng & bệ đứng (tái sử dụng cho cả mở màn và Phase 3 sau này).
func configure_throne_anchors(seat_pos: Vector3, stand_pos: Vector3, facing_dir: Vector3 = Vector3.BACK) -> void:
	_throne_seat_pos = seat_pos
	_throne_stand_pos = stand_pos
	var flat := Vector3(facing_dir.x, 0.0, facing_dir.z)
	_throne_facing = flat.normalized() if flat.length_squared() > 0.001 else Vector3.BACK


## Phát cutscene mở màn Ngai Băng trong phòng boss thật hoặc khi tự khởi chạy đầu trận.
func begin_throne_intro(viewer: Node3D, start_combat_after: bool = true) -> bool:
	if _throne_intro_state == null or is_dead():
		return false
	stop_lab_move()
	_intro_viewer = viewer
	target = viewer
	set_dormant(false)
	set_physics_process(true)
	_throne_intro_state.configure_intro(viewer, _throne_seat_pos, _throne_stand_pos, _throne_facing, start_combat_after)
	start_boss_music(0)
	state_machine.transition_to(&"JarlThroneIntro")
	throne_intro_started.emit()
	return true


## JarlThroneIntro gọi khi hoàn tất toàn bộ chuỗi đáp đất & đứng dậy.
func finish_throne_intro(start_combat: bool) -> void:
	var viewer_ref := _intro_viewer
	_intro_viewer = null
	if _preview_active:
		_preview_active = false
		target = _preview_saved_target
		_preview_saved_target = null
		if hurtbox != null:
			hurtbox.invulnerable = _preview_saved_invulnerable
		state_machine.transition_to(&"Idle")
		preview_finished.emit()
		throne_intro_finished.emit(start_combat)
		return
	if is_dead():
		return
	if start_combat:
		home_position = global_position
		set_dormant(false)
		set_physics_process(true)
		if hurtbox != null:
			hurtbox.invulnerable = false
		if is_instance_valid(viewer_ref):
			target = viewer_ref
		state_machine.transition_to(chase_state if has_target() else &"Idle")
	else:
		state_machine.transition_to(&"Idle")
	throne_intro_finished.emit(start_combat)


## Kích hoạt cutscene biến hình Phase 2 (Simulation/Flexing + camera xoay 360° + chớp nổ giáp băng).
func begin_phase2_transform(viewer: Node3D, start_combat_after: bool = true) -> bool:
	if _phase2_transform_state == null:
		return false
	stop_lab_move()
	_phase_two_transforming = true
	_sync_cracks_suppressed()
	_intro_viewer = viewer
	if is_instance_valid(viewer):
		target = viewer
	set_dormant(false)
	set_physics_process(true)
	if vfx != null and phase2_data != null:
		vfx.configure_phase2_visuals(phase2_data)
	_phase2_transform_state.configure_transform(viewer, start_combat_after)
	start_boss_music(1)
	state_machine.transition_to(&"JarlPhase2Transform")
	phase2_transform_started.emit()
	return true


## JarlPhase2Transform gọi đúng khoảnh khắc chớp nổ 2.50s để đổi giáp băng 100% tức thì & nạp đầy thanh máu Phase 2 riêng.
func activate_phase_two_form() -> void:
	_phase_two_active = true
	if vfx != null:
		if phase2_data != null:
			vfx.configure_phase2_visuals(phase2_data)
		vfx.set_phase2_ice_armor(true)
	if health != null:
		var p2_hp := maxi(phase2_data.phase2_max_health, 1) if phase2_data != null else 60 * DamageInfo.BASE_HIT
		health.max_health = p2_hp
		health.heal_full()
	if damage_cracks != null:
		damage_cracks.set_phase_index(1, true)
		_sync_cracks_suppressed()
	if boss_music != null and boss_music.is_playing_music():
		start_boss_music(1)


## JarlPhase2Transform gọi khi camera 360° đã lướt trả về Player xong.
func finish_phase2_transform(start_combat: bool) -> void:
	_phase_two_transforming = false
	_sync_cracks_suppressed()
	var viewer_ref := _intro_viewer
	_intro_viewer = null
	if _preview_active:
		_preview_active = false
		target = _preview_saved_target
		_preview_saved_target = null
		if hurtbox != null:
			hurtbox.invulnerable = _preview_saved_invulnerable
		state_machine.transition_to(&"Idle")
		preview_finished.emit()
		phase2_transform_finished.emit(start_combat)
		return
	if is_dead():
		return
	if start_combat:
		set_dormant(false)
		set_physics_process(true)
		if hurtbox != null:
			hurtbox.invulnerable = false
		if is_instance_valid(viewer_ref):
			target = viewer_ref
		var next_chase := &"JarlPhase2Advance" if (_phase_two_active and _phase2_advance_state != null) else chase_state
		state_machine.transition_to(next_chase if has_target() else &"Idle")
	else:
		state_machine.transition_to(&"Idle")
	phase2_transform_finished.emit(start_combat)


## Đưa boss về nguyên trạng giáp, thanh máu & khí quyển đấu trường Phase 1 (hữu ích khi test lại từ đầu).
func reset_to_phase_one() -> void:
	stop_all_sfx()
	_phase_two_active = false
	_phase_two_transforming = false
	if vfx != null:
		vfx.set_phase2_ice_armor(false)
		vfx.clear_amber_eye_flare()
	if health != null and phase1_data != null:
		health.max_health = maxi(phase1_data.phase1_max_health, 1)
		health.heal_full()
	var restore_sec := phase2_data.arena_calm_restore_sec if phase2_data != null else 1.2
	set_arena_phase2_ambience(false, restore_sec)
	if damage_cracks != null:
		damage_cracks.set_phase_index(0, true)
		_sync_cracks_suppressed()
	if boss_music != null and boss_music.is_playing_music():
		start_boss_music(0)


## Đồng bộ khí quyển đấu trường (Lam Cobalt + bão tuyết xéo) qua group dùng chung — hoạt động tự động ở cả Lab và phòng boss thật.
func set_arena_phase2_ambience(enabled: bool, transition_sec: float = -1.0) -> void:
	if not is_inside_tree():
		return
	var sec := transition_sec
	if sec < 0.0:
		sec = (phase2_data.arena_frost_transition_sec if enabled else phase2_data.arena_calm_restore_sec) if phase2_data != null else 1.0
	var blizzard_cnt := phase2_data.blizzard_particle_count if phase2_data != null else 120
	for node: Node in get_tree().get_nodes_in_group(IceSanctuaryAmbience.GROUP_NAME):
		var amb := node as IceSanctuaryAmbience
		if not is_instance_valid(amb):
			continue
		if enabled:
			amb.set_frost_tier(1, sec, blizzard_cnt)
		else:
			amb.reset_to_calm(sec)


func set_arena_charge_dim(amount: float) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(IceSanctuaryAmbience.GROUP_NAME):
		var amb := node as IceSanctuaryAmbience
		if is_instance_valid(amb):
			amb.set_charge_dim(amount)


func is_shield_blocking() -> bool:
	return _shield_state != null and _shield_state.is_actively_blocking()


func extinguish_burn() -> void:
	if _burnable != null:
		_burnable.extinguish()


## ArrowProjectile gọi ngay trước lúc tính trúng đòn (đảm bảo bắn cận chiến vẫn né sạch sẽ 0 sát thương).
func try_proactive_arrow_dodge(arrow: ArrowProjectile, flight_dir: Vector3) -> bool:
	if state_machine == null or _phase2_advance_state == null:
		return false
	if state_machine.current_state != _phase2_advance_state:
		return false
	return _phase2_advance_state.try_proactive_arrow_dodge(arrow, flight_dir)


## ArrowProjectile gọi khi mũi tên chạm vùng Boss đang giữ khiên băng.
func handle_shield_arrow_hit(_arrow: ArrowProjectile, hit_pos: Vector3, _flight_dir: Vector3, element_id: StringName) -> bool:
	if not is_shield_blocking():
		return false
	if element_id == &"fire":
		_shield_state.on_fire_break()
		return false
	_shield_state.on_arrow_blocked(hit_pos)
	return true


## WindBlast / WindTornado / WindVortex gọi để tan biến khi chạm khiên băng.
func try_absorb_wind_skill(_skill_id: StringName, pos: Vector3, _dir: Vector3) -> bool:
	if not is_shield_blocking():
		return false
	_shield_state.on_element_nullified(pos)
	return true


# ---------- Tích hợp menu "O: Animation" trong IceBossLab ----------

func get_lab_moves() -> Array[Dictionary]:
	return [
		{&"id": MOVE_THRONE_INTRO, &"title": "Intro: Mở màn Ngai Băng"},
		{&"id": MOVE_1H_SLASH, &"title": "1H: Chém Khe Băng"},
		{&"id": MOVE_1H_STAB, &"title": "1H: Ném & Kéo Dao"},
		{&"id": MOVE_DUAL_X_RIFT, &"title": "Song Dao: Vết Nứt Chữ X"},
		{&"id": MOVE_2H_ATTACK, &"title": "2H: Chém Chéo & Rạch Sàn"},
		{&"id": MOVE_2H_SLAM, &"title": "2H: Nứt Băng Đuổi 4s"},
		{&"id": MOVE_SHIELD_BLOCK, &"title": "Khiên Băng (12s)"},
		{&"id": MOVE_PHASE2_TRANSFORM, &"title": "Phase 2: Biến Hình Giáp Băng"},
		{&"id": MOVE_PHASE2_BLINK_TEST, &"title": "Phase 2: Né & Tan Băng (3s)"},
		{&"id": MOVE_P2_1H_GIANT_ARC, &"title": "Phase 2: 1H Đại Kiếm Chém Ngang"},
		{&"id": MOVE_P2_DUAL_DASH_XRIFT, &"title": "Phase 2: Song Dao Lướt Chém Chữ X"},
		{&"id": MOVE_P2_2H_DASH_SKY_CLEAVE, &"title": "Phase 2: 2H Lướt Bổ Rìu Trời Giáng"},
		{&"id": MOVE_P2_1H_BLINK_DAGGER_CHAOS, &"title": "Phase 2: 1H Ném Dao Hỗn Loạn x5"},
		{&"id": MOVE_P2_GLACIAL_SEAL, &"title": "Phase 2: Phong Ấn Băng & Đại Kiếm"},
		{&"id": MOVE_P2_2H_GIANT_SLAM, &"title": "Phase 2: 2H Đại Rìu Chẻ Đôi Mặt Đất"},
		{&"id": MOVE_TRUE_DEATH, &"title": "Outro: Chết & Zoom Camera"},
	]


func play_lab_move(move_id: StringName, viewer: Node3D) -> bool:
	if move_id == MOVE_THRONE_INTRO:
		if _throne_intro_state == null:
			return false
		stop_lab_move()
		_preview_active = true
		_preview_saved_target = target
		_preview_saved_invulnerable = hurtbox.invulnerable if hurtbox != null else false
		_intro_viewer = viewer
		target = viewer
		set_physics_process(true)
		_throne_intro_state.configure_intro(viewer, _throne_seat_pos, _throne_stand_pos, _throne_facing, true)
		state_machine.transition_to(&"JarlThroneIntro")
		throne_intro_started.emit()
		return true
	if move_id == MOVE_PHASE2_TRANSFORM:
		if _phase2_transform_state == null:
			return false
		stop_lab_move()
		_preview_active = true
		_preview_saved_target = target
		_preview_saved_invulnerable = hurtbox.invulnerable if hurtbox != null else false
		_phase_two_transforming = true
		_intro_viewer = viewer
		target = viewer
		set_physics_process(true)
		if vfx != null and phase2_data != null:
			vfx.configure_phase2_visuals(phase2_data)
		_phase2_transform_state.configure_transform(viewer, false)
		state_machine.transition_to(&"JarlPhase2Transform")
		phase2_transform_started.emit()
		return true
	if move_id == MOVE_PHASE2_BLINK_TEST:
		if _phase2_advance_state == null or _phase2_blink_state == null:
			return false
		stop_lab_move()
		_preview_active = true
		_preview_phase2_blink = true
		_preview_saved_target = target
		_preview_saved_invulnerable = hurtbox.invulnerable if hurtbox != null else false
		if not _phase_two_active:
			activate_phase_two_form()
		elif health != null:
			health.heal_full()
		# Mở tạm hurtbox để Player đánh tay hoặc bắn cung test trực tiếp khi Lab AI đang TẮT.
		if hurtbox != null:
			hurtbox.invulnerable = false
			hurtbox.monitorable = true
		target = viewer
		face_target_instantly()
		set_physics_process(true)
		state_machine.transition_to(&"JarlPhase2Advance")
		return true
	if move_id == MOVE_P2_1H_GIANT_ARC:
		return _start_phase2_lab_move_via_blink(&"JarlP2GiantArcSlash", viewer)
	if move_id == MOVE_P2_DUAL_DASH_XRIFT:
		return _start_phase2_lab_move_via_blink(&"JarlP2DualDashXRift", viewer)
	if move_id == MOVE_P2_2H_DASH_SKY_CLEAVE:
		return _start_phase2_lab_move_via_blink(&"JarlP2DashSkyCleave", viewer)
	if move_id == MOVE_P2_1H_BLINK_DAGGER_CHAOS:
		return _start_phase2_lab_move_via_blink(&"JarlP2BlinkDaggerChaos", viewer)
	if move_id == MOVE_P2_GLACIAL_SEAL:
		return _start_phase2_lab_move_via_blink(&"JarlP2GlacialSeal", viewer)
	if move_id == MOVE_P2_2H_GIANT_SLAM:
		return _start_phase2_lab_move_via_blink(&"JarlP2GiantSlam", viewer)
	if move_id == MOVE_TRUE_DEATH:
		if _true_death_state == null:
			return false
		stop_lab_move()
		_preview_active = true
		_preview_saved_target = target
		_preview_saved_invulnerable = hurtbox.invulnerable if hurtbox != null else false
		target = viewer
		set_physics_process(true)
		state_machine.transition_to(&"JarlTrueDeath")
		return true
	var target_state := &""
	match move_id:
		MOVE_1H_SLASH:
			target_state = &"Jarl1HSlash"
		MOVE_1H_STAB:
			target_state = &"Jarl1HStab"
		MOVE_DUAL_X_RIFT:
			target_state = &"JarlDualXRift"
		MOVE_2H_ATTACK:
			target_state = &"Jarl2HAttack"
		MOVE_2H_SLAM:
			target_state = &"Jarl2HSlam"
		MOVE_SHIELD_BLOCK:
			target_state = &"JarlShieldBlock"
		_:
			return false
	stop_lab_move()
	_preview_active = true
	_preview_saved_target = target
	_preview_saved_invulnerable = hurtbox.invulnerable if hurtbox != null else false
	# AnimationLab tắt AI mặc định đặt invulnerable = true; mở tạm khi preview Khiên để test phản đòn / phá lửa.
	if move_id == MOVE_SHIELD_BLOCK and hurtbox != null:
		hurtbox.invulnerable = false
	target = viewer
	face_target_instantly()
	set_physics_process(true)
	state_machine.transition_to(target_state)
	return true


## Dùng chung cho mọi chiêu Phase 2 trong Menu O (trừ Phong Ấn Băng):
## tự kích hoạt giáp Phase 2 -> tan băng biến mất -> xuất hiện trên đường tròn quanh Player & chạy song song windup chiêu thức.
func _start_phase2_lab_move_via_blink(target_state: StringName, viewer: Node3D) -> bool:
	if _phase2_blink_state == null or state_machine == null:
		return false
	stop_lab_move()
	_preview_active = true
	_preview_phase2_blink = false
	_preview_saved_target = target
	_preview_saved_invulnerable = hurtbox.invulnerable if hurtbox != null else false
	if not _phase_two_active:
		activate_phase_two_form()
	elif health != null:
		health.heal_full()
	target = viewer
	face_target_instantly()
	set_physics_process(true)
	start_boss_music(1)
	var rad_band := get_phase2_blink_radius_for_state(target_state)
	_phase2_blink_state.configure_blink(
		JarlPhase2Blink.DodgeKind.BACKWARD,
		target_state,
		&"",
		true,
		rad_band.x,
		rad_band.y
	)
	state_machine.transition_to(&"JarlPhase2Blink")
	return true


func stop_lab_move() -> void:
	stop_all_sfx()
	var was_preview := _preview_active
	var was_transforming := _phase_two_transforming
	_preview_active = false
	_preview_phase2_blink = false
	_phase_two_transforming = false
	_cracks_dissolve_hidden = false
	_sync_cracks_suppressed()
	external_forces_enabled = true
	var body_col := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if body_col != null:
		body_col.disabled = false
	set_physics_process(true)
	if _preview_saved_target != null:
		target = _preview_saved_target
		_preview_saved_target = null
	if state_machine != null and state_machine.current_state != null:
		state_machine.transition_to(&"Idle")
	if was_preview and hurtbox != null:
		hurtbox.invulnerable = _preview_saved_invulnerable
		hurtbox.monitorable = true
	if was_transforming:
		set_arena_charge_dim(0.0)
		if not _phase_two_active:
			set_arena_phase2_ambience(false, 0.3)
		if health != null and health.is_dead():
			health.heal_full()
	if ice_fx != null:
		ice_fx.cancel_all(false)
	if vfx != null:
		vfx.clear_phase2_blink_fx()
		vfx.clear_bone_pose_overrides()
		vfx.clear_bone_pose_offsets()
		vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
		var halo := vfx.get_phase2_halo_mesh()
		if is_instance_valid(halo):
			halo.visible = _phase_two_active
		vfx.set_phase2_ambient_fx_visible(_phase_two_active)


func _on_jarl_state_changed(_from: StringName, to: StringName) -> void:
	if not is_dead() and not is_dormant():
		if to == &"JarlPhase1Advance":
			start_boss_music(0)
		elif to == &"JarlPhase2Advance":
			start_boss_music(1)
	# Reactive Halo: mỗi khi Jarl vào bất kỳ state tấn công nào ở Phase 2 (kể cả moveset mở rộng sau này), vòng hào quang bừng sáng & tăng tốc xoay.
	if _phase_two_active and vfx != null and not NON_ATTACK_STATES.has(to):
		vfx.pulse_phase2_halo_attack()


func _on_body_dissolve_changed(active: bool) -> void:
	_cracks_dissolve_hidden = active
	_sync_cracks_suppressed()


func _sync_cracks_suppressed() -> void:
	if damage_cracks != null:
		damage_cracks.set_suppressed(_phase_two_transforming or _cracks_dissolve_hidden)


func _on_hurt(info: DamageInfo, damage_taken: int) -> void:
	if _phase_two_transforming:
		return
	if _preview_phase2_blink and health != null and health.current_health <= 5 * DamageInfo.BASE_HIT:
		health.heal_full()
	if _phase_two_active and vfx != null:
		vfx.trigger_phase2_halo_hit_tremor()
	super(info, damage_taken)
	if state_machine != null and state_machine.current_state == _phase2_advance_state and _phase2_advance_state != null:
		_phase2_advance_state.on_damage_received(info, damage_taken)


func _on_died() -> void:
	if _phase_two_transforming:
		return
	if _flash_tween:
		_flash_tween.kill()
	_set_overlay(null)
	_area_speed_factors.clear()
	_area_speed_factor = 1.0
	# Hết thanh máu Phase 1 -> chặn chết & kích hoạt ngay cutscene biến hình Phase 2 (tránh biến mất như quái thường).
	if not _phase_two_active and _phase2_transform_state != null:
		var viewer: Node3D = target if is_instance_valid(target) else _find_active_player()
		begin_phase2_transform(viewer, true)
		return
	# Chết thật ở Phase 2 -> dịu bầu trời, mặt sàn và bão tuyết trở về trạng thái êm dịu Phase 1.
	stop_boss_music(2.0)
	var restore_sec := phase2_data.arena_calm_restore_sec if phase2_data != null else 1.6
	set_arena_phase2_ambience(false, restore_sec)
	if vfx != null:
		vfx.clear_amber_eye_flare()
		var aura_fx := vfx.get_phase2_aura_fx()
		if is_instance_valid(aura_fx):
			aura_fx.set_active(false)
	if _true_death_state != null and state_machine != null:
		state_machine.transition_to(&"JarlTrueDeath")
		return
	if _death_fx != null:
		_death_fx._on_died()
	if _loot_drop != null:
		_loot_drop._on_died()
	super()


## JarlTrueDeath gọi sau khi kết thúc animation General/Death_A và nhả camera, giữ nguyên xác trên sàn.
func finish_true_death_rewards() -> void:
	if _preview_active:
		_preview_active = false
		external_forces_enabled = true
		var body_col := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
		if body_col != null:
			body_col.disabled = false
		target = _preview_saved_target
		_preview_saved_target = null
		if hurtbox != null:
			hurtbox.invulnerable = _preview_saved_invulnerable
			hurtbox.monitorable = true
		if vfx != null:
			var halo := vfx.get_phase2_halo_mesh()
			if is_instance_valid(halo):
				halo.visible = _phase_two_active
			vfx.set_phase2_ambient_fx_visible(_phase_two_active)
		set_physics_process(true)
		if state_machine != null:
			state_machine.transition_to(&"Idle")
		preview_finished.emit()
		return
	if _true_death_emitted:
		return
	_true_death_emitted = true
	if _loot_drop != null:
		_loot_drop._on_died()
	died.emit(self)


func _find_active_player() -> Node3D:
	if not is_inside_tree():
		return null
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	return p


func _on_hurtbox_intercepted(info: DamageInfo) -> bool:
	if not is_shield_blocking():
		return false
	if info.type == DamageInfo.Type.FIRE:
		# Bỏ qua tick cháy DoT còn sót khi vừa dựng lại khiên 10s.
		if not info.staggers:
			return true
		_shield_state.on_fire_break()
		return true
	if info.source is Player and info.attack != null:
		var melee_elem := (info.source as Player).get_active_melee_element_id()
		if melee_elem == &"fire":
			_shield_state.on_fire_break()
			return true
	if info.type == DamageInfo.Type.WIND or info.type == DamageInfo.Type.ICE:
		_shield_state.on_element_nullified(vfx.get_shield_world_pos() if vfx != null else global_position)
		return true
	_shield_state.on_blocked_physical(info)
	return true


func _on_burnable_ignited() -> void:
	if is_shield_blocking():
		_shield_state.on_fire_break()


func _cancel_effects(dead_enemy: Enemy) -> void:
	super(dead_enemy)
	_preview_active = false
	_preview_phase2_blink = false
	if ice_fx != null:
		ice_fx.cancel_all(true)
	if vfx != null:
		vfx.clear_phase2_blink_fx()
		vfx.clear_bone_pose_overrides()
		vfx.clear_bone_pose_offsets()
		vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
