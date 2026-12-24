class_name TwoFoxState
extends State
## State của TwoFox. Dây chỉ hỏi ba câu dưới đây, nên thêm state mới không phải sửa RopeLink.

var fox: TwoFox


func _ready() -> void:
	fox = owner as TwoFox
	assert(fox != null, "TwoFoxState phải nằm trong scene TwoFox")


## Bám chắc, dây không kéo đi được
func anchors_rope() -> bool:
	return false


## Dây căng thì có bị kéo theo không
func takes_rope_pull() -> bool:
	return true


func is_off_ground() -> bool:
	return false


## Rời đất nhưng sắp đáp xuống lại: bạn đang treo thì chờ, chưa rơi theo
func lands_soon() -> bool:
	return false


## Phần chung của các state đứng trên đất: rơi khỏi mép, ghì, kỹ năng, lăn. Trả true nếu đã đổi state
func try_ground_actions(allow_brace: bool = true) -> bool:
	if not fox.has_ground():
		fox.leave_ground()
		return true
	if fox.input.consume(FoxInput.Command.ROLL) and fox.can_roll():
		state_machine.transition_to(&"Roll")
		return true
	if fox.input.consume(FoxInput.Command.SKILL):
		state_machine.transition_to(fox.skill_state)
		return true
	if allow_brace and fox.is_held(FoxInput.Command.BRACE):
		state_machine.transition_to(&"Brace")
		return true
	return false


func to_ground_state() -> void:
	if not fox.has_ground():
		fox.leave_ground()
	elif fox.get_move_direction().is_zero_approx():
		state_machine.transition_to(&"Idle")
	else:
		state_machine.transition_to(&"Run")
