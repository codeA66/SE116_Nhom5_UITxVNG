class_name SealTargetCompass
extends Node3D
## Mũi tên chỉ đường dưới chân player, tái sử dụng hình học chevron từ OfferingCompass.

@export var pulse_speed: float = 7.0
@export var pulse_distance: float = 0.07

var _player: Node3D
var _target: Node3D
var _arrow: Node3D
var _clock: float = 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arrow = OfferingCompass.create_chevron_arrow("ToRemainingSeal", 0.042)
	add_child(_arrow)
	_sync_state()


func set_player(player: Node3D) -> void:
	_player = player
	_sync_state()


func set_target(target: Node3D) -> void:
	_target = target
	_sync_state()


func _sync_state() -> void:
	var active := is_instance_valid(_player) and is_instance_valid(_target)
	if _arrow != null:
		_arrow.visible = active
	visible = active
	set_process(active)


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_target):
		_sync_state()
		return
	_clock += delta
	global_position = _player.get_global_transform_interpolated().origin
	var offset: Vector3 = _target.global_position - global_position
	offset.y = 0.0
	if offset.length_squared() < 0.001:
		return
	var direction := offset.normalized()
	_arrow.rotation.y = atan2(direction.x, direction.z)
	_arrow.position = direction * sin(_clock * pulse_speed) * pulse_distance
