extends HenState
## Ngửa cổ lấy đà rồi mổ vào chỗ đã nhắm: vòng đỏ hiện trước để còn né.

var _elapsed: float = 0.0
var _struck: bool = false


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_struck = false
	var thief := hen.egg.get_thief()
	# Vận tốc thật: đứa đang bị dây ghìm chạy tại chỗ thì không nhắm đón đầu
	var motion := thief.get_real_velocity()
	hen.peck_point = thief.global_position + Vector3(motion.x, 0.0, motion.z) * hen.lead_time
	hen.telegraph.global_position = hen.peck_point + Vector3.UP * 0.1
	hen.telegraph.visible = true
	hen.visual.position.y = 0.0
	hen.velocity = Vector3.ZERO
	hen.cluck()


func exit() -> void:
	hen.telegraph.visible = false


func physics_update(delta: float) -> void:
	_elapsed += delta
	hen.face(hen.peck_point - hen.global_position, delta)
	if _elapsed < hen.windup_time:
		hen.visual.rotation.x = -0.45 * minf(_elapsed / (hen.windup_time * 0.6), 1.0)
		return
	hen.visual.rotation.x = lerpf(-0.45, 0.95, minf((_elapsed - hen.windup_time) / hen.strike_time, 1.0))
	if not _struck and _elapsed >= hen.windup_time + hen.strike_time:
		_struck = true
		hen.strike()
		state_machine.transition_to(&"Rest")
