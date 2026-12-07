extends Node3D
## F6 chạy sân thử độc lập, không ghi tiến trình hay thay scene chính của đồ án.
@export var training_mode: bool = true
@export_file("*.tscn") var wind_boss_lab_scene: String = "res://tests/enemies/new_enemy_test/wind_boss_lab/wind_boss_lab.tscn"
@export_file("*.tscn") var ice_boss_lab_scene: String = "res://tests/enemies/new_enemy_test/ice_boss_lab/ice_boss_lab.tscn"
@onready var player: FoxyPlayer = $Player
@onready var overview: Camera3D = $OverviewCamera
@onready var training: CheckButton = $HUD/Training
@onready var wind_boss_entrance: InteractableComponent = get_node_or_null("WindBossPillar/InteractableComponent") as InteractableComponent
@onready var ice_boss_entrance: InteractableComponent = get_node_or_null("IceBossPillar/InteractableComponent") as InteractableComponent
var _overview: bool = false
var _hits: int = 0

const ICE_CRYSTAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")

func _ready() -> void:
	training.focus_mode = Control.FOCUS_NONE
	training.button_pressed = training_mode
	training.toggled.connect(_set_training)
	player.health.damaged.connect(_on_damaged)
	if wind_boss_entrance != null:
		wind_boss_entrance.interacted.connect(_on_wind_boss_entered)
	if ice_boss_entrance != null:
		ice_boss_entrance.interacted.connect(_on_ice_boss_entered)
	_apply_ice_pillar_materials(get_node_or_null("IceBossPillar/Visual"))
	# Báo sẵn sàng nếu người chơi quay về từ phòng boss bằng phím U qua SceneManager.
	SceneManager.notify_zone_ready.call_deferred()
	# Tùy chọn dòng lệnh cho ảnh QA; người chơi vẫn dùng camera đi theo mặc định.
	if "--enemy-overview" in OS.get_cmdline_user_args(): _toggle_view()

func _set_training(enabled: bool) -> void:
	training_mode = enabled
	if enabled: player.health.heal_full()

func _on_damaged(_amount: int) -> void:
	_hits += 1
	if training_mode: player.health.heal_full()

func _toggle_view() -> void:
	_overview = not _overview
	if _overview: overview.make_current()
	else: (player.get_node("CameraRig/Camera3D") as Camera3D).make_current()

func _on_wind_boss_entered(actor: Node3D) -> void:
	if actor != player or SceneManager.is_busy() or wind_boss_lab_scene.is_empty():
		return
	SceneManager.change_zone(wind_boss_lab_scene)


func _on_ice_boss_entered(actor: Node3D) -> void:
	if actor != player or SceneManager.is_busy() or ice_boss_lab_scene.is_empty():
		return
	SceneManager.change_zone(ice_boss_lab_scene)


func _apply_ice_pillar_materials(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mesh_node := root as MeshInstance3D
		if mesh_node.name == "Pillar_FloatingCrystal":
			var crystal_mat := ShaderMaterial.new()
			crystal_mat.shader = ICE_CRYSTAL_SHADER
			crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.78)
			crystal_mat.set_shader_parameter(&"emission_strength", 0.85)
			mesh_node.material_override = crystal_mat
			mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mesh_node.mesh != null:
			for surf: int in range(mesh_node.mesh.get_surface_count()):
				var mat: Material = mesh_node.get_active_material(surf)
				if mat is StandardMaterial3D:
					var copy: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					copy.vertex_color_use_as_albedo = true
					copy.vertex_color_is_srgb = true
					mesh_node.set_surface_override_material(surf, copy)
			if mesh_node.name == "Pillar_Runes":
				mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in root.get_children():
		_apply_ice_pillar_materials(child)
