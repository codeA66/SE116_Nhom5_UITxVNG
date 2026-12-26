class_name CrumbleTile
extends AnimatableBody3D
## Phiến đất rung rồi sụp. Sụp khi có người đứng (stand_time > 0) hoặc khi phòng ra lệnh (collapse).

## Có người vừa đứng lên và phiến bắt đầu lung lay
signal stood

## Đứng lên bấy lâu thì sụp; 0 = không sụp vì có người đứng
@export var stand_time: float = 0.0
@export var shake_time: float = 0.55
@export var fall_time: float = 0.7
@export var fall_depth: float = 10.0
## Bao lâu sau thì nổi lại; 0 = nằm dưới tới khi phòng làm lại
@export var return_time: float = 0.0

var _home: Vector3
var _busy: bool = false
var _tween: Tween

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _mesh: Node3D = $Mesh
@onready var _sensor: Area3D = $Sensor


func _ready() -> void:
	_home = position
	_sensor.monitoring = stand_time > 0.0
	if stand_time > 0.0:
		_sensor.body_entered.connect(start_crumbling.unbind(1))


func collapse(delay: float = 0.0) -> void:
	if _busy:
		return
	_busy = true
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if delay > 0.0:
		_tween.tween_interval(delay)
	# Rung phần hình, không rung va chạm: người đứng trên không bị giật
	_tween.tween_method(_shake, 0.0, 1.0, shake_time)
	_tween.tween_callback(_shape.set_disabled.bind(true))
	_tween.tween_property(self, "position:y", _home.y - fall_depth, fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)
	if return_time > 0.0:
		_tween.tween_interval(return_time)
		_tween.tween_callback(restore)


## Sụp như khi có người đứng lên
func start_crumbling() -> void:
	if _busy:
		return
	collapse(maxf(stand_time - shake_time, 0.0))
	stood.emit()


func on_section_reset() -> void:
	restore()


func restore() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_busy = false
	_mesh.position = Vector3.ZERO
	position = _home
	reset_physics_interpolation()
	show()
	_shape.set_deferred(&"disabled", false)


func _shake(amount: float) -> void:
	_mesh.position = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * 0.09 * (0.4 + amount)

