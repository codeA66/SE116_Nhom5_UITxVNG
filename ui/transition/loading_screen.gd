class_name LoadingScreen
extends CanvasLayer
## Giữ tranh và hiệu ứng trên màn hình trong lúc thay scene.

const RESOURCE_SHARE: float = 0.88

## Mỗi khu có màn tải có tranh là một LoadingStyle; khu không có style thì SceneManager dùng màn mờ đen
@export var styles: Array[LoadingStyle] = []

@export_group("Tiến độ")
@export var progress_response: float = 5.0
@export var marker_pulse_speed: float = 3.5

var _style: LoadingStyle
var _elapsed: float = 0.0
var _target_progress: float = 0.0

## Style gọi tới các node này để điều khiển nhân vật / lớp sương
@onready var traveler: Sprite2D = $Root/Traveler
@onready var mist: ColorRect = $Root/WindMist
@onready var _root: Control = $Root
@onready var _art: TextureRect = $Root/Art
@onready var _particles: CPUParticles2D = $Root/Particles
@onready var _progress: ProgressBar = $Root/Progress
@onready var _marker: ColorRect = $Root/Progress/Marker


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_elapsed += delta
	_update_traveler()
	_progress.value = move_toward(_progress.value, _target_progress, progress_response * delta)
	_update_marker()


func supports_zone(path: String) -> bool:
	return _find_style(path) != null


func present(path: String, duration: float) -> void:
	_style = _find_style(path)
	_elapsed = 0.0
	_target_progress = 0.0
	_progress.value = 0.0
	_progress.modulate = _style.progress_color
	_art.texture = _style.art
	_art.material = _style.art_material
	_style.begin(self)
	_configure_particles()
	_update_traveler()
	_update_marker()
	_root.modulate.a = 0.0
	show()
	set_process(true)
	_particles.restart()
	_particles.emitting = true
	await _fade_to(1.0, duration)


func dismiss(duration: float) -> void:
	await _fade_to(0.0, duration)
	_particles.emitting = false
	set_process(false)
	hide()


func set_load_progress(fraction: float) -> void:
	_target_progress = maxf(_target_progress, clampf(fraction, 0.0, 1.0) * RESOURCE_SHARE)


## Phần sau khi tải xong scene (biên dịch shader...): lấp đoạn RESOURCE_SHARE → 1
func set_prepare_progress(fraction: float) -> void:
	if not visible:
		return
	var share: float = RESOURCE_SHARE + clampf(fraction, 0.0, 1.0) * (1.0 - RESOURCE_SHARE)
	_target_progress = maxf(_target_progress, share)


func complete_load() -> void:
	_target_progress = 1.0
	_progress.value = 1.0
	_update_marker()


func _update_traveler() -> void:
	var art_size: Vector2 = _art.texture.get_size()
	var fit: float = maxf(_art.size.x / art_size.x, _art.size.y / art_size.y)
	var drawn: Vector2 = art_size * fit
	_style.update(self, _elapsed, drawn, (_art.size - drawn) * 0.5)


func _find_style(path: String) -> LoadingStyle:
	# Map chia nhiều scene tier: ZoneData.owns_scene nhận mọi tier của map đó
	for style: LoadingStyle in styles:
		if style != null and style.owns_scene(path):
			return style
	return null


func _update_marker() -> void:
	_marker.position.x = _progress.size.x * _progress.value - _marker.size.x * 0.5
	_marker.modulate.a = 1.0 if _progress.value >= 1.0 else 0.72 + 0.28 * sin(_elapsed * marker_pulse_speed)


func _configure_particles() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	_particles.initial_velocity_min = _style.particle_speed.x
	_particles.initial_velocity_max = _style.particle_speed.y
	_particles.position = viewport_size * _style.particle_origin
	_particles.emission_rect_extents = viewport_size * _style.particle_extents
	_particles.direction = _style.particle_direction
	_particles.gravity = _style.particle_gravity
	_particles.spread = _style.particle_spread
	_particles.color = _style.particle_color


func _fade_to(alpha: float, duration: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_root, ^"modulate:a", alpha, duration)
	await tween.finished
