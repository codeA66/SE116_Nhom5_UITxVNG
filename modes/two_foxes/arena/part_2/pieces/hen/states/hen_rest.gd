extends HenState
## Mổ xong đứng hả hê tới khi trứng bị trộm lại. Đứng canh thì đứa vừa dậy sẽ bị mổ mãi không thoát.

const GLOAT_RATE := 16.0

var _elapsed: float = 0.0
var _head_start: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_head_start = 0.0
	hen.egg.warn(INF)


func physics_update(delta: float) -> void:
	_elapsed += delta
	hen.visual.rotation.x = move_toward(hen.visual.rotation.x, 0.0, delta * 3.0)
	hen.visual.rotation.z = sin(_elapsed * GLOAT_RATE) * 0.1
	if hen.egg.holder:
		_head_start += delta
	if _head_start >= hen.rest_time:
		state_machine.transition_to(&"Chase")
