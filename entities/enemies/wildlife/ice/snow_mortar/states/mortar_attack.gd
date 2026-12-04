class_name MortarAttack
extends State
## Pháo Tuyết không di chuyển: chỉ quay mặt về cáo, nạp đạn rồi bắn cầu tuyết rơi xuống chỗ cáo đứng lúc bắn.
## Cáo đứng sát vẫn bị bắn (pháo cối bắn thẳng lên). Dùng làm cả chase_state lẫn attack_state.

enum Phase { AIM, WINDUP }

@export var data: MortarAttackData

var _mob: SnowMortar
var _phase: Phase = Phase.AIM
var _remaining: float = 0.0


func _ready() -> void:
	_mob = owner as SnowMortar


func enter(_previous: StringName) -> void:
	_phase = Phase.AIM
	_mob.play_anim(&"Idle")


func physics_update(delta: float) -> void:
	_mob.apply_gravity(delta)
	if _mob.should_give_up_chase():
		_mob.forget_target()
		state_machine.transition_to(&"Idle")
		return
	_mob.face_direction(_mob.direction_to_target(), delta)
	_remaining -= delta
	match _phase:
		Phase.AIM:
			if _mob.can_attack():
				_mob.start_attack_cooldown()
				_phase = Phase.WINDUP
				_remaining = data.windup_time
				_mob.play_windup(data.windup_time)
			elif not _mob.is_action_playing():
				_mob.play_anim(&"Idle")
		Phase.WINDUP:
			if _remaining <= 0.0:
				_phase = Phase.AIM
				_mob.fire_shell(_mob.target.global_position, data)
				_mob.play_action(&"Fire", 1.0, 0.0)
