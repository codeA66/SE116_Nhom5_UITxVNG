class_name FrozenShell
extends Node3D
## Khối băng bọc quái lúc bị đóng băng: nghe state_changed của quái, vào state Frozen thì dựng khối vừa hộp bao model
## (Enemy.get_model_aabb), ra khỏi Frozen thì khối vỡ thành mảnh rồi ẩn. Không chạy _process.

## Quái chủ; trống = lấy node cha
@export var enemy: Enemy
## State đóng băng của quái
@export var frozen_state: StringName = EnemyState.FROZEN
## Khối to hơn hộp bao model chừng này lần mỗi chiều
@export_range(1.0, 1.6, 0.01) var padding: float = 1.12
## Khối hiện ra mất bao lâu (s)
@export_range(0.01, 1.0, 0.01) var appear_time: float = 0.12
## Lúc vỡ, khối phồng rồi biến mất trong chừng này giây
@export_range(0.01, 1.0, 0.01) var shatter_time: float = 0.15

var _tween: Tween
var _box_scale := Vector3.ONE

@onready var _block: MeshInstance3D = $Block
@onready var _shards: GPUParticles3D = $Shards
@onready var _shatter_sfx: AudioStreamPlayer3D = $ShatterSfx


func _ready() -> void:
	top_level = true
	visible = false
	if enemy == null:
		enemy = get_parent() as Enemy
	if enemy:
		# state_machine của quái là @onready, chưa gán lúc con _ready: lấy thẳng node
		(enemy.get_node(^"StateMachine") as StateMachine).state_changed.connect(_on_state_changed)


## Hộp bao (toạ độ thế giới) của khối băng
func get_world_aabb() -> AABB:
	return _block.global_transform * _block.get_aabb()


func _on_state_changed(from: StringName, to: StringName) -> void:
	if to == frozen_state:
		_encase()
	elif from == frozen_state:
		_shatter()


func _encase() -> void:
	var box := enemy.get_model_aabb()
	global_transform = Transform3D(Basis.IDENTITY, box.get_center())
	# Hộp mesh 1 m: scale = kích thước hộp bao, chừa padding; tối thiểu chút cho model rất nhỏ
	_box_scale = (box.size * padding).max(Vector3.ONE * 0.1)
	visible = true
	_block.visible = true
	_block.scale = _box_scale * 0.6
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_block, ^"scale", _box_scale, appear_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shatter() -> void:
	if not visible:
		return
	var mat := _shards.process_material as ParticleProcessMaterial
	if mat:
		mat.emission_box_extents = _box_scale * 0.5
	_shards.restart()
	_shatter_sfx.play()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_block, ^"scale", _box_scale * 1.15, shatter_time)
	_tween.tween_callback(_block.hide)
	_tween.tween_interval(_shards.lifetime)
	_tween.tween_callback(hide)
