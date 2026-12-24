extends HenState
## Ấp ổ, thở phập phồng. Trứng còn thì hiền khô.

var _time: float = 0.0


func enter(_previous: StringName) -> void:
	hen.velocity = Vector3.ZERO
	hen.visual.position.y = -0.45
	hen.visual.rotation = Vector3(0.0, hen.visual.rotation.y, 0.0)


func exit() -> void:
	hen.visual.scale = Vector3.ONE


func physics_update(delta: float) -> void:
	_time += delta
	hen.visual.scale = Vector3(1.0, 1.0 + 0.03 * sin(_time * 2.5), 1.0)
