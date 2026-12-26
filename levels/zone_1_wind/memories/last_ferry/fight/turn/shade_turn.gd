class_name ShadeTurn
extends EnemySummonEffect
## Người bị gọi hoá thành quái ngay tại chỗ: bóng người méo rồi sụp xuống (MemoryPassenger lo), khối mực bật dậy thành dáng
## quái, mực chảy tuột từ đầu xuống chân lộ màu thật. Không có hạt tụ lại: nhìn là biết chính người đó biến thành con quái.
## Quái thật chỉ vào cây khi mực đã chảy hết, trước đó không đánh và không bị đánh.

@export var shell_material: ShaderMaterial

@export_group("Nhịp")
## Chờ bóng người méo và sụp xong
@export_range(0.0, 3.0, 0.01, "suffix:s") var morph_delay: float = 0.4
@export_range(0.05, 3.0, 0.01, "suffix:s") var rise_time: float = 0.34
@export_range(0.0, 3.0, 0.01, "suffix:s") var hold_time: float = 0.14
@export_range(0.05, 3.0, 0.01, "suffix:s") var drain_time: float = 0.45
@export_range(0.05, 3.0, 0.01, "suffix:s") var ripple_time: float = 0.7

@export_group("Dáng")
## Khối mực lúc vừa bật lên và lúc vươn quá cỡ, trước khi về cỡ thật
@export var squashed: Vector3 = Vector3(1.4, 0.2, 1.4)
@export var stretched: Vector3 = Vector3(0.82, 1.25, 0.82)

var _enemy: Enemy
var _parent: Node
var _at: Vector3
var _ghost: Node3D
var _shell: InkShell
var _tween: Tween

@onready var _body: Node3D = $Body
@onready var _ripple: MeshInstance3D = $Ripple


func _ready() -> void:
	hide()


func _exit_tree() -> void:
	# Rời ký ức giữa lúc đang hoá: quái chưa vào cây không có cha, tự giải phóng để không rò bộ nhớ
	if is_instance_valid(_enemy) and _enemy.get_parent() == null:
		_enemy.free()
	_enemy = null


func play(enemy: Enemy, parent: Node, at: Vector3) -> void:
	_stop()
	_enemy = enemy
	_parent = parent
	_at = at
	var facing: Basis = enemy.basis.orthonormalized()
	if parent is Node3D:
		facing = (parent as Node3D).global_basis.orthonormalized() * facing
	global_transform = Transform3D(facing, at)
	show()
	_tween = create_tween()
	_tween.tween_interval(maxf(morph_delay, 0.001))
	_tween.tween_callback(_burst_up)
	_tween.tween_property(_body, ^"scale", stretched, rise_time * 0.6).from(squashed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_body, ^"scale", Vector3.ONE, rise_time * 0.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(hold_time)
	_tween.tween_callback(_start_drain)
	_tween.tween_method(_set_drain, 0.0, 1.0, drain_time)
	_tween.tween_callback(_summon)
	_tween.tween_interval(maxf(ripple_time - rise_time - hold_time - drain_time, 0.001))
	_tween.tween_callback(_finish)


func is_playing() -> bool:
	return _tween != null and _tween.is_running()


## ObjectPool: nhả về thì dừng hẳn
func pool_released() -> void:
	_stop()


func _burst_up() -> void:
	if not is_instance_valid(_enemy):
		return
	_build_ghost()
	create_tween().tween_property(_ripple, ^"instance_shader_parameters/progress", 1.0, ripple_time).from(0.0) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Bản sao hình của chính con quái, không script, không va chạm: loại quái nào cũng dùng được
func _build_ghost() -> void:
	var model := _enemy.get_node(^"Model") as Node3D
	var source := model.get_node_or_null(^"Visual") as Node3D
	if source == null:
		source = model
	_ghost = source.duplicate(0) as Node3D
	_body.add_child(_ghost)
	_ghost.transform = model.transform * (source.transform if source != model else Transform3D.IDENTITY)
	for node: Node in _ghost.find_children("*", "CollisionObject3D", true, false):
		node.queue_free()
	_shell = InkShell.new(shell_material)
	_shell.wrap(_ghost)


func _start_drain() -> void:
	if _shell != null:
		_shell.loosen()


func _set_drain(amount: float) -> void:
	if _shell != null:
		_shell.material.set_shader_parameter(&"drain", amount)


func _summon() -> void:
	_free_ghost()
	if not is_instance_valid(_enemy) or not is_instance_valid(_parent):
		_enemy = null
		return
	# Đặt chỗ trước khi vào cây: _ready của quái lấy chỗ đứng này làm nhà
	_enemy.position = (_parent as Node3D).to_local(_at) if _parent is Node3D else _at
	var enemy: Enemy = _enemy
	_enemy = null
	_parent.add_child(enemy)
	summoned.emit(enemy)


func _finish() -> void:
	hide()
	finished.emit()


func _stop() -> void:
	if _tween:
		_tween.kill()
	_free_ghost()
	hide()


func _free_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_shell = null
