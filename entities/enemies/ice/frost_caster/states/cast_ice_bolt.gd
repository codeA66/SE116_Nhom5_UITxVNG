extends "res://entities/enemies/_base/states/enemy_state.gd"
## Niệm và bắn IceBolt cho FrostCaster: lấy đà cast_time -> bắn theo hướng đã khoá -> nghỉ recover_time.

var _elapsed: float = 0.0
var _fired: bool = false
var _cast_time: float = 0.55
var _recover_time: float = 0.35
var _aim_dir: Vector3 = Vector3.BACK


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_fired = false
	var cfg: Variant = enemy.get(&"caster_data")
	_cast_time = float(cfg.get(&"cast_time"))
	_recover_time = float(cfg.get(&"recover_time"))
	_aim_dir = enemy.direction_to_target()
	if _aim_dir.is_zero_approx():
		_aim_dir = enemy.get_facing_direction()
	enemy.face_instantly(_aim_dir)
	enemy.set_telegraph(true)
	enemy.play_action(&"Windup")


func exit() -> void:
	enemy.set_telegraph(false)
	enemy.start_attack_cooldown()


func physics_update(delta: float) -> void:
	_elapsed += delta
	enemy.apply_gravity(delta)
	enemy.move_toward_direction(Vector3.ZERO, delta)
	if not _fired:
		var live_dir: Vector3 = enemy.direction_to_target()
		if not live_dir.is_zero_approx():
			_aim_dir = live_dir
			enemy.face_direction(_aim_dir, delta)
		if _elapsed >= _cast_time:
			_fired = true
			enemy.set_telegraph(false)
			enemy.play_action(&"Throw")
			enemy.call(&"fire_bolt", _aim_dir)
	if _fired and _elapsed >= _cast_time + _recover_time:
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else IDLE)
