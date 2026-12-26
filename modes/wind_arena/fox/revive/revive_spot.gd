class_name ReviveSpot
extends Node3D
## Vòng cứu dưới chân con cáo đang gục: bạn đứng trong vòng thì đầy dần, bước ra thì vơi đi, đầy là dậy.
## Máy nào cũng tự đầy để cùng thấy tiến độ, nhưng chỉ máy của người đang gục quyết định lúc dậy.

@export var fox: ArenaFox
@export var ring: MeshInstance3D
@export_range(0.5, 6.0, 0.1, "suffix:m") var radius: float = 1.9
@export_range(0.1, 10.0, 0.1, "suffix:s") var revive_time: float = 3.0
## Bước ra thì vơi hết trong bấy lâu: bị đuổi chạy ra một chút chưa mất công
@export_range(0.1, 20.0, 0.1, "suffix:s") var drain_time: float = 5.0

## 0..1
var progress: float = 0.0
## Người đang cứu, hoặc người cứu gần nhất
var last_helper: ArenaFox

var _material: ShaderMaterial


func _ready() -> void:
	_material = (ring.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"color", fox.accent)
	ring.material_override = _material
	ring.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	close()


func open() -> void:
	progress = 0.0
	last_helper = null
	_material.set_shader_parameter(&"fill", 0.0)
	visible = true
	set_physics_process(true)


func close() -> void:
	visible = false
	set_physics_process(false)


## Bạn còn đứng gần nhất trong vòng, null = không ai cứu
func find_helper() -> ArenaFox:
	var best: ArenaFox = null
	var best_distance := radius
	for friend: ArenaFox in fox.teammates:
		if not friend.is_standing():
			continue
		var offset := friend.global_position - fox.global_position
		offset.y = 0.0
		if offset.length() <= best_distance:
			best_distance = offset.length()
			best = friend
	return best


func _physics_process(delta: float) -> void:
	var helper := find_helper()
	var helped := helper != null
	if helped:
		last_helper = helper
	var change := delta * helper.upgrades.revive_speed / revive_time if helped else -delta / drain_time
	progress = clampf(progress + change, 0.0, 1.0)
	_material.set_shader_parameter(&"fill", progress)
	_material.set_shader_parameter(&"calling", 0.0 if helped else 1.0)
	if progress >= 1.0 and fox.is_local:
		fox.revive(last_helper)
