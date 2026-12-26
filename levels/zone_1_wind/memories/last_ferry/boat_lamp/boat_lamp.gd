class_name BoatLamp
extends Node3D
## Đèn của một chỗ ngồi trên thuyền: có người ngồi thì sáng. Người chơi đếm đèn là biết còn thiếu ai, không cần chữ.

@export var lit: bool = false:
	set(value):
		lit = value
		if is_node_ready():
			_refresh()

@export var lit_material: Material
@export var dark_material: Material

@onready var _glass: MeshInstance3D = $Glass
@onready var _halo: MeshInstance3D = $Halo


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	_glass.material_override = lit_material if lit else dark_material
	_halo.visible = lit
