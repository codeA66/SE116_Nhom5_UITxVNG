extends Node3D
## F6 chạy sân thử độc lập, không ghi tiến trình hay thay scene chính của đồ án.
@export var training_mode: bool = true
@export_file("*.tscn") var wind_boss_lab_scene: String = "res://tests/enemies/new_enemy_test/wind_boss_lab/wind_boss_lab.tscn"
@onready var player: FoxyPlayer = $Player
@onready var overview: Camera3D = $OverviewCamera
@onready var training: CheckButton = $HUD/Training
@onready var wind_boss_entrance: InteractableComponent = get_node_or_null("WindBossPillar/InteractableComponent") as InteractableComponent
var _overview: bool = false
var _hits: int = 0

func _ready() -> void:
	training.focus_mode = Control.FOCUS_NONE
	training.button_pressed = training_mode
	training.toggled.connect(_set_training)
	player.health.damaged.connect(_on_damaged)
	if wind_boss_entrance != null:
		wind_boss_entrance.interacted.connect(_on_wind_boss_entered)
	# Tùy chọn dòng lệnh cho ảnh QA; người chơi vẫn dùng camera đi theo mặc định.
	if "--enemy-overview" in OS.get_cmdline_user_args(): _toggle_view()

func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo: return
	if key.keycode == KEY_R: _reset(); get_viewport().set_input_as_handled()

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

func _reset() -> void:
	get_tree().reload_current_scene()

func _on_wind_boss_entered(actor: Node3D) -> void:
	if actor != player or SceneManager.is_busy() or wind_boss_lab_scene.is_empty():
		return
	SceneManager.change_zone(wind_boss_lab_scene)
