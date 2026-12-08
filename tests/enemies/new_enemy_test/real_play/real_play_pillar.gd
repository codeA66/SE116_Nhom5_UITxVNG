class_name RealPlayPillar
extends StaticBody3D
## Bệ đá dịch chuyển ngay giữa sân thử new_enemy_test: mở menu chọn boss trong level chơi chính thật sự
## (đúng trang bị theo tiến độ tại vị trí đó hoặc đủ đồ, vào từ ngoài cửa phòng boss, không đụng save gốc).

const PILLAR_HEIGHT: float = 1.65
const PILLAR_TOP_RADIUS: float = 0.44
const PILLAR_BOTTOM_RADIUS: float = 0.58
const INTERACTABLE_SCRIPT := preload("res://components/core/interaction/interactable_component.gd")

@export var label_text: String = "Chơi thật\nBoss Level Chính"
@export var prompt_text: String = "Chọn phòng Boss thật"
@export var pillar_color: Color = Color(0.18, 0.36, 0.30, 1.0)
@export var emission_color: Color = Color(0.95, 0.74, 0.24, 1.0)
@export_range(0.0, 2.5, 0.05) var emission_energy: float = 0.75
@export_range(0.8, 3.0, 0.05) var reach_radius: float = 1.55

var _interactable: InteractableComponent
var _crystal: MeshInstance3D
var _menu: RealPlayMenu
var _phase: float = 0.0


func _ready() -> void:
	collision_mask = 0
	set_physics_process(false)
	_build_visual_and_collision()
	_ensure_interactable()
	_ensure_label()


func _process(delta: float) -> void:
	if is_instance_valid(_crystal):
		_phase += delta
		_crystal.rotation.y += delta * 1.1
		_crystal.position.y = PILLAR_HEIGHT + 0.34 + sin(_phase * 2.4) * 0.06


func _build_visual_and_collision() -> void:
	if get_node_or_null(^"Mesh") == null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = pillar_color
		mat.roughness = 0.48
		mat.emission_enabled = true
		mat.emission = Color(0.14, 0.62, 0.48, 1.0)
		mat.emission_energy_multiplier = 0.35

		var cyl := CylinderMesh.new()
		cyl.top_radius = PILLAR_TOP_RADIUS
		cyl.bottom_radius = PILLAR_BOTTOM_RADIUS
		cyl.height = PILLAR_HEIGHT
		cyl.radial_segments = 6
		cyl.material = mat

		var body_mesh := MeshInstance3D.new()
		body_mesh.name = "Mesh"
		body_mesh.position = Vector3(0.0, PILLAR_HEIGHT * 0.5, 0.0)
		body_mesh.mesh = cyl
		add_child(body_mesh)

	if get_node_or_null(^"Crystal") == null:
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(1.0, 0.86, 0.42, 1.0)
		cmat.roughness = 0.22
		cmat.metallic = 0.25
		cmat.emission_enabled = true
		cmat.emission = emission_color
		cmat.emission_energy_multiplier = emission_energy

		var oct := PrismMesh.new()
		oct.size = Vector3(0.38, 0.52, 0.38)
		oct.material = cmat

		_crystal = MeshInstance3D.new()
		_crystal.name = "Crystal"
		_crystal.position = Vector3(0.0, PILLAR_HEIGHT + 0.34, 0.0)
		_crystal.mesh = oct
		_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_crystal)
	else:
		_crystal = get_node_or_null(^"Crystal") as MeshInstance3D

	if get_node_or_null(^"Collision") == null:
		var shape := CylinderShape3D.new()
		shape.height = PILLAR_HEIGHT
		shape.radius = 0.56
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
		_interactable.prompt_offset = Vector3(0.0, 1.15, 0.0)
		var sphere := SphereShape3D.new()
		sphere.radius = reach_radius
		var reach := CollisionShape3D.new()
		reach.name = "Reach"
		reach.shape = sphere
		_interactable.add_child(reach)
		add_child(_interactable)
	if not _interactable.interacted.is_connected(_on_interacted):
		_interactable.interacted.connect(_on_interacted)


func _ensure_label() -> void:
	var lbl := get_node_or_null(^"TitleLabel") as Label3D
	if lbl == null:
		lbl = Label3D.new()
		lbl.name = "TitleLabel"
		add_child(lbl)
	lbl.text = label_text
	lbl.position = Vector3(0.0, 2.85, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 38
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.94, 0.72, 1.0)
	lbl.outline_modulate = Color(0.04, 0.07, 0.06, 0.96)
	lbl.pixel_size = 0.0095
	lbl.no_depth_test = false
	lbl.shaded = false


func _on_interacted(actor: Node3D) -> void:
	if not (actor is Player) or SceneManager.is_busy():
		return
	open_menu()


func open_menu() -> RealPlayMenu:
	if not is_instance_valid(_menu):
		_menu = RealPlayMenu.new()
		add_child(_menu)
		_menu.boss_chosen.connect(_on_boss_chosen)
		_menu.closed.connect(_on_menu_closed)
	_menu.show()
	get_tree().paused = true
	return _menu


func _on_boss_chosen(preset: RealBossPreset, full_kit: bool) -> void:
	_on_menu_closed()
	RealPlaySession.launch(get_tree(), preset, full_kit)


func _on_menu_closed() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
		_menu = null
	if get_tree().paused:
		get_tree().paused = false
