class_name ShieldTrooperState
extends State

var trooper: ShieldTrooper


func _ready() -> void:
	trooper = owner as ShieldTrooper
	assert(trooper != null, "ShieldTrooperState phải nằm trong scene ShieldTrooper")
