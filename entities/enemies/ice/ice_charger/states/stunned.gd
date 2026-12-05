extends "res://entities/enemies/_base/states/enemy_state.gd"
## State choáng sau khi IceCharger húc trúng tường hoặc IcePillar.

var _elapsed: float = 0.0
var _duration: float = 1.6


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	var cfg: Variant = enemy.get(&"charger_data")
	_duration = float(cfg.get(&"crash_stun_time")) if cfg != null else 1.6
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	enemy.play_action(ANIM_HURT)
	enemy.call(&"notify_stun_started", _duration)


func physics_update(delta: float) -> void:
	_elapsed += delta
	enemy.apply_gravity(delta)
	var horizontal: Vector3 = Vector3(enemy.velocity.x, 0.0, enemy.velocity.z).move_toward(
		Vector3.ZERO,
		enemy.data.knockback_friction * delta
	)
	enemy.velocity.x = horizontal.x
	enemy.velocity.z = horizontal.z
	if _elapsed >= _duration:
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else IDLE)
