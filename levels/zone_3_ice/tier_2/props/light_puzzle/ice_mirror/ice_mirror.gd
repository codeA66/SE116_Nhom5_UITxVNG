class_name IceMirror
extends LightBeamTarget
## Gương băng hai mặt: bấm tương tác thì xoay thêm 1 nấc quanh trục đứng. Tia chạm gương bị phản xạ qua mặt gương
## (pháp tuyến = +Z cục bộ của Pivot, lúc nấc 0 trùng +Z của gương). Xoay xong mới báo nguồn sáng dò lại tia.

signal rotated(step: int)

@export_range(2, 64, 1) var step_count: int = 8
@export_range(1.0, 180.0, 0.5) var step_degrees: float = 45.0
@export var start_step: int = 0
## Thời gian quay 1 nấc (0 = tức thì)
@export_range(0.0, 2.0, 0.01) var rotate_time: float = 0.25
## Gương cố định (đặt sẵn góc, không cho xoay)
@export var locked: bool = false

var _step: int = 0
var _angle: float = 0.0
var _tween: Tween

@onready var _pivot: Node3D = $Pivot
@onready var _visual: Node3D = $Model.find_child("Mirror", true, false) as Node3D
@onready var _interactable: InteractableComponent = $InteractableComponent


func _ready() -> void:
	_step = posmod(start_step, step_count)
	_apply_angle(_angle_of(_step))
	_interactable.enabled = not locked
	_interactable.interacted.connect(_on_interacted)


func get_step() -> int:
	return _step


func set_step(step: int) -> void:
	_step = posmod(step, step_count)
	var target := _angle_of(_step)
	# quay theo đường ngắn nhất từ góc đang hiện
	target = _angle + wrapf(target - _angle, -PI, PI)
	if _tween and _tween.is_valid():
		_tween.kill()
	if rotate_time <= 0.0 or not is_inside_tree():
		_apply_angle(target)
		_finish_rotation()
		return
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_apply_angle, _angle, target, rotate_time)
	_tween.finished.connect(_finish_rotation)


func redirect(direction: Vector3, _hit_point: Vector3, _hit_normal: Vector3) -> Vector3:
	var normal := _pivot.global_basis.z
	normal.y = 0.0
	if normal.is_zero_approx():
		return direction
	# gương hai mặt: bounce không phụ thuộc chiều pháp tuyến
	return direction.bounce(normal.normalized())


func _on_interacted(_interactor: Node3D) -> void:
	if locked:
		return
	set_step(_step + 1)


func _angle_of(step: int) -> float:
	return deg_to_rad(step * step_degrees)


func _apply_angle(angle: float) -> void:
	_angle = angle
	_pivot.rotation.y = angle
	if _visual:
		_visual.rotation.y = angle


func _finish_rotation() -> void:
	rotated.emit(_step)
	notify_beam_changed()
