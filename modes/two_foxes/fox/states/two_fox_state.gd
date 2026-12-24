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


## Chơi online: cáo ở máy kia đang ở đâu sau ahead giây kể từ tin gần nhất. State đi theo đường cong thì tự tính lại
func extrapolate(from: Vector3, velocity: Vector3, ahead: float) -> Vector3:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * ahead
	if motion.is_zero_approx() or fox.link == null:
		return from + motion
	# Đoán lố ra khỏi mép thì dây tưởng bạn hụt chân: đứng lại ở chỗ chắc chắn có đất
	return from + motion if fox.link.find_ground(from + motion, from.y).is_finite() else from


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
	# Cáo không buộc dây thì không có state này
	if allow_brace and fox.is_held(FoxInput.Command.BRACE) and state_machine.has_state(&"Brace"):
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
