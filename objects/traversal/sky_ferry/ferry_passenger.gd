class_name FerryPassenger
extends RemoteTransform3D
## Giữ hành khách giữa boong và quay model theo mũi thuyền.

var _player: Player

@onready var _facing: RemoteTransform3D = $Facing


func _exit_tree() -> void:
	release()


func board(player: Player) -> void:
	_player = player
	player.set_root_locked(self, true)
	player.set_combat_locked(self, true)
	player.cancel_bow_volley()
	if player.state_machine.current_state.name != PlayerState.IDLE:
		player.state_machine.transition_to(PlayerState.IDLE)
	# Boong điều khiển vị trí suốt chuyến, tránh vật lý của player cộng thêm vận tốc thuyền.
	player.set_physics_process(false)
	player.health.died.connect(release)
	player.teleport(global_position, global_basis.z)
	remote_path = get_path_to(player)
	_facing.remote_path = _facing.get_path_to(player.model)


func has_passenger() -> bool:
	return is_instance_valid(_player)


func release() -> void:
	if not has_passenger():
		return
	var player := _player
	_player = null
	remote_path = NodePath()
	_facing.remote_path = NodePath()
	if is_instance_valid(player.health):
		player.health.died.disconnect(release)
	player.set_root_locked(self, false)
	player.set_combat_locked(self, false)
	player.set_physics_process(true)
