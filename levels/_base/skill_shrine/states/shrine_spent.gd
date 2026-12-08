extends SkillShrineState
## Học xong: đèn tắt dần (nơi này đã cạn sức mạnh), rồi dịch chuyển sang phòng kế tiếp.
## Không rút màu / phủ sương màn hình: lớp phủ đọc screen texture vẽ hỏng trên bản web (màn xanh nhạt che kín, 08/12/2026).
## Khoá điều khiển suốt đoạn này (không cho bỏ qua, không cho đi lạc giữa lúc dịch chuyển).

var _run: int = 0


func enter(_previous: StringName) -> void:
	_run += 1
	var run := _run
	var player := shrine.player
	if is_instance_valid(player):
		player.set_controls_enabled(false)
	shrine.set_presence(0.0, 0.0, 0.0, false, shrine.spent_time)
	await get_tree().create_timer(shrine.spent_time).timeout
	if run != _run:
		return
	await shrine.warp_to_arrival()
	if is_instance_valid(player):
		player.set_controls_enabled(true)
	if run == _run:
		state_machine.transition_to(&"Dormant")


func exit() -> void:
	_run += 1
