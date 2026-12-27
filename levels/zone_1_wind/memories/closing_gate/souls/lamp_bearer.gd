class_name LampBearer
extends MemoryShade
## Người cầm đèn đi sau cùng trên cầu, chính là thầy của Foxy (dáng theo tranh mở đầu). Thấy cổng không giữ được lâu nữa thì
## dừng lại, quay mặt về phía bão, giơ đèn chặn tiếng gọi cho người khác vào. Bão tan thì tới gõ cửa ba tiếng; không ai mở.
## Quay sang hạ đèn soi chân cáo, đúng cử chỉ trong tranh mở đầu, để đèn lại rồi tan đi xuyên qua cánh cửa.
## Khớp lời Người Gác Cổng ("có tiếng gõ, ba tiếng, rất khẽ... tiếng gõ ở phía sau mình").

signal knocked(count: int)

const GALE: StringName = &"gale"

@export var lamp: BoatLamp
@export var lamp_light: OmniLight3D
@export var knock_sound: AudioStreamPlayer3D

@export_group("Tay cầm đèn")
## Gốc ở vai; tan và hiện cùng lúc với thân
@export var arm: MeshInstance3D
## Bàn tay, con của arm: đỉnh quai đèn treo vào đây
@export var hand: Marker3D
## Đỉnh quai cao hơn đáy đèn bấy nhiêu (chưa nhân tỉ lệ của đèn)
@export_range(0.0, 3.0, 0.01, "suffix:m") var handle_height: float = 0.61
## Góc tay: xách bình thường, giơ lên chặn bão, hạ xuống soi chân
@export_range(-150.0, 90.0, 1.0, "radians_as_degrees") var carry_angle: float = deg_to_rad(-30.0)
@export_range(-150.0, 90.0, 1.0, "radians_as_degrees") var raise_angle: float = deg_to_rad(-95.0)
@export_range(-150.0, 90.0, 1.0, "radians_as_degrees") var lower_angle: float = deg_to_rad(38.0)

@export_group("Chặn bão")
## Đèn bùng sáng gấp bấy nhiêu lần
@export_range(1.0, 10.0, 0.1) var flare: float = 3.2
@export_range(0.05, 3.0, 0.05, "suffix:s") var flare_time: float = 0.5

@export_group("Gõ cửa")
@export_range(0.2, 10.0, 0.1, "suffix:m/s") var to_door_speed: float = 4.2
@export_range(1, 9) var knocks: int = 3
@export_range(0.2, 3.0, 0.05, "suffix:s") var knock_interval: float = 0.85
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var knock_angle: float = deg_to_rad(9.0)
## Đợi có ai mở không
@export_range(0.0, 10.0, 0.1, "suffix:s") var listen_time: float = 1.3

@export_group("Để đèn lại")
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var bow_angle: float = deg_to_rad(20.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var bow_time: float = 0.8
## Cúi soi chân cáo bấy lâu: đủ để người chơi nhận ra cử chỉ quen
@export_range(0.0, 5.0, 0.05, "suffix:s") var light_hold: float = 1.3
@export_range(0.05, 5.0, 0.05, "suffix:s") var vanish_time: float = 1.5

## 0 = trời lặng, 1 = bão thổi thẳng vào mặt, áo bay ngược ra sau
var gale: float = 0.0:
	set(value):
		gale = value
		_share(GALE, value)

var _calm_energy: float = 0.0
var _arm_tween: Tween
var _entrance: Vector3 = Vector3.ZERO
var _holding_lamp: bool = true


func _ready() -> void:
	super()
	_calm_energy = lamp_light.light_energy
	_pose_arm(carry_angle)
	_entrance = global_position


## Đứng sẵn ở at mà không ai thấy (tan hết, đèn tắt): vẫn được vẽ nên shader dịch xong ngay lúc màn còn kín mực, tới khi
## thầy hiện ra thì game không khựng
func wait_unseen(at: Vector3) -> void:
	global_position = at
	fade = 1.0
	lamp.hide()


func appear() -> void:
	global_position = _entrance
	reset_physics_interpolation()
	fade = 0.0
	lamp.show()


## Quay về phía bão, giơ đèn lên, đèn bùng sáng, áo bay ngược ra sau
func hold_back(storm: Vector3) -> void:
	await face(storm).finished
	_move_arm(raise_angle, flare_time)
	_blow_cloak(1.0, flare_time)
	await _glow(_calm_energy * flare, flare_time).finished


func walk_to_door(points: Array[Vector3]) -> Tween:
	walk_speed = to_door_speed
	return walk_to(points)


func calm_down(time: float) -> void:
	_glow(_calm_energy, time)
	_blow_cloak(0.0, time)
	_move_arm(carry_angle, time)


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


## Chỗ đèn chạm đất khi cúi xuống ở đây, mặt quay về phía savior (toạ độ thế giới)
func lamp_landing(savior: Vector3) -> Vector3:
	var way: Vector3 = savior - global_position
	var stoop := Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, bow_angle)
	var reach: Vector3 = arm.position + Basis(Vector3.RIGHT, lower_angle) * hand.position
	var landing: Vector3 = global_position + stoop * reach
	return Vector3(landing.x, global_position.y, landing.z)


## Cúi xuống hạ đèn soi chân cáo rồi để đèn lại ở at (lấy từ lamp_landing). Gọi sau khi đã quay mặt về phía cáo
func leave_lamp(at: Vector3) -> void:
	if _arm_tween:
		_arm_tween.kill()
	_holding_lamp = false
	lamp.reparent(get_parent())
	_restart_tween()
	_tween.tween_property(self, ^"rotation:x", bow_angle, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_method(_pose_arm, arm.rotation.x, lower_angle, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(lamp, ^"global_position", at, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(lamp, ^"rotation:x", 0.0, bow_time)
	_tween.tween_interval(maxf(light_hold, 0.01))
	_tween.tween_property(self, ^"rotation:x", 0.0, bow_time).set_trans(Tween.TRANS_SINE)
	await _tween.finished


## Đi xuyên qua cánh cổng (through) rồi tan
func pass_through(through: Vector3) -> void:
	await face(through).finished
	create_tween().tween_property(self, ^"fade", 1.0, vanish_time)
	walk_speed = global_position.distance_to(through) / vanish_time
	await walk_to([through]).finished
	hide()


func _glow(energy: float, time: float) -> Tween:
	var tween: Tween = create_tween()
	tween.tween_property(lamp_light, ^"light_energy", energy, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)
	return tween


func _blow_cloak(strength: float, time: float) -> void:
	create_tween().tween_property(self, ^"gale", strength, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)


func _move_arm(angle: float, time: float) -> void:
	if _arm_tween:
		_arm_tween.kill()
	_arm_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_arm_tween.tween_method(_pose_arm, arm.rotation.x, angle, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)


## Đèn treo thẳng đứng dưới bàn tay dù tay đang ở góc nào
func _pose_arm(angle: float) -> void:
	arm.rotation.x = angle
	if _holding_lamp:
		lamp.position = arm.transform * hand.position + Vector3.DOWN * handle_height * lamp.scale.y


func _share(parameter: StringName, value: float) -> void:
	super(parameter, value)
	if arm != null:
		arm.set_instance_shader_parameter(parameter, value)
