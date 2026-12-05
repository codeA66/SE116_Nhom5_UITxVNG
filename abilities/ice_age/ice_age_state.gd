extends PlayerState
## Băng Giá (phím V, kiểu chiêu V trái băng): Foxy đứng lại, đập xuống đất; tới mốc active_start thì vòng băng lan
## quanh chân, quái trong vòng trúng đòn và bị đóng băng. Vùng trúng + gai băng là IceAgeArea (node con, dùng lại
## mỗi lần, không tạo mới). State chỉ lo nhịp ra chiêu; quái đóng băng do Enemy.freeze() / state Frozen của quái.
## Đặt trong nhánh kỹ năng (không ở states/action) vì thư mục đó đã đủ mục.

var _data: IceAgeData
var _elapsed: float = 0.0
var _cast: bool = false

@onready var _area: IceAgeArea = $IceAgeArea


func enter(_previous: StringName) -> void:
	_data = player.start_skill(IceAgeData.ID) as IceAgeData
	_elapsed = 0.0
	_cast = false
	player.play_action(_data.animation, _data.anim_speed)


func physics_update(delta: float) -> void:
	_elapsed += delta
	player.apply_gravity(delta)
	player.move_toward_direction(Vector3.ZERO, delta)

	if not _cast and _elapsed >= _data.get_cast_time():
		_cast = true
		_area.cast(_data, player.global_position)

	# Băng đã lan thì được hủy phần thu chiêu bằng dash
	if _cast and player.can_dash():
		state_machine.transition_to(DASH)
		return

	if _elapsed >= _data.duration:
		if not player.is_on_floor():
			state_machine.transition_to(FALL)
		elif player.get_move_direction().is_zero_approx():
			state_machine.transition_to(IDLE)
		else:
			state_machine.transition_to(RUN)
