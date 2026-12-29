class_name EchoRest
extends ShardEcho
## Mảnh ở Động Băng: một ngày làm việc xong. Ông gõ một tiếng ngân dài, con voi về nằm bên đống lửa, ông ngồi tựa vào chân nó.
## Đây là lúc người chơi học được: một tiếng ngân dài nghĩa là "nghỉ thôi".

@export var elephant: ElephantShade
@export var caller: ElephantCaller
@export var anvil: CallAnvil
## Chỗ voi nằm
@export var bed: Marker3D
## Chỗ ông ngồi tựa
@export var seat: Marker3D
@export_range(0.05, 5.0, 0.05, "suffix:s") var fade_time: float = 0.7
@export_range(0.0, 3.0, 0.05, "suffix:m") var seat_depth: float = 0.42
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var seat_lean: float = deg_to_rad(20.0)
@export_range(0.0, 10.0, 0.1, "suffix:s") var asleep_time: float = 2.0


func _play() -> void:
	elephant.stand()
	elephant.appear(fade_time)
	caller.rise(anvil.global_position)
	caller.called = 0.0
	anvil.rise(fade_time)
	await _pause(fade_time)
	await caller.strike(anvil.ring.bind(CallAnvil.Ring.REST)).finished
	elephant.walk_to(bed.global_position)
	await caller.walk_to([seat.global_position]).finished
	var lying: float = elephant.lie_down()
	caller.face(elephant.global_position + elephant.global_basis.z * 4.0)
	await _pause(caller.turn_time)
	caller.let_go(0.4)
	caller.sit(seat_depth, seat_lean, lying * 0.5)
	await _pause(lying + asleep_time)
	elephant.vanish(fade_time * 2.0)
	anvil.vanish(fade_time * 2.0)
	caller.depart()
	await _pause(maxf(fade_time * 2.0, caller.leave_time) + 0.1)
