class_name IceSurface
extends "res://objects/ice_puzzle/_base/player_surface_zone.gd"
## Bề mặt băng trơn (chỉ ảnh hưởng Player): giảm ma sát phanh và tăng nhẹ tốc độ tối đa để tạo cảm giác trượt có lái.

signal player_entered_ice(player: Player)
signal player_exited_ice(player: Player)


func _get_visual_thickness() -> float:
	return 0.04


func _on_player_entered(player_node: Player) -> void:
	player_entered_ice.emit(player_node)


func _on_player_exited(player_node: Player) -> void:
	player_exited_ice.emit(player_node)
