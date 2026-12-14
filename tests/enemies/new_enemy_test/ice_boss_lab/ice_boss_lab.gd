extends Node3D
## Phòng thử Boss Băng một chiều dùng đấu trường Điện Băng Hùng Vương, tự sinh Frostguard Jarl và hỗ trợ I/O/U.

@export var training_mode: bool = true
@export var auto_spawn_boss: bool = true
## Bật true trong phòng boss thật để tự chạy cutscene mở màn Ngai Băng khi vừa vào; trong Lab giữ false để test nhanh (chạy từ Menu O).
@export var auto_play_intro: bool = false
@export var boss_scene: PackedScene = preload("res://entities/bosses/ice/frostguard_jarl/frostguard_jarl.tscn")
@export_file("*.tscn") var return_scene: String = "res://tests/enemies/new_enemy_test/new_enemy_test.tscn"

var _bound_jarl: FrostguardJarl

@onready var player: FoxyPlayer = $Player
@onready var lab_hud: CanvasLayer = $HUD
@onready var training: CheckButton = $HUD/Training
@onready var boss_lab: Node = $BossLab
@onready var throne_seat: Marker3D = $Anchors/ThroneSeat
@onready var throne_stand: Marker3D = $Anchors/ThroneStand
@onready var ambience: IceSanctuaryAmbience = get_node_or_null("IceSanctuaryAmbience") as IceSanctuaryAmbience


func _ready() -> void:
	training.focus_mode = Control.FOCUS_NONE
	training.button_pressed = training_mode
	training.toggled.connect(_set_training)
	training.visible = false
	player.health.damaged.connect(_on_damaged)
	player.health.heal_full.call_deferred()
	if boss_lab != null:
		boss_lab.child_entered_tree.connect(_on_boss_lab_child_entered)
	# Chờ BossLab hoàn tất đặt boss và bật camera đấu trường rồi mới mở màn hình.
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
	if auto_spawn_boss and boss_scene != null and boss_lab != null:
		if boss_lab.get("_controlled") == null and not bool(boss_lab.get("_swapping")):
			boss_lab.call("_replace_enemy", boss_scene)
			while is_inside_tree() and bool(boss_lab.get("_swapping")):
				await get_tree().process_frame
	_bind_active_boss()
	SceneManager.notify_zone_ready()
	if auto_play_intro and is_instance_valid(_bound_jarl):
		_bound_jarl.begin_throne_intro(player, true)


func _on_boss_lab_child_entered(_child: Node) -> void:
	_bind_active_boss.call_deferred()


func _bind_active_boss() -> void:
	if boss_lab == null:
		return
	var jarl := boss_lab.get("_controlled") as FrostguardJarl
	if jarl == _bound_jarl:
		return
	if is_instance_valid(_bound_jarl):
		if _bound_jarl.throne_intro_started.is_connected(_on_jarl_intro_started):
			_bound_jarl.throne_intro_started.disconnect(_on_jarl_intro_started)
		if _bound_jarl.throne_intro_camera_returned.is_connected(_on_jarl_intro_camera_returned):
			_bound_jarl.throne_intro_camera_returned.disconnect(_on_jarl_intro_camera_returned)
		if _bound_jarl.throne_intro_finished.is_connected(_on_jarl_intro_finished):
			_bound_jarl.throne_intro_finished.disconnect(_on_jarl_intro_finished)
		if _bound_jarl.phase2_transform_started.is_connected(_on_jarl_intro_started):
			_bound_jarl.phase2_transform_started.disconnect(_on_jarl_intro_started)
		if _bound_jarl.phase2_transform_camera_returned.is_connected(_on_jarl_intro_camera_returned):
			_bound_jarl.phase2_transform_camera_returned.disconnect(_on_jarl_intro_camera_returned)
		if _bound_jarl.phase2_transform_finished.is_connected(_on_jarl_phase2_finished):
			_bound_jarl.phase2_transform_finished.disconnect(_on_jarl_phase2_finished)
	_bound_jarl = jarl
	if not is_instance_valid(_bound_jarl):
		if is_instance_valid(ambience):
			ambience.reset_to_calm(0.9)
		return
	if is_instance_valid(ambience) and not _bound_jarl.is_phase_two():
		ambience.reset_to_calm(0.6)
	if throne_seat != null and throne_stand != null:
		_bound_jarl.configure_throne_anchors(throne_seat.global_position, throne_stand.global_position, Vector3.BACK)
	_bound_jarl.throne_intro_started.connect(_on_jarl_intro_started)
	_bound_jarl.throne_intro_camera_returned.connect(_on_jarl_intro_camera_returned)
	_bound_jarl.throne_intro_finished.connect(_on_jarl_intro_finished)
	_bound_jarl.phase2_transform_started.connect(_on_jarl_intro_started)
	_bound_jarl.phase2_transform_camera_returned.connect(_on_jarl_intro_camera_returned)
	_bound_jarl.phase2_transform_finished.connect(_on_jarl_phase2_finished)


func _on_jarl_intro_started() -> void:
	if lab_hud != null:
		lab_hud.visible = false
	if boss_lab == null:
		return
	var menu := boss_lab.get_node_or_null("Menu") as CanvasLayer
	if menu != null:
		if menu.has_method(&"hide_clips"):
			menu.call(&"hide_clips")
		menu.visible = false


func _on_jarl_intro_camera_returned() -> void:
	if lab_hud != null:
		lab_hud.visible = true
	if boss_lab == null:
		return
	var menu := boss_lab.get_node_or_null("Menu") as CanvasLayer
	if menu != null:
		menu.visible = true


func _on_jarl_intro_finished(start_combat: bool) -> void:
	_on_jarl_intro_camera_returned()
	if not start_combat or boss_lab == null or not is_instance_valid(_bound_jarl):
		return
	if boss_lab.get("_controlled") == _bound_jarl:
		# Tự bật AI & đồng bộ checkbox Menu O ngay khi Jarl đập đất đứng dậy vào trận.
		boss_lab.call_deferred("_set_ai", true)


func _on_jarl_phase2_finished(_start_combat: bool) -> void:
	_on_jarl_intro_camera_returned()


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
