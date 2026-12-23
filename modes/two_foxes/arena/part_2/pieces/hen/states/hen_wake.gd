extends HenState
## Phát hiện mất trứng: nhảy dựng lên, cho hai đứa vài bước chạy trước.

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	hen.cluck()
	ScreenShake.add_trauma(0.4)


func physics_update(delta: float) -> void:
	_elapsed += delta
	hen.visual.position.y = absf(sin(_elapsed * 11.0)) * 0.9
	hen.face(hen.egg.get_thief().global_position - hen.global_position, delta)
	if _elapsed >= hen.wake_time:
		state_machine.transition_to(&"Chase")
