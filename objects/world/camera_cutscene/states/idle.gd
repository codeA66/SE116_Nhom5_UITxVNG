extends CameraCutsceneState
## Chờ player bước vào vùng kích hoạt.


func on_player_entered(player: Player) -> void:
	# Camera đang bận với cảnh khác: đã xếp hàng, cảnh đó xong sẽ gọi lại
	if not cutscene.claim_camera(player):
		return
	cutscene.begin(player)
	state_machine.transition_to(INTRO)
