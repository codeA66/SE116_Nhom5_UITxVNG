class_name SoulLights
extends Node3D
## Sáu ngọn đèn nhỏ bay quanh cáo trong trận cuối, thay cho sáu người đứng giữa sân. Đèn tắt = họ đang lấy hơi, sáng đủ
## sáu ngọn = thổi được. Người chơi nhìn đèn là biết, không cần chữ.
## Hiệu năng: chỉ chạy _process trong lúc đang hiện.

@export var lamps: Array[BoatLamp] = []

@export_group("Bay quanh")
@export_range(0.2, 10.0, 0.05, "suffix:m") var radius: float = 1.5
@export_range(0.0, 10.0, 0.05, "suffix:m") var height: float = 1.5
@export_range(0.0, 10.0, 0.05, "suffix:rad/s") var turn_speed: float = 0.9
## Càng lớn càng bám sát cáo
@export_range(0.5, 60.0, 0.5) var follow_speed: float = 7.0
@export_range(0.0, 1.0, 0.01, "suffix:m") var bob: float = 0.12
@export_range(0.05, 3.0, 0.05, "suffix:s") var appear_time: float = 0.4

var _player: Player
var _angle: float = 0.0
var _size: Tween
var _refill: Tween


func _ready() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		set_process(false)
		return
	var target: Vector3 = _player.get_global_transform_interpolated().origin
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))
	_angle = fposmod(_angle + turn_speed * delta, TAU)
	for i: int in lamps.size():
		var angle: float = _angle + TAU * float(i) / float(lamps.size())
		lamps[i].position = Vector3(cos(angle) * radius, height + sin(angle * 2.0) * bob, sin(angle) * radius)


func count_lit() -> int:
	return lamps.filter(func(lamp: BoatLamp) -> bool: return lamp.lit).size()


## Tụ lại quanh cáo. Gọi khi đang hiện thì không làm gì
func gather(player: Player) -> void:
	if visible:
		return
	_player = player
	global_position = player.global_position
	show()
	set_process(true)
	_grow(0.01, 1.0, Tween.TRANS_BACK)


## Vừa thổi xong: tắt hết rồi sáng lại từng ngọn, ngọn cuối sáng đúng lúc đủ time giây
func refill(time: float) -> void:
	_set_lit(false)
	_refill = create_tween()
	for lamp: BoatLamp in lamps:
		_refill.tween_interval(maxf(time / float(lamps.size()), 0.01))
		_refill.tween_callback(_light.bind(lamp))


func light_all() -> void:
	_set_lit(true)


func scatter() -> void:
	if not visible:
		return
	# Không dùng TRANS_BACK: nảy quá đà lúc thu nhỏ sẽ lật cỡ thành số âm
	_grow(scale.x, 0.01, Tween.TRANS_QUAD)
	_size.tween_callback(hide)
	_size.tween_callback(set_process.bind(false))


func _light(lamp: BoatLamp) -> void:
	lamp.lit = true


func _set_lit(lit: bool) -> void:
	if _refill:
		_refill.kill()
	for lamp: BoatLamp in lamps:
		lamp.lit = lit


func _grow(from: float, to: float, curve: Tween.TransitionType) -> void:
	if _size:
		_size.kill()
	scale = Vector3.ONE * from
	_size = create_tween()
	_size.tween_property(self, ^"scale", Vector3.ONE * to, appear_time).set_trans(curve).set_ease(Tween.EASE_OUT)
