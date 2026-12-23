class_name CourseSection
extends Node3D
## Một phòng của màn: chỗ hồi sinh, lời nhắc và các món phải đặt lại khi hai cáo rơi.

signal entered(section: CourseSection)

@export var title: String = ""
@export var spawn_a: Marker3D
@export var spawn_b: Marker3D
@export var entry: Area3D

var _resettables: Array[Node] = []


func _ready() -> void:
	for node: Node in find_children("*", "Node3D", true, false):
		if node.has_method(&"on_section_reset"):
			_resettables.append(node)
	if entry:
		entry.body_entered.connect(_on_entry.unbind(1))


func reset_section() -> void:
	for node: Node in _resettables:
		node.call(&"on_section_reset")


func _on_entry() -> void:
	entered.emit(self)
