class_name PlatePair
extends CourseTrigger
## Hai bệ xa gần bằng độ dài dây: mỗi cáo phải đứng một bệ cùng lúc.

@export var plates: Array[Area3D] = []
@export var hold_time: float = 0.35
@export var idle_color: Color = Color(0.42, 0.17, 0.1)
@export var pressed_color: Color = Color(0.5, 0.33, 0.08)

var _held: float = 0.0
var _materials: Array[StandardMaterial3D] = []

@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	for plate: Area3D in plates:
		var mesh := plate.get_node(^"Mesh") as MeshInstance3D
		var material := StandardMaterial3D.new()
		material.albedo_color = idle_color
		mesh.material_override = material
		_materials.append(material)
		plate.body_entered.connect(_on_changed.unbind(1))
		plate.body_exited.connect(_on_changed.unbind(1))
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_held += delta
	if _held >= hold_time:
		set_physics_process(false)
		solve()


func _on_changed() -> void:
	if is_solved:
		return
	var pressed := 0
	for i in plates.size():
		var on := plates[i].has_overlapping_bodies()
		pressed += int(on)
		if on and _materials[i].albedo_color != pressed_color:
			_sound.play()
		_materials[i].albedo_color = pressed_color if on else idle_color
		_materials[i].emission_enabled = on
		_materials[i].emission = pressed_color * 0.35
	_held = 0.0
	set_physics_process(pressed == plates.size())
