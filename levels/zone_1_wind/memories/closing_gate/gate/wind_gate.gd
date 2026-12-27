class_name WindGate
extends Node3D
## Cổng hai cánh nặng tự khép dần; mỗi cú gió thổi trúng đẩy hai cánh mở ra một đoạn. Hai cánh ăn khớp nhau: thổi cánh nào
## cũng mở cả hai, người chơi chỉ phải lo đúng một việc là canh nhịp.
## Mở về phía -Z của node (gió thổi theo -Z là mở). Độ mở 0..1; khe đủ rộng thì phát passable_changed.
## Ánh sáng bên trong hắt ra mạnh theo độ mở: nhìn sàn sáng hay tối là biết cổng đang ra sao.
## Hiệu năng: chỉ chạy _physics_process khi cánh đang chuyển động.

## Khe vừa đủ người lọt qua (true) hoặc vừa hẹp lại (false)
signal passable_changed(passable: bool)
## Một cú gió vừa đẩy trúng cánh cổng
signal blown
signal shut

@export var left_leaf: Node3D
@export var right_leaf: Node3D
@export var receiver: WindReceiverComponent
@export_range(10.0, 110.0, 1.0, "radians_as_degrees") var open_angle: float = deg_to_rad(84.0)

@export_group("Nhịp")
## Từ mở hết tới khép hết bấy lâu
@export_range(0.2, 60.0, 0.1, "suffix:s") var close_time: float = 9.0
## Mỗi cú thổi mở thêm chừng này
@export_range(0.0, 1.0, 0.01) var blow_gain: float = 0.6
## Tốc độ cánh bật ra khi bị thổi (độ mở mỗi giây)
@export_range(0.1, 20.0, 0.1) var open_rate: float = 2.4
## Tự khép tới đây thì dừng, chừa một khe sáng; chỉ slam() mới đóng kín
@export_range(0.0, 1.0, 0.01) var rest_openness: float = 0.12
## Mở từ mức này trở lên thì người lọt qua được
@export_range(0.0, 1.0, 0.01) var passable_openness: float = 0.42

@export_group("Ánh sáng, tiếng")
@export var glow: OmniLight3D
## Màn sáng trong khung cổng
@export var veil: MeshInstance3D
@export var creak: AudioStreamPlayer3D
## Vân xoáy trên hai cánh: sáng khi cổng còn thở theo gió, đóng kín thì tắt dần
@export var runes: StandardMaterial3D
@export var rune_meshes: Array[MeshInstance3D] = []
@export_range(0, 7) var rune_surface: int = 1
@export_range(0.05, 10.0, 0.05, "suffix:s") var runes_fade_time: float = 1.6
@export var sleeping_rune: Color = Color(0.1, 0.2, 0.23)

var openness: float = 1.0
var _glow_full: float = 0.0
var _pending: float = 0.0
var _held: bool = true
var _passable: bool = true
var _tween: Tween


func _ready() -> void:
	_glow_full = glow.light_energy
	receiver.pushed.connect(_on_pushed)
	# Bản riêng: vật liệu gốc dùng chung cho mọi thứ phát sáng của khu gió
	runes = runes.duplicate() as StandardMaterial3D
	for mesh: MeshInstance3D in rune_meshes:
		mesh.set_surface_override_material(rune_surface, runes)
	_apply()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _pending > 0.0:
		var step: float = minf(_pending, open_rate * delta)
		_pending -= step
		_set_openness(openness + step)
		if openness >= 1.0:
			_pending = 0.0
	elif not _held and openness > rest_openness:
		_set_openness(maxf(openness - delta / close_time, rest_openness))
	else:
		set_physics_process(false)


func is_passable() -> bool:
	return _passable


## Bắt đầu tự khép
func start_closing() -> void:
	_held = false
	set_physics_process(true)


## Mở thêm một đoạn, cánh bật ra mượt
func push_open(amount: float) -> void:
	if amount <= 0.0:
		return
	_stop_tween()
	_pending = minf(_pending + amount, 1.0)
	set_physics_process(true)


## Có người giữ: đưa tới độ mở này rồi đứng yên, không tự khép nữa
func hold_at(value: float, time: float) -> Tween:
	_held = true
	return _swing_to(value, time, Tween.EASE_OUT)


## Đóng sập
func slam(time: float) -> void:
	_held = true
	await _swing_to(0.0, time, Tween.EASE_IN).finished
	shut.emit()
	var fade: Tween = create_tween().set_parallel()
	fade.tween_property(runes, ^"albedo_color", sleeping_rune, runes_fade_time)
	fade.tween_property(runes, ^"emission", Color.BLACK, runes_fade_time)


func _on_pushed(impulse: Vector3) -> void:
	# Chỉ gió thổi vào trong mới mở được cánh
	if impulse.dot(-global_basis.z) <= 0.0:
		return
	creak.play()
	push_open(blow_gain)
	blown.emit()


func _swing_to(value: float, time: float, easing: Tween.EaseType) -> Tween:
	_stop_tween()
	_pending = 0.0
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(_set_openness, openness, value, maxf(time, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(easing)
	return _tween


func _stop_tween() -> void:
	if _tween:
		_tween.kill()


func _set_openness(value: float) -> void:
	openness = clampf(value, 0.0, 1.0)
	_apply()
	var passable: bool = openness >= passable_openness
	if passable != _passable:
		_passable = passable
		passable_changed.emit(passable)


func _apply() -> void:
	left_leaf.rotation.y = open_angle * openness
	right_leaf.rotation.y = -open_angle * openness
	glow.light_energy = _glow_full * openness
	veil.set_instance_shader_parameter(&"amount", openness)
