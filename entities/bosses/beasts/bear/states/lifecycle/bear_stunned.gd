extends EnemyState
## Trạng thái choáng suy yếu của Vân Hùng Linh Thủ (Bear_StunnedLoop, 4 trống gió Fujin tối màu tạm thời).

var _bear: WindBear
var _timer: float = 0.0


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_timer = 0.0
	_bear.fx.hide_telegraph()
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_stunned_visual(true)
	if _bear.hitbox.is_active():
		_bear.hitbox.deactivate()
	_bear.play_action(&"Bear_StunnedLoop", 1.0, 0.14)


func exit() -> void:
	if _bear != null:
		_bear.vfx.set_stunned_visual(false)


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = move_toward(_bear.velocity.x, 0.0, 16.0 * delta)
	_bear.velocity.z = move_toward(_bear.velocity.z, 0.0, 16.0 * delta)
	_bear.move_and_slide()
	_timer += delta
	if _timer >= _bear.pending_stun_duration:
		_bear.finish_special_state()
