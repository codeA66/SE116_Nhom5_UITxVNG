class_name UpgradeStation
extends Node3D
## Cùng một điểm tương tác dùng được khi thay mô hình tạm bằng NPC.

const MENU: PackedScene = preload("res://ui/menus/upgrade/upgrade.tscn")

var _menu: UpgradeMenu

@onready var _interactable: InteractableComponent = $InteractableComponent


func _ready() -> void:
	_interactable.interacted.connect(_open_menu)


func _open_menu(interactor: Node3D) -> void:
	var player: Player = interactor as Player
	if player == null:
		return
	if _menu == null:
		_menu = MENU.instantiate() as UpgradeMenu
		add_child(_menu)
	_menu.open(player)
