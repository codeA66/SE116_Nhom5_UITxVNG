class_name BossPortalPillar
extends StaticBody3D
## Bệ đá lục giác dịch chuyển vào phòng Boss riêng trong sân thử new_enemy_test.
## Kiến trúc mở rộng: thêm boss mới chỉ cần đặt thêm 1 node BossPortalPillar và gán target_scene, không cần sửa new_enemy_test.gd.

const PILLAR_HEIGHT: float = 1.65
const PILLAR_TOP_RADIUS: float = 0.42
const PILLAR_BOTTOM_RADIUS: float = 0.56
const INTERACTABLE_SCRIPT := preload("res://components/core/interaction/interactable_component.gd")

@export_file("*.tscn") var target_scene: String = ""
@export_multiline var label_text: String = "Phòng Boss"
@export var prompt_text: String = "Vào phòng Boss"
@export var pillar_color: Color = Color(0.18, 0.58, 0.62, 1.0)
@export var emission_color: Color = Color(0.12, 0.62, 0.72, 1.0)
@export_range(0.0, 2.5, 0.05) var emission_energy: float = 0.65
@export var label_color: Color = Color(0.92, 0.98, 1.0, 1.0)
@export var label_height: float = 2.35
@export_range(0.8, 3.0, 0.05) var reach_radius: float = 1.45
## Bật true cho bệ đã có model 3D riêng (vd IceBossPillar) để giữ nguyên visual riêng và chỉ gắn chữ mô tả + dịch chuyển.
@export var use_custom_visual: bool = false

var _interactable: InteractableComponent


func _ready() -> void:
	collision_mask = 0
	set_process(false)
	set_physics_process(false)
	if not use_custom_visual:
		_ensure_hex_pillar_mesh_and_collision()
	_ensure_interactable()
	_ensure_floating_label()


func _ensure_hex_pillar_mesh_and_collision() -> void:
	var existing_mesh := get_node_or_null(^"Mesh") as MeshInstance3D
	if existing_mesh == null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = pillar_color
		mat.roughness = 0.55
		mat.emission_enabled = emission_energy > 0.01
		mat.emission = emission_color
		mat.emission_energy_multiplier = emission_energy

		var cyl := CylinderMesh.new()
		cyl.top_radius = PILLAR_TOP_RADIUS
		cyl.bottom_radius = PILLAR_BOTTOM_RADIUS
		cyl.height = PILLAR_HEIGHT
		cyl.radial_segments = 6
		cyl.material = mat

		existing_mesh = MeshInstance3D.new()
		existing_mesh.name = "Mesh"
		existing_mesh.position = Vector3(0.0, PILLAR_HEIGHT * 0.5, 0.0)
		existing_mesh.mesh = cyl
		add_child(existing_mesh)

	if get_node_or_null(^"Collision") == null:
		var shape := CylinderShape3D.new()
		shape.height = PILLAR_HEIGHT
		shape.radius = 0.54
		var col := CollisionShape3D.new()
		col.name = "Collision"
		col.position = Vector3(0.0, PILLAR_HEIGHT * 0.5, 0.0)
		col.shape = shape
		add_child(col)


func _ensure_interactable() -> void:
	_interactable = get_node_or_null(^"InteractableComponent") as InteractableComponent
	if _interactable == null:
		_interactable = INTERACTABLE_SCRIPT.new() as InteractableComponent
		_interactable.name = "InteractableComponent"
		_interactable.position = Vector3(0.0, 0.85, 0.0)
		_interactable.collision_layer = 32
		_interactable.collision_mask = 0
		_interactable.prompt_text = prompt_text
		_interactable.prompt_offset = Vector3(0.0, 1.05, 0.0)
		var sphere := SphereShape3D.new()
		sphere.radius = reach_radius
		var reach := CollisionShape3D.new()
		reach.name = "Reach"
		reach.shape = sphere
		_interactable.add_child(reach)
		add_child(_interactable)
	else:
		_interactable.prompt_text = prompt_text
	if not _interactable.interacted.is_connected(_on_interacted):
		_interactable.interacted.connect(_on_interacted)


func _ensure_floating_label() -> void:
	if label_text.is_empty():
		return
	var lbl := get_node_or_null(^"TitleLabel") as Label3D
	if lbl == null:
		lbl = Label3D.new()
		lbl.name = "TitleLabel"
		add_child(lbl)
	lbl.text = label_text
	lbl.position = Vector3(0.0, label_height, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 38
	lbl.outline_size = 10
	lbl.modulate = label_color
	lbl.outline_modulate = Color(0.04, 0.06, 0.10, 0.96)
	lbl.pixel_size = 0.0095
	lbl.no_depth_test = false
	lbl.shaded = false


func _on_interacted(actor: Node3D) -> void:
	if not (actor is Player) or SceneManager.is_busy() or target_scene.is_empty():
		return
	SceneManager.change_zone(target_scene)
