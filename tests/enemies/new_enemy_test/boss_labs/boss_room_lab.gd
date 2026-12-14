class_name BossRoomLab
extends Node3D
## Bộ điều khiển dùng chung cho mọi phòng thử Boss riêng (Gió / Lửa / Băng...):
## tự sinh boss chính ở trạng thái Tắt AI mặc định để bấm O xem chiêu / Bật AI đánh,
## hỗ trợ nút Bất tử, phím I (chọn quái), phím O (Animation), phím U (về sân thử new_enemy_test),
## và dọn sạch các node encounter/cổng của level chính trong bản lab mà không sửa file level gốc.

@export var training_mode: bool = true
@export var auto_spawn_boss: bool = true
@export var auto_start_ai: bool = false
@export var boss_scene: PackedScene
@export_file("*.tscn") var return_scene: String = "res://tests/enemies/new_enemy_test/new_enemy_test.tscn"
## Nếu phòng lab nhúng nguyên scene phòng .scn từ level chính, ghi đường dẫn node phòng & tên các node encounter cần gỡ trong bản lab.
@export var embedded_room_path: NodePath
@export var strip_room_nodes: PackedStringArray = PackedStringArray()

var _spawned_boss: Enemy

@onready var player: FoxyPlayer = $Player
@onready var training: CheckButton = $HUD/Training
@onready var boss_lab: Node = $BossLab


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_strip_level_only_nodes()
	if training != null:
		training.focus_mode = Control.FOCUS_NONE
		training.button_pressed = training_mode
		training.toggled.connect(_set_training)
		training.visible = false
	if player != null and player.health != null:
		player.health.damaged.connect(_on_damaged)
		player.health.heal_full.call_deferred()
	_enter_arena.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_U:
		_return_to_test_hub()
		get_viewport().set_input_as_handled()


func get_spawned_boss() -> Enemy:
	if is_instance_valid(_spawned_boss):
		return _spawned_boss
	if boss_lab != null:
		return boss_lab.get("_controlled") as Enemy
	return null


func _strip_level_only_nodes() -> void:
	if embedded_room_path.is_empty() or strip_room_nodes.is_empty():
		return
	var room := get_node_or_null(embedded_room_path)
	if room == null:
		return
	for node_name: String in strip_room_nodes:
		var target_node := room.get_node_or_null(NodePath(node_name))
		if is_instance_valid(target_node):
			target_node.queue_free()


func _enter_arena() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if auto_spawn_boss and boss_scene != null and boss_lab != null:
		if boss_lab.get("_controlled") == null and not bool(boss_lab.get("_swapping")):
			boss_lab.call("_replace_enemy", boss_scene)
			while is_inside_tree() and bool(boss_lab.get("_swapping")):
				await get_tree().process_frame
			_spawned_boss = boss_lab.get("_controlled") as Enemy
			if auto_start_ai and is_instance_valid(_spawned_boss):
				boss_lab.call_deferred("_set_ai", true)
	SceneManager.notify_zone_ready()


func _set_training(enabled: bool) -> void:
	training_mode = enabled
	if is_instance_valid(training):
		training.set_pressed_no_signal(enabled)
	if boss_lab != null and boss_lab.has_method(&"set_training_mode"):
		boss_lab.call(&"set_training_mode", enabled)
	if enabled and player != null and player.health != null:
		player.health.heal_full()


func _on_damaged(_amount: int) -> void:
	if training_mode and player != null and player.health != null:
		player.health.heal_full()


func _return_to_test_hub() -> void:
	if SceneManager.is_busy() or return_scene.is_empty():
		return
	if get_tree().paused:
		get_tree().paused = false
	SceneManager.change_zone(return_scene)
