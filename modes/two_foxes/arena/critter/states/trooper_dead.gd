extends ShieldTrooperState
## Rơi vực thì rơi tiếp vào mây; bị chém thì bẹp xuống rồi biến mất.

const SINK_DEPTH := 9.0
const SHRINK_TIME := 0.35

var _done: bool = false


func enter(_previous: StringName) -> void:
	trooper.rope_target.enabled = false
	trooper.collision_layer = 0
	trooper.sfx.play(&"fall" if trooper.fell else &"die")
	trooper.defeated.emit(trooper)
	if trooper.fell:
		return
	trooper.velocity = Vector3.ZERO
	trooper.external_forces_enabled = false
	var tween := create_tween()
	tween.tween_property(trooper.model, "scale", Vector3(1.35, 0.25, 1.35), SHRINK_TIME * 0.4)
	tween.tween_property(trooper.model, "scale", Vector3.ONE * 0.01, SHRINK_TIME * 0.6)
	tween.tween_callback(_finish)


func physics_update(delta: float) -> void:
	if not trooper.fell or _done:
		return
	trooper.apply_gravity(delta)
	trooper.model.rotation.x += delta * 6.0
	if trooper.global_position.y < -SINK_DEPTH:
		_finish()


func _finish() -> void:
	_done = true
	trooper.visible = false
	trooper.set_physics_process(false)
