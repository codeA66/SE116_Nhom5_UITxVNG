class_name FreeCharmStation
extends Node
## Cho phép đổi bùa (Charm) ở bất kỳ vị trí nào trong phòng chứa node này (không cần đứng trên checkpoint).
## Tự đăng ký qua GameState.enter_charm_station() khi vào cây và tự hoàn trả khi rời cây để không rò sang màn chính.

@export var enabled: bool = true:
	set(value):
		enabled = value
		_sync()

var _registered: bool = false


func _enter_tree() -> void:
	set_process(false)
	set_physics_process(false)
	_sync()


func _exit_tree() -> void:
	_unregister()


func _sync() -> void:
	if Engine.is_editor_hint():
		return
	if enabled and is_inside_tree():
		_register()
	else:
		_unregister()


func _register() -> void:
	if _registered:
		return
	_registered = true
	GameState.enter_charm_station()


func _unregister() -> void:
	if not _registered:
		return
	_registered = false
	GameState.exit_charm_station()
