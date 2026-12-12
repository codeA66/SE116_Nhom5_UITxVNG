class_name TutorialCourse
extends Node
## Luật an toàn của khu tutorial. Đặt làm con trực tiếp của ZoneRoot.
## - Sàn máu: còn bật thì máu không xuống dưới 1 (người mới không chết khi đang học).
## - Chết khi sàn máu tắt: hồi sinh tại chỗ ở respawn_point, không tải lại khu, không về checkpoint.
## - save_quietly(): ghi file mà không đặt checkpoint, để thoát giữa khu không mất vũ khí đã nhặt.

## Phát sau khi player hồi sinh tại chỗ (đặt lại quái của chặng đang chơi)
signal player_revived

## Bật: máu dừng ở 1 thay vì chết
@export var health_floor: bool = true
## Nơi hồi sinh khi chết
@export var respawn_point: Marker3D

var _player: Player


func _ready() -> void:
	var zone := get_parent() as ZoneRoot
	if zone:
		zone.player_spawned.connect(_on_player_spawned)


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.unregister_local_respawn(_revive)


func set_respawn_point(marker: Marker3D) -> void:
	respawn_point = marker


func set_health_floor(on: bool) -> void:
	health_floor = on


func save_quietly() -> void:
	GameState.commit_progress()


func _on_player_spawned(player: Player) -> void:
	_player = player
	player.health.health_changed.connect(_on_health_changed)
	player.register_local_respawn(_revive)


func _on_health_changed(current: int, _max_value: int) -> void:
	# health_changed phát trước died trong take_damage: nâng lên 1 ở đây thì died không phát
	if health_floor and current <= 0:
		_player.health.set_current_health(1)


func _revive(player: Player) -> void:
	if respawn_point == null:
		push_warning("TutorialCourse: chưa có respawn_point, hồi sinh tại vị trí cũ")
		player.revive_locally(player.global_position, -player.global_basis.z)
	else:
		player.revive_locally(respawn_point.global_position, -respawn_point.global_basis.z)
	player_revived.emit()
