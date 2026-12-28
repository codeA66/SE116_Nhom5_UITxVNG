class_name MonkeyChieftain
extends WildEnemy
## Vỗ ngực là buff 10 giây, hồi 20 giây; các cú vỗ phát sóng âm trong không gian.
@export var battlecry_radius: float = 8.0
@export var battlecry_duration: float = 10.0
@export var battlecry_cooldown: float = 20.0
@export var display_minimum_gap: float = 6.0
@export var skill_rotation: Array[StringName] = [&"leap_claw", &"boulder_throw", &"bomb_monkey_throw"]
@export_range(0.5, 8.0, 0.1) var footstep_stride_distance: float = 2.4

## Chỗ người cũ vừa hiện ra, state Recognize nhìn về đó
var recognized_at: Vector3 = Vector3.ZERO

var _battlecry_left: float = 0.0
var _display_gap_left: float = 0.0
var _rotation_index: int = 0
var _display_elapsed: float = 0.0
var _buff_applied: bool = false
var _footstep_distance: float = 0.0
@onready var peel_boost: ChieftainPeelBoost = $PeelResponse
@onready var pathfinder: ChieftainPathfinder = $Pathfinder
@onready var sfx: ActionSfxComponent = get_node_or_null(^"ActionSfxComponent") as ActionSfxComponent
@onready var boss_music: BossMusicComponent = get_node_or_null(^"BossMusicComponent") as BossMusicComponent
@onready var _boulder_emitter: ChieftainBoulderEmitter = get_node_or_null(^"BoulderEmitter") as ChieftainBoulderEmitter
@onready var _bomb_emitter: ChieftainBombEmitter = get_node_or_null(^"BombMonkeyEmitter") as ChieftainBombEmitter

func _ready() -> void:
	super()
	state_machine.state_changed.connect(_clear_push_on_attack)
	skill_started.connect(_on_skill_started)
	health.damaged.connect(_on_chieftain_damaged)
	died.connect(_on_chieftain_died)
	if _boulder_emitter != null:
		_boulder_emitter.boulder_released.connect(_on_boulder_released)


func play_sfx(event_name: StringName, volume_offset_db: float = 0.0, pitch_scale: float = 1.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	if sfx == null:
		return false
	return sfx.play(event_name, volume_offset_db, pitch_scale - 1.0, min_interval, randomize_pitch)


func play_sfx_at(event_name: StringName, world_pos: Vector3, volume_offset_db: float = 0.0, pitch_scale: float = 1.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	if sfx == null:
		return false
	return sfx.play_at(event_name, world_pos, volume_offset_db, pitch_scale - 1.0, min_interval, randomize_pitch)


func start_boss_music(fade_override: float = -1.0) -> bool:
	if boss_music == null or is_dead() or process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	return boss_music.play_phase(0, fade_override)


func stop_boss_music(fade_override: float = -1.0) -> void:
	if boss_music != null:
		boss_music.stop_music(fade_override)


func receive_rally(player: Node3D) -> void:
	super(player)
	if not is_dead():
		start_boss_music()


func _on_target_entered(body: Node3D) -> void:
	super(body)
	if not is_dead():
		start_boss_music()

func _clear_push_on_attack(_previous: StringName, _current: StringName) -> void:
	if wind_receiver and _is_committed_to_attack():
		wind_receiver.clear_push()

func resists_knockback() -> bool:
	return true

func _on_wind_pushed(_impulse: Vector3) -> void:
	if wind_receiver:
		wind_receiver.clear_push()

func _is_committed_to_attack() -> bool:
	var state := state_machine.current_state
	return state != null and (state is WildSkillAttack or state.name in [&"Attack", &"Display"])

func move_toward_direction(direction: Vector3, delta: float) -> void:
	var chasing: bool = state_machine.current_state != null and state_machine.current_state.name in [chase_state,&"Watch"]
	super(pathfinder.steer(direction) if chasing else direction,delta)
	if direction.is_zero_approx() or not is_on_floor() or is_dead() or _is_committed_to_attack():
		_footstep_distance = 0.0
		return
	var horiz_speed: float = Vector3(velocity.x, 0.0, velocity.z).length()
	if horiz_speed < 0.4:
		return
	_footstep_distance += horiz_speed * delta
	if _footstep_distance >= footstep_stride_distance:
		_footstep_distance = 0.0
		play_sfx(&"footstep_heavy", 0.0, 1.0, 0.24)

func complete_introduction() -> void:
	# Vừa diễn vỗ ngực trước trận: không lặp ngay một lần nữa khi AI bắt đầu đánh.
	_battlecry_left = maxf(_battlecry_left, battlecry_cooldown)
	_display_gap_left = maxf(_display_gap_left, display_minimum_gap)

## Người từng nuôi mình hiện ra ở at (toạ độ thế giới): khựng lại nhìn một lúc
func recognize(at: Vector3) -> void:
	var state := state_machine.current_state
	if is_dead() or state == null or state.name == EnemyState.FROZEN:
		return
	recognized_at = at
	state_machine.transition_to(&"Recognize")

func choose_skill() -> EnemySkillData:
	if skill_rotation.is_empty():
		return null
	var desired: StringName = skill_rotation[_rotation_index % skill_rotation.size()]
	for skill: EnemySkillData in wildlife.skills:
		if skill.skill_id != desired or not skill_ready(skill):
			continue
		if desired == &"leap_claw" and not pathfinder.clear_attack_path():
			continue
		return skill
	# Chờ tới tầm của đòn đang tới lượt thay vì spam mãi đòn đánh xa.
	return null

func complete_skill(skill: EnemySkillData, completed: bool, cooldown_started: bool = false) -> void:
	if completed and skill != null and not skill_rotation.is_empty():
		var idx: int = skill_rotation.find(skill.skill_id)
		if idx >= 0:
			_rotation_index = (idx + 1) % skill_rotation.size()
	super(skill, completed, cooldown_started)

func alert_pending() -> bool:
	return has_target() and _display_gap_left <= 0.0 and _battlecry_left <= 0.0

func begin_alert() -> float:
	_battlecry_left = battlecry_cooldown
	_display_gap_left = display_minimum_gap
	_display_elapsed = 0.0
	_buff_applied = false
	if battle_aura == null:
		battle_aura = MonkeyBattleAura.new()
		add_child(battle_aura)
	battle_aura.set_chant(true)
	play_sfx(&"chest_beat_roar", 0.0, 1.0, 0.4)
	return super()

func _pre_state_update(delta: float) -> void:
	super(delta)
	movement.max_speed = _base_move_speed*(1.12 if battle_buff_active() else 1.0)*peel_boost.speed_multiplier()
	_battlecry_left = maxf(_battlecry_left - delta, 0.0)
	_display_gap_left = maxf(_display_gap_left - delta, 0.0)
	var displaying: bool = state_machine.current_state != null and state_machine.current_state.name == &"Display" and not is_dead()
	if battle_aura != null: battle_aura.set_chant(displaying)
	if not displaying: return
	_display_elapsed += delta
	if not _buff_applied and _display_elapsed >= 0.85:
		_buff_applied = true
		apply_battle_buff(battlecry_duration)
		play_sfx(&"battlecry_buff")
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			var monkey: MonkeyGrunt = node as MonkeyGrunt
			if monkey != null and global_position.distance_to(monkey.global_position) <= battlecry_radius:
				monkey.apply_battle_buff(battlecry_duration)


func _on_skill_started(skill: EnemySkillData) -> void:
	if skill != null and skill.skill_id == &"leap_claw":
		play_sfx(&"leap_charge_jump")


func _on_boulder_released(volley: BoulderVolley) -> void:
	play_sfx(&"boulder_throw")
	if volley == null:
		return
	if not volley.main_impacted.is_connected(_on_boulder_main_impacted):
		volley.main_impacted.connect(_on_boulder_main_impacted)
	if not volley.shard_impacted.is_connected(_on_boulder_shard_impacted):
		volley.shard_impacted.connect(_on_boulder_shard_impacted)


func _on_boulder_main_impacted(at: Vector3) -> void:
	play_sfx_at(&"boulder_impact", at)


func _on_boulder_shard_impacted(_index: int, at: Vector3) -> void:
	play_sfx_at(&"shard_impact", at, 0.0, 1.0, 0.08)


func _on_chieftain_damaged(_amount: int) -> void:
	if not is_dead():
		play_sfx(&"hurt_grunt", 0.0, 1.0, 0.22)


func _on_chieftain_died(_enemy: Enemy) -> void:
	_footstep_distance = 0.0
	if _bomb_emitter != null:
		_bomb_emitter.cancel_active()
	stop_boss_music()
	play_sfx(&"death_collapse", 0.0, 1.0, 0.0, false)


func can_sleep_offscreen() -> bool:
	# Không cho xác Vua Khỉ bị đóng băng giữa pha ngã / giữ collider 3 giây khi ra khỏi khung hình.
	return false if is_dead() else super()
