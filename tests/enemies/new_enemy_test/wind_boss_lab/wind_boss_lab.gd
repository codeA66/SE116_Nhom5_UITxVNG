extends Node3D
## Phòng thử Boss Gió một chiều dùng đấu trường cuối Map Gió, tự chạy màn xuất hiện Rồng Ashwing và hỗ trợ I/O.

@export var training_mode: bool = true
@export var auto_spawn_ashwing_intro: bool = true
@export var ashwing_scene: PackedScene = preload("res://entities/bosses/dragons/ashwing_drake.tscn")
@export_file("*.tscn") var return_scene: String = "res://tests/enemies/new_enemy_test/new_enemy_test.tscn"

@onready var player: FoxyPlayer = $Player
@onready var training: CheckButton = $HUD/Training
@onready var boss_lab: Node = $BossLab


func _ready() -> void:
	training.focus_mode = Control.FOCUS_NONE
	training.button_pressed = training_mode
	training.toggled.connect(_set_training)
	training.visible = false
	player.health.damaged.connect(_on_damaged)
	player.health.heal_full.call_deferred()
	# Chạy trước khi báo zone_ready để màn hình sáng lên ngay vào góc quay giới thiệu rồng trên cao.
	_enter_arena.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_U:
		_return_to_test_hub()
		get_viewport().set_input_as_handled()


func _enter_arena() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if auto_spawn_ashwing_intro and ashwing_scene != null and boss_lab != null:
		if boss_lab.get("_controlled") == null and not bool(boss_lab.get("_swapping")):
			boss_lab.call("_replace_enemy", ashwing_scene)
			while is_inside_tree() and bool(boss_lab.get("_swapping")):
				await get_tree().process_frame
			var drake: AshwingDrake = boss_lab.get("_controlled") as AshwingDrake
			if drake != null and is_instance_valid(player):
				drake.play_introduction(player)
	SceneManager.notify_zone_ready()


func _set_training(enabled: bool) -> void:
	training_mode = enabled
	if is_instance_valid(training):
		training.set_pressed_no_signal(enabled)
	if boss_lab != null and boss_lab.has_method(&"set_training_mode"):
		boss_lab.call(&"set_training_mode", enabled)
	if enabled:
		player.health.heal_full()


func _on_damaged(_amount: int) -> void:
	if training_mode:
		player.health.heal_full()


func _return_to_test_hub() -> void:
	if SceneManager.is_busy() or return_scene.is_empty():
		return
	if get_tree().paused:
		get_tree().paused = false
	SceneManager.change_zone(return_scene)
