class_name LampBearer
extends MemoryShade
## Người cầm đèn đi sau cùng trên cầu. Thấy cổng không giữ được lâu nữa thì dừng lại, quay mặt về phía bão, giơ đèn chặn
## tiếng gọi cho người khác vào. Bão tan thì tới gõ cửa ba tiếng; không ai mở. Để đèn lại trước cổng rồi tan đi xuyên qua
## cánh cửa. Khớp lời Người Gác Cổng ("có tiếng gõ, ba tiếng, rất khẽ... tiếng gõ ở phía sau mình").

signal knocked(count: int)

@export var lamp: BoatLamp
@export var lamp_light: OmniLight3D
@export var knock_sound: AudioStreamPlayer3D

@export_group("Chặn bão")
## Đèn bùng sáng gấp bấy nhiêu lần
@export_range(1.0, 10.0, 0.1) var flare: float = 3.2
@export_range(0.05, 3.0, 0.05, "suffix:s") var flare_time: float = 0.5

@export_group("Gõ cửa")
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var to_door_speed: float = 3.3
@export_range(1, 9) var knocks: int = 3
@export_range(0.2, 3.0, 0.05, "suffix:s") var knock_interval: float = 0.85
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var knock_angle: float = deg_to_rad(9.0)
## Đợi có ai mở không
@export_range(0.0, 10.0, 0.1, "suffix:s") var listen_time: float = 1.3

@export_group("Để đèn lại")
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var bow_angle: float = deg_to_rad(26.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var bow_time: float = 0.5
@export_range(0.05, 5.0, 0.05, "suffix:s") var vanish_time: float = 1.5

var _calm_energy: float = 0.0


func _ready() -> void:
	super()
	_calm_energy = lamp_light.light_energy


## Quay về phía bão, đèn bùng lên
func hold_back(storm: Vector3) -> void:
	await face(storm).finished
	await _glow(_calm_energy * flare, flare_time).finished


func walk_to_door(door: Vector3) -> Tween:
	walk_speed = to_door_speed
	return walk_to([door])


func calm_down(time: float) -> void:
	_glow(_calm_energy, time)


func knock() -> void:
	for i: int in knocks:
		_restart_tween()
		_tween.tween_property(self, ^"rotation:x", knock_angle, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_callback(knock_sound.play)
		_tween.tween_property(self, ^"rotation:x", 0.0, 0.2).set_trans(Tween.TRANS_SINE)
		_tween.tween_interval(maxf(knock_interval - 0.29, 0.01))
		await _tween.finished
		knocked.emit(i + 1)
	_restart_tween()
	_tween.tween_interval(maxf(listen_time, 0.01))
	await _tween.finished


## Đặt đèn xuống at (toạ độ thế giới), cúi chào savior rồi đi xuyên qua cổng (through)
func leave_lamp(at: Vector3, savior: Vector3, through: Vector3) -> void:
	lamp.reparent(get_parent())
	_restart_tween()
	_tween.tween_property(self, ^"rotation:x", bow_angle, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(lamp, ^"global_position", at, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(lamp, ^"rotation", Vector3.ZERO, bow_time)
	_tween.tween_property(self, ^"rotation:x", 0.0, bow_time).set_trans(Tween.TRANS_SINE)
	await _tween.finished
	await face(savior).finished
	await bow(bow_angle, bow_time, 0.25).finished
	await face(through).finished
	create_tween().tween_property(self, ^"fade", 1.0, vanish_time)
	walk_speed = global_position.distance_to(through) / vanish_time
	await walk_to([through]).finished
	hide()


func _glow(energy: float, time: float) -> Tween:
	var tween: Tween = create_tween()
	tween.tween_property(lamp_light, ^"light_energy", energy, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)
	return tween
