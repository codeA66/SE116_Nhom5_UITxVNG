class_name StylizedFlame
extends Node3D
## Ngọn lửa trang trí kiểu arena boss hổ: hai tấm cắt chéo dùng shader lửa + tàn lửa bay lên.
## Dùng chung cho đuốc, lửa trại mọi map. Đèn để scene ngoài tự đặt (mỗi chỗ cần tầm chiếu khác nhau).

## Cỡ một tấm lửa (rộng, cao) tính bằng m
@export var flame_size: Vector2 = Vector2(0.7, 1.15):
	set(value):
		flame_size = value
		_apply()
## Số tàn lửa cùng lúc; 0 thì tắt hạt
@export_range(0, 40, 1) var ember_amount: int = 8:
	set(value):
		ember_amount = value
		_apply()

@onready var _cards: Array[MeshInstance3D] = [$CardA, $CardB]
@onready var _embers: CPUParticles3D = $Embers


func _ready() -> void:
	_apply()


func _apply() -> void:
	if not is_node_ready():
		return
	# mỗi ngọn giữ mesh riêng để chỉnh cỡ không kéo theo ngọn khác (mesh chỉ 2 tam giác, rất nhẹ)
	var mesh := _cards[0].mesh as QuadMesh
	if mesh.size != flame_size:
		mesh = mesh.duplicate() as QuadMesh
		mesh.size = flame_size
	for card: MeshInstance3D in _cards:
		card.mesh = mesh
		card.position.y = flame_size.y * 0.5 - 0.02
	_embers.emitting = ember_amount > 0
	if ember_amount > 0:
		_embers.amount = ember_amount
	_embers.emission_box_extents = Vector3(flame_size.x * 0.2, 0.05, flame_size.x * 0.2)
