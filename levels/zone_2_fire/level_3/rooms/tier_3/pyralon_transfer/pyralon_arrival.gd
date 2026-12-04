extends MeshInstance3D
## Chuyển hiệu ứng sang điểm đến đúng một lần khi cột sáng altar đang đưa Foxy đi.

const ARRIVAL_GROUP: StringName = &"pyralon_arrival"

@export_group("Ánh sáng đến")
@export_range(0.1, 5.0) var reveal_time: float = 1.2
@export_range(0.25, 8.0) var arrival_radius: float = 2.5


func _exit_tree() -> void:
	if visible and not is_in_group(ARRIVAL_GROUP) and SceneManager.is_busy():
		var tree: SceneTree = get_tree()
		tree.scene_changed.connect(_on_destination_loaded.bind(tree), CONNECT_ONE_SHOT)


static func _on_destination_loaded(tree: SceneTree) -> void:
	var beam := tree.get_first_node_in_group(ARRIVAL_GROUP) as MeshInstance3D
	if beam != null and tree.current_scene.is_ancestor_of(beam):
		beam.call(&"play_arrival")


func play_arrival() -> void:
	position.y = (mesh as CylinderMesh).height * 0.5
	scale = Vector3(arrival_radius, 1.0, arrival_radius)
	show()
	await ZoneRoot.wait_combat_ready(self)
	var material: ShaderMaterial = mesh.surface_get_material(0) as ShaderMaterial
	var light: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	light.tween_property(self, ^"scale", Vector3(0.02, 1.0, 0.02), reveal_time)
	light.tween_property(material, ^"shader_parameter/intensity", 0.0, reveal_time)
	await light.finished
	hide()
