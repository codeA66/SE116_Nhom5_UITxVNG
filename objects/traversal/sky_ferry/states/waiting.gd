extends SkyFerryState
## Đậu ở bến chờ bấm Vào thuyền. Chỉ đếm board_delay sau khi đã nhận khách.

var _board_time: float = 0.0


func enter(_previous: StringName) -> void:
	ferry.speed = 0.0
	ferry.follow(ferry.travel_route, 0.0)
	ferry.set_berth_open(true)
	_board_time = 0.0
	ferry.set_boarding_open(true)
	ferry.notify_docked()


func exit() -> void:
	ferry.set_boarding_open(false)
	ferry.set_berth_open(false)


func physics_update(delta: float) -> void:
	ferry.hover(delta)
	if ferry.has_passenger():
		_board_time += delta
		if _board_time >= ferry.data.board_delay:
			state_machine.transition_to(TRAVELLING)
	else:
		_board_time = 0.0
