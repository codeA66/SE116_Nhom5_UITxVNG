extends ShellBeetleState
## Rơi vực thì rơi tiếp vào mây; bị chém thì bẹp xuống rồi biến mất.

const SINK_DEPTH := 9.0
const SHRINK_TIME := 0.35

var _done: bool = false


func enter(_previous: StringName) -> void:
	beetle.rope_target.enabled = false
	beetle.collision_layer = 0
	beetle.sfx.play(&"fall" if beetle.fell else &"die")
	beetle.defeated.emit(beetle)
	if beetle.fell:
		return
	beetle.velocity = Vector3.ZERO
	beetle.external_forces_enabled = false
	var tween := create_tween()
	tween.tween_property(beetle.model, "scale", Vector3(1.35, 0.25, 1.35), SHRINK_TIME * 0.4)
	tween.tween_property(beetle.model, "scale", Vector3.ONE * 0.01, SHRINK_TIME * 0.6)
	tween.tween_callback(_finish)


func physics_update(delta: float) -> void:
	if not beetle.fell or _done:
		return
	beetle.apply_gravity(delta)
	beetle.model.rotation.x += delta * 6.0
	if beetle.global_position.y < -SINK_DEPTH:
		_finish()


func _finish() -> void:
	_done = true
	beetle.visible = false
	beetle.set_physics_process(false)
