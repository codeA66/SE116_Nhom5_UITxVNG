extends Node3D
## Dùng bộ hình thật để duyệt nhịp riêng, không đổi khu hay ghi tiến trình.

const CAMERA_DISTANCE: float = 38.0
const HERO: PackedScene = preload("res://assets/characters/foxy/foxy.glb")
const HERO_START: Vector3 = Vector3(-0.85, 0.0, 2.1)
const HERO_ENTRY: Vector3 = Vector3(-0.10, 0.0, 0.39)
const PHASE_NAMES: Array[String] = ["crack", "tear", "idle", "enter"]
const PHASE_PROGRESS: Array[float] = [0.86, 0.64, 1.0, 0.43]

var _heroes: Array[Node3D] = []
var _entry_tween: Tween

@onready var _camera: Camera3D = $Camera
@onready var _fire: RiftVisual = $Fire
@onready var _wind: RiftVisual = $Wind
@onready var _toolbar: PanelContainer = $Controls/Toolbar
@onready var _buttons: HBoxContainer = $Controls/Toolbar/Panel/Buttons


func _ready() -> void:
	_make_platform(_fire.position, Color(0.24, 0.17, 0.19), Color(0.31, 0.12, 0.072))
	_make_platform(_wind.position, Color(0.17, 0.25, 0.31), Color(0.12, 0.27, 0.28))
	for rift: RiftVisual in [_fire, _wind]:
		var hero: Node3D = HERO.instantiate() as Node3D
		add_child(hero)
		hero.scale = Vector3.ONE * 0.69
		hero.rotation.y = -0.64
		_heroes.append(hero)
	_reset_heroes()
	_focus(Vector3.ZERO, 30.0)
	_add_button("Phát lại", _play_opening)
	_add_button("Crack", _inspect.bind(RiftVisual.Phase.CRACK))
	_add_button("Tear", _inspect.bind(RiftVisual.Phase.TEAR))
	_add_button("Idle", _play_idle)
	_add_button("Enter", _play_entry)
	_add_button("Giữ Enter", _inspect.bind(RiftVisual.Phase.ENTER))
	_add_button("Lửa", _focus.bind(_fire.position, 20.0))
	_add_button("Gió", _focus.bind(_wind.position, 20.0))
	_add_button("Cả hai", _focus.bind(Vector3.ZERO, 30.0))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture=") and DisplayServer.get_name() != "headless":
			_capture.call_deferred(argument.trim_prefix("--capture="))


func _add_button(label: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = label
	button.pressed.connect(callback)
	_buttons.add_child(button)


func _play_opening() -> void:
	_reset_heroes()
	_fire.play_opening()
	_wind.play_opening()


func _inspect(phase: RiftVisual.Phase) -> void:
	_reset_heroes()
	_fire.show_sample(phase, PHASE_PROGRESS[phase])
	_wind.show_sample(phase, PHASE_PROGRESS[phase])
	if phase == RiftVisual.Phase.ENTER:
		_heroes[0].position = _fire.position + HERO_ENTRY
		_heroes[1].position = _wind.position + HERO_ENTRY


func _play_idle() -> void:
	_reset_heroes()
	_fire.show_idle()
	_wind.show_idle()


func _play_entry() -> void:
	_reset_heroes()
	_heroes[0].position = _fire.position + HERO_ENTRY + Vector3(0.0, 0.0, 0.48)
	_heroes[1].position = _wind.position + HERO_ENTRY + Vector3(0.0, 0.0, 0.48)
	var duration: float = _fire.play_entry()
	_wind.play_entry()
	_entry_tween = create_tween().set_parallel(true)
	_entry_tween.tween_property(_heroes[0], ^"position", _fire.position + HERO_ENTRY, duration)
	_entry_tween.tween_property(_heroes[1], ^"position", _wind.position + HERO_ENTRY, duration)


func _reset_heroes() -> void:
	if _entry_tween:
		_entry_tween.kill()
		_entry_tween = null
	_heroes[0].position = _fire.position + HERO_START
	_heroes[1].position = _wind.position + HERO_START


func _focus(center: Vector3, fov: float) -> void:
	_camera.position = center + Vector3(0.36, 0.72, 0.59).normalized() * CAMERA_DISTANCE
	_camera.look_at(center + Vector3.UP * 0.85)
	_camera.fov = fov


func _make_platform(center: Vector3, stone: Color, accent: Color) -> void:
	var tile_materials: Array[StandardMaterial3D] = []
	for weight: float in [0.83, 0.94, 1.04, 1.15]:
		tile_materials.append(_material(stone * Color(weight, weight, weight)))
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			var index: int = posmod(x * 3 + z * 5 + x * z, tile_materials.size())
			_box(center + Vector3(x * 1.27, -0.18, z * 1.27), Vector3(1.25, 0.26, 1.25), tile_materials[index])
	var trim: StandardMaterial3D = _material(accent)
	var pillar: StandardMaterial3D = _material(stone.darkened(0.23))
	for x: float in [-3.70, -1.85, 1.85, 3.70]:
		_box(center + Vector3(x, 1.63, -2.54), Vector3(0.65, 3.24, 0.63), pillar)
		_box(center + Vector3(x, 0.27, -2.54), Vector3(0.83, 0.54, 0.86), trim)
		_box(center + Vector3(x, 1.29, -2.20), Vector3(0.28, 0.21, 0.10), trim)
	for x: float in [-2.75, 2.75]:
		_box(center + Vector3(x, 0.31, -2.94), Vector3(1.14, 0.63, 0.85), pillar)


func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = mesh
	box.position = at
	add_child(box)


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	return material


func _capture(folder: String) -> void:
	_toolbar.hide()
	var rifts: Array[RiftVisual] = [_fire, _wind]
	for index: int in rifts.size():
		_focus(rifts[index].position, 16.0)
		for phase: int in PHASE_NAMES.size():
			_inspect(phase as RiftVisual.Phase)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var path: String = folder.path_join("%s_%s.png" % ["fire" if index == 0 else "wind", PHASE_NAMES[phase]])
			get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
