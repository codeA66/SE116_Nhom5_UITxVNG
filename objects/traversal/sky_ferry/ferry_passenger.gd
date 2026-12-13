class_name FerryPassenger
extends RemoteTransform3D
## Giữ vị trí của hành khách theo boong trong chuyến bay.

var _player: Player


func _exit_tree() -> void:
	release()


func board(player: Player) -> void:
	_player = player
	global_position = player.global_position
	player.set_root_locked(self, true)
	player.set_combat_locked(self, true)
	player.cancel_bow_volley()
	player.velocity = Vector3.ZERO
	if player.state_machine.current_state.name != PlayerState.IDLE:
		player.state_machine.transition_to(PlayerState.IDLE)
	# Boong điều khiển vị trí suốt chuyến, tránh vật lý của player cộng thêm vận tốc thuyền.
	player.set_physics_process(false)
	player.health.died.connect(release)
	remote_path = get_path_to(player)


func release() -> void:
	if not is_instance_valid(_player):
		return
	var player := _player
	_player = null
	remote_path = NodePath()
	if is_instance_valid(player.health):
		player.health.died.disconnect(release)
	player.set_root_locked(self, false)
	player.set_combat_locked(self, false)
	player.set_physics_process(true)
