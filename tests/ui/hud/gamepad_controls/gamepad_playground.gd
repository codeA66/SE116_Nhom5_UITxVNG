extends Node3D
## Cảnh thử tay cầm trực tiếp (mở file gamepad_playground.tscn rồi bấm F6 trong Godot).
## Mở sẵn vũ khí, kỹ năng và 2 bù nhìn; bấm Start / Esc để mở thẳng tab Cài đặt Tay cầm, Back để mở Túi đồ.

const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const DUMMY_SCENE: PackedScene = preload("res://objects/combat/training_dummy/training_dummy.tscn")
const SETTINGS_PANEL_SCENE: PackedScene = preload("res://ui/menus/settings/settings_panel.tscn")
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BOW: BowData = preload("res://resources/combat/weapons/bow.tres")
const DASH_PATH := "res://abilities/dash/dash.tres"
const WIND_PATH := "res://abilities/wind_blast/wind_blast.tres"
const FIRE_PATH := "res://abilities/flame_breath/flame_breath.tres"
const ICE_PATH := "res://abilities/ice_age/ice_age.tres"
const CHARM_PATH := "res://resources/player/items/charms/special/timebreak_charm.tres"
const GAMEPAD_TAB_INDEX: int = 3

var _player: Player
var _fire_ability: AbilityData
var _fire_level: int = 1
var _status_label: Label
var _settings_layer: CanvasLayer
var _settings_panel: SettingsPanel
var _settings_open: bool = false


func _enter_tree() -> void:
	# Cô lập thư mục save để thử nghiệm không đụng dữ liệu chơi thật
	SaveManager.use_storage_dir("user://gamepad_playground_save")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_arena()
	_spawn_player()
	_build_status_overlay()
	_build_settings_overlay()
	_update_status()


func _process(_delta: float) -> void:
	if is_instance_valid(_player) and _player.energy.current < _player.energy.get_max():
		_player.energy.set_current(_player.energy.get_max())
	_update_status()


func _input(event: InputEvent) -> void:
	if _settings_open:
		if _settings_panel.is_listening():
			return
		if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
			_toggle_settings(false)
			get_viewport().set_input_as_handled()
			return
	var key := event as InputEventKey
	var f2_pressed: bool = key != null and key.pressed and not key.echo and key.keycode == KEY_F2
	var f3_pressed: bool = key != null and key.pressed and not key.echo and key.keycode == KEY_F3
	var f4_pressed: bool = key != null and key.pressed and not key.echo and key.keycode == KEY_F4
	var f5_pressed: bool = key != null and key.pressed and not key.echo and key.keycode == KEY_F5
	if f2_pressed or (not _settings_open and event.is_action_pressed(&"pause")):
		_toggle_settings(not _settings_open)
		get_viewport().set_input_as_handled()
	elif f3_pressed:
		_fire_level = 2 if _fire_level == 1 else 1
		if _fire_ability:
			GameState.grant_ability_level(_fire_ability, _fire_level)
		get_viewport().set_input_as_handled()
	elif f4_pressed and is_instance_valid(_player):
		# Giả lập cảnh rung cutscene (controls_enabled = false)
		var prev := _player.controls_enabled
		_player.set_controls_enabled(false)
		ScreenShake.add_trauma(0.7)
		_player.set_controls_enabled(prev)
		get_viewport().set_input_as_handled()
	elif f5_pressed and is_instance_valid(_player):
		_player.hurt_received.emit(null, 1)
		get_viewport().set_input_as_handled()


func _build_arena() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	light.shadow_enabled = true
	add_child(light)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.16, 0.2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var floor_body := StaticBody3D.new()
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(48.0, 1.0, 48.0)
	col.shape = box
	floor_body.add_child(col)
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.27, 0.31)
	mesh.material = mat
	mesh_inst.mesh = mesh
	floor_body.add_child(mesh_inst)
	add_child(floor_body)

	for pos: Vector3 in [Vector3(0.0, 0.0, -5.0), Vector3(4.5, 0.0, -1.5)]:
		var dummy := DUMMY_SCENE.instantiate() as Node3D
		add_child(dummy)
		dummy.global_position = pos


func _spawn_player() -> void:
	GameState.replace_progress(PlayerProgress.new())
	GameState.add_weapon(SWORD)
	GameState.add_weapon(BOW)
	GameState.set_weapon(SWORD)
	for path: String in [DASH_PATH, WIND_PATH, FIRE_PATH, ICE_PATH]:
		var ab := load(path) as AbilityData
		GameState.unlock_ability(ab)
		if path == FIRE_PATH:
			_fire_ability = ab
	GameState.add_charm(load(CHARM_PATH) as CharmData)
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)


func _build_status_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.82)
	style.border_color = Color(0.85, 0.72, 0.45, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override(&"panel", style)
	layer.add_child(panel)

	_status_label = Label.new()
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.add_theme_font_size_override(&"font_size", 14)
	_status_label.add_theme_color_override(&"font_color", Color(0.95, 0.92, 0.84))
	panel.add_child(_status_label)


func _build_settings_overlay() -> void:
	_settings_layer = CanvasLayer.new()
	_settings_layer.layer = 20
	_settings_layer.visible = false
	add_child(_settings_layer)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.08, 0.72)
	_settings_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(780.0, 520.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.93, 0.89, 0.80, 0.98)
	bg.border_color = Color(0.24, 0.20, 0.16, 1.0)
	bg.set_border_width_all(3)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(18)
	box.add_theme_stylebox_override(&"panel", bg)
	center.add_child(box)

	_settings_panel = SETTINGS_PANEL_SCENE.instantiate() as SettingsPanel
	box.add_child(_settings_panel)


func _toggle_settings(open: bool) -> void:
	_settings_open = open
	_settings_layer.visible = open
	get_tree().paused = open
	if open:
		_settings_panel.select_category.call_deferred(GAMEPAD_TAB_INDEX)
	else:
		if _settings_panel.is_listening():
			_settings_panel.handle_cancel()
		get_viewport().gui_release_focus()


func _update_status() -> void:
	var connected := Input.get_connected_joypads()
	var joy_name := Input.get_joy_name(connected[0]) if not connected.is_empty() else "Chưa cắm tay cầm"
	var mode := "TAY CẦM" if GamepadControls.is_gamepad_mode() else ("CẢM ỨNG" if TouchControls.is_touch_mode() else "BÀN PHÍM / CHUỘT")
	var family: String = str(GamepadGlyphs.Family.keys()[GamepadControls.get_controller_family()])
	var ls := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var rs := Vector2(Input.get_joy_axis(GamepadControls.get_active_device(), JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(GamepadControls.get_active_device(), JOY_AXIS_RIGHT_Y))
	_status_label.text = (
		"Tay cầm: %s (%s)\n" % [joy_name, family]
		+ "Chế độ: %s | Ngắm: %s | D-Pad: %s | Rung: %d%% | Lửa Lv%d\n" % [
			mode,
			GamepadControls.get_aim_mode(),
			"Bật" if GamepadControls.is_dpad_movement_enabled() else "Tắt",
			roundi(float(Settings.get_value(&"gamepad_rumble")) * 100.0),
			_fire_level,
		]
		+ "LS (Di chuyển): (%.2f, %.2f) | RS (Xoay ngắm): (%.2f, %.2f)\n" % [ls.x, ls.y, rs.x, rs.y]
		+ "[Start/F2] Cài đặt | [F3] Đổi Lửa Lv1/Lv2 (2 bước RS+RB/A) | [F4] Rung Cutscene | [F5] Rung Trúng đòn"
	)
