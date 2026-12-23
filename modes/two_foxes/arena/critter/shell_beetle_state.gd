class_name ShellBeetleState
extends State

var beetle: ShellBeetle


func _ready() -> void:
	beetle = owner as ShellBeetle
	assert(beetle != null, "ShellBeetleState phải nằm trong scene ShellBeetle")
