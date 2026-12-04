class_name IcePuddle
extends Node3D
## Vũng băng trơn: ai bước vào (có BananaSlip, không kháng đẩy) thì trượt. Tự tan sau lifetime.
## Dùng lại qua ObjectPool; vào / ra vùng theo signal, không quét mỗi frame.
signal finished(puddle: IcePuddle)

@export var radius: float = 1.3
@export var lifetime: float = 5.0
## Thời gian co lại lúc tan (nằm trong lifetime)
@export var melt_time: float = 0.6
## Lớp sàn để dò mặt đất khi đặt vũng
@export_flags_3d_physics var floor_mask: int = 257

var _age: float = 0.0
var _active: bool = false
@onready var _area: Area3D = $Area
@onready var _shape: CollisionShape3D = $Area/CollisionShape3D
@onready var _visual: Node3D = $Visual


func _ready() -> void:
	set_as_top_level(true)
	_area.body_entered.connect(_on_body_entered)
	pool_released()


func _physics_process(delta: float) -> void:
	_age += delta
	var left: float = lifetime - _age
	if left <= 0.0:
		_finish()
		return
	if left < melt_time:
		var s: float = maxf(left / maxf(melt_time, 0.001), 0.05)
		_visual.scale = Vector3(radius * s, 1.0, radius * s)


func is_active() -> bool:
	return _active


## Đặt vũng tại điểm (bám xuống sàn gần nhất bên dưới)
func start(at: Vector3) -> void:
	if is_inside_tree():
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 10.0, floor_mask)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			at.y = (hit["position"] as Vector3).y
	global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.02)
	(_shape.shape as CylinderShape3D).radius = maxf(radius, 0.01)
	_visual.scale = Vector3(radius, 1.0, radius)
	_age = 0.0
	_active = true
	visible = true
	_area.set_deferred(&"monitoring", true)
	reset_physics_interpolation()
	set_physics_process(true)


func cancel() -> void:
	if _active:
		_finish()


func pool_released() -> void:
	_active = false
	visible = false
	set_physics_process(false)
	_area.set_deferred(&"monitoring", false)


func _on_body_entered(body: Node3D) -> void:
	var actor: Character = body as Character
	if not _active or actor == null or actor.banana_slip == null:
		return
	# BananaSlip tự từ chối quái kháng đẩy và người đang trượt / đã chết
	actor.banana_slip.begin()


func _finish() -> void:
	pool_released()
	finished.emit(self)
