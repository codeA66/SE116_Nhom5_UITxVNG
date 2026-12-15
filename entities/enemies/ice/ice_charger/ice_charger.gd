class_name IceCharger
extends "res://entities/enemies/_base/enemy.gd"
## Quái lao trượt: lấy đà ngắn, khoá hướng rồi húc thẳng; đâm vào IcePillar (vỡ ngay), tường hoặc quái khác thì dừng và choáng.

signal charge_started
signal crashed(collider: Object)
signal hit_player(target: Node)
signal rammed_enemy(other: Node)
signal stun_started(duration: float)

const ChargerDataScript := preload("res://entities/enemies/ice/ice_charger/ice_charger_data.gd")
const TremorBus := preload("res://objects/ice_hazards/_base/ice_tremor_bus.gd")

@export_group("Tremor")
@export_range(0.0, 60.0, 0.5) var crash_tremor_radius: float = 22.0
@export_range(0.0, 50.0, 0.5) var crash_tremor_intensity: float = 5.0
@export_range(0.0, 50.0, 0.5) var hit_player_tremor_points: float = 4.0
@export_range(0.0, 50.0, 0.5) var ram_enemy_tremor_points: float = 5.0
@export_range(0.0, 1.0, 0.05) var crash_shake_trauma: float = 0.55

@export_group("Enemy Ram")
@export_range(0, 2000) var ram_enemy_damage: int = 200
@export_range(0.0, 25.0, 0.5) var ram_enemy_knockback: float = 10.0

var charger_data: Variant


func _ready() -> void:
	charger_data = data as ChargerDataScript
	assert(charger_data != null, "%s: EnemyData phải là IceChargerData" % name)
	attack_state = &"ChargeAttack"
	super()


func play_anim(anim_name: StringName) -> void:
	super(_resolve_clip(anim_name))


func play_action(anim_name: StringName, speed: float = 1.0, blend: float = -1.0) -> void:
	super(_resolve_clip(anim_name), speed, blend)


func _action_clip(anim_name: StringName) -> StringName:
	return _resolve_clip(anim_name)


func notify_charge_started() -> void:
	charge_started.emit()


func notify_crashed(collider: Object) -> void:
	_emit_tremor_points(crash_tremor_intensity, crash_shake_trauma)
	crashed.emit(collider)


func notify_hit_player(target_node: Node) -> void:
	_emit_tremor_points(hit_player_tremor_points, crash_shake_trauma * 0.65)
	hit_player.emit(target_node)


func notify_rammed_enemy(other: Node) -> void:
	_emit_tremor_points(ram_enemy_tremor_points, crash_shake_trauma)
	rammed_enemy.emit(other)


func notify_stun_started(duration: float) -> void:
	stun_started.emit(duration)


func _resolve_clip(logical_name: StringName) -> StringName:
	if charger_data == null:
		return logical_name
	match logical_name:
		EnemyState.ANIM_IDLE:
			return charger_data.anim_idle
		EnemyState.ANIM_WALK:
			return charger_data.anim_walk
		EnemyState.ANIM_RUN:
			return charger_data.anim_run
		EnemyState.ANIM_HURT:
			return charger_data.anim_hurt
		EnemyState.ANIM_DEATH:
			return charger_data.anim_death
		&"ChargeWindup":
			return charger_data.anim_charge_windup
		&"Stunned":
			return charger_data.anim_stunned
	return logical_name


func _emit_tremor_points(points: float, shake: float) -> void:
	if crash_tremor_radius > 0.0 and points > 0.0:
		TremorBus.emit_tremor(global_position, crash_tremor_radius, points, self)
	if shake > 0.0:
		ScreenShake.add_trauma_at(shake, global_position, 10.0, 26.0)
