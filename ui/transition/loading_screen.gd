class_name LoadingScreen
extends CanvasLayer
## Giữ tranh và hiệu ứng trên màn hình trong lúc thay scene.
## Thanh tiến trình chia theo các bước tải (tải gói web, đọc file, dựng khu, warmup shader); bước nào chưa báo tiến độ thì
## thanh vẫn bò chậm dần về cuối bước đó, để người chơi không thấy thanh đứng im. Riêng bước tải gói web chạy đúng theo
## dung lượng đã nhận.

## Thứ tự các bước một lần đổi khu; SceneManager / ZoneRoot báo bước nào đang chạy
enum Stage { DOWNLOAD, READ, BUILD, PREPARE }

const MB := 1048576.0

## Mỗi khu có màn tải có tranh là một LoadingStyle; khu không có style thì SceneManager dùng màn mờ đen
@export var styles: Array[LoadingStyle] = []

@export_group("Tải gói web")
## Phần thanh dành cho bước tải gói của khu (bản web, khi gói chưa có sẵn); các bước sau chia phần còn lại
@export_range(0.0, 0.95, 0.05) var download_weight: float = 0.6
@export var download_text: String = "Đang tải dữ liệu khu vực"

@export_group("Tiến độ")
@export var progress_response: float = 5.0
@export var marker_pulse_speed: float = 3.5
## Khi đã đọc xong tài nguyên, chỉ hiện thanh nếu dựng đền còn mất thời gian.
@export_range(0.0, 3.0, 0.05) var story_progress_delay: float = 0.6
## Phần thanh cho từng bước (đọc file, dựng khu, warmup shader) trên PC, tự chuẩn hoá về tổng 1.
## Đo 07/12/2026 (MX230, có shader cache): Gió 3,1 / 0,7 / 7,9 s, Lửa 1,6 / 1,1 / 1,7 s, Hub 3,6 / 0,2 / 1,3 s
@export var desktop_stage_weights: Vector3 = Vector3(0.35, 0.10, 0.55)
## Như trên cho bản web (chưa đo riêng trên web: tạm bằng PC)
@export var web_stage_weights: Vector3 = Vector3(0.35, 0.10, 0.55)
## Giữa hai lần báo tiến độ, sau chừng này giây thanh bò được ~63% khoảng còn lại tới stage_creep_limit của bước
@export_range(0.1, 30.0, 0.1) var stage_creep_time: float = 2.5
## Tối đa bao nhiêu phần của một bước được bò khi chưa có báo cáo thật (chừa chỗ để báo cáo thật đẩy tiếp)
@export_range(0.0, 1.0, 0.01) var stage_creep_limit: float = 0.85

var _style: LoadingStyle
var _elapsed: float = 0.0
var _target_progress: float = 0.0
var _stage: Stage = Stage.READ
## Phần đã đi của bước hiện tại lúc nhận báo cáo gần nhất; thanh bò tiếp từ đây chứ không bò lại từ 0
var _stage_base: float = 0.0
## Thời gian từ báo cáo gần nhất của bước hiện tại
var _since_report: float = 0.0
## Phần thanh của từng Stage, tổng 1; tính lại mỗi lần hiện vì có lần phải tải gói, có lần không
var _weights: PackedFloat32Array = []
var _shown_percent: int = -1
var _story: Control

## Style gọi tới các node này để điều khiển nhân vật / lớp sương
@onready var traveler: Sprite2D = $Root/Traveler
@onready var mist: ColorRect = $Root/WindMist
@onready var _root: Control = $Root
@onready var _art: TextureRect = $Root/Art
@onready var _particles: CPUParticles2D = $Root/Particles
@onready var _progress: ProgressBar = $Root/Progress
@onready var _marker: ColorRect = $Root/Progress/Marker
@onready var _percent: Label = $Root/Percent
@onready var _download: Label = $Root/Download
@onready var _music: AudioStreamPlayer = $Music
@onready var _story_host: Control = $Root/Story
@onready var _dim: ColorRect = $Root/Story/Dim


func _ready() -> void:
	_set_weights(false)
	set_process(false)


func _process(delta: float) -> void:
	_elapsed += delta
	_since_report += delta
	if _story == null:
		_update_traveler()
	elif not _progress.visible and _elapsed >= story_progress_delay and _target_progress < 1.0:
		_progress.show()
	_target_progress = maxf(_target_progress, _stage_target())
	_progress.value = move_toward(_progress.value, _target_progress, progress_response * delta)
	_update_marker()


func supports_zone(path: String) -> bool:
	return _find_style(path) != null


## downloading: gói web của khu chưa có, sẽ báo tiến độ qua set_download_progress trước khi đọc file
func present(path: String, duration: float, story: Control = null, already_loaded: bool = false, downloading: bool = false) -> void:
	_style = _find_style(path)
	_elapsed = 0.0
	_target_progress = 0.0
	_set_weights(downloading)
	_stage = Stage.DOWNLOAD if downloading else Stage.READ
	_stage_base = 0.0
	_since_report = 0.0
	_download.hide()
	_progress.value = 0.0
	_progress.modulate = _style.progress_color if _style != null else Color.WHITE
	if _style != null:
		for label: Label in [_percent, _download]:
			label.add_theme_color_override(&"font_color", _style.percent_color)
			label.add_theme_color_override(&"font_outline_color", _style.percent_outline)
	_story = story
	if _story != null:
		# Chuyển cả cây tranh sang CanvasLayer tồn tại xuyên scene, không sao chép texture.
		_story.reparent(_story_host, false)
		_story_host.move_child(_story, 0)
		_story_host.show()
		_art.hide()
		_particles.hide()
		traveler.hide()
		mist.hide()
		_percent.hide()
		_progress.visible = not already_loaded
		_update_marker()
		_root.modulate.a = 1.0
		_dim.modulate.a = 0.0
		show()
		set_process(true)
		await create_tween().tween_property(_dim, ^"modulate:a", 1.0, duration).finished
		return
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
	_music.volume_linear = 1.0
	_music.play()
	await _fade_to(1.0, duration).finished


func dismiss(duration: float) -> void:
	var fade: Tween = _fade_to(0.0, duration)
	fade.parallel().tween_property(_music, ^"volume_linear", 0.0, duration)
	await fade.finished
	_music.stop()
	_particles.emitting = false
	set_process(false)
	hide()
	if _story != null:
		_story.queue_free()
		_story = null
		_story_host.hide()
		_art.show()
		_particles.show()
		_percent.show()
		_progress.show()


## Bước tải gói web của khu, tính bằng byte
func set_download_progress(loaded: float, total: float) -> void:
	if _stage != Stage.DOWNLOAD or total <= 0.0:
		return
	_download.text = "%s: %d / %d MB" % [tr(download_text), roundi(loaded / MB), roundi(total / MB)]
	_download.show()
	_report_stage(Stage.DOWNLOAD, loaded / total)


## Bước đọc file ở luồng nền, 0 → 1
func set_load_progress(fraction: float) -> void:
	_report_stage(Stage.READ, fraction)


## Đã đọc xong, bắt đầu dựng khu (change_scene: thường đứng một frame dài)
func begin_build() -> void:
	_report_stage(Stage.BUILD, 0.0)


## Phần sau khi dựng khu (biên dịch shader...), 0 → 1
func set_prepare_progress(fraction: float) -> void:
	if not visible:
		return
	_report_stage(Stage.PREPARE, fraction)


func complete_load() -> void:
	_target_progress = 1.0
	_progress.value = 1.0
	_update_marker()


## Bước sau ghi đè bước trước (bước trước coi như xong); báo lại bước cũ thì bỏ qua để thanh không lùi
func _report_stage(stage: Stage, fraction: float) -> void:
	if stage < _stage:
		return
	if stage > _stage:
		_stage = stage
		_stage_base = 0.0
		_download.hide()
	else:
		# Giữ phần đã bò được, báo cáo thấp hơn chỗ thanh đang đứng thì không kéo lùi
		_stage_base = _stage_fraction_now()
	_stage_base = maxf(_stage_base, clampf(fraction, 0.0, 1.0))
	_since_report = 0.0
	_target_progress = maxf(_target_progress, _stage_target())


## Đích của thanh: đầu bước hiện tại + phần đã đi trong bước
func _stage_target() -> float:
	if _weights.is_empty():
		return 0.0
	var start: float = 0.0
	for i: int in _stage:
		start += _weights[i]
	return start + _weights[_stage] * _stage_fraction_now()


## Phần đã đi trong bước: từ báo cáo gần nhất bò chậm dần về stage_creep_limit cho tới báo cáo kế tiếp
func _stage_fraction_now() -> float:
	# Tải gói có số thật liên tục, bò thêm thì thanh chạy trước dữ liệu rồi đứng chờ
	if _stage == Stage.DOWNLOAD:
		return _stage_base
	var room: float = maxf(stage_creep_limit - _stage_base, 0.0)
	return _stage_base + room * (1.0 - exp(-_since_report / stage_creep_time))


func _set_weights(downloading: bool) -> void:
	var weights: Vector3 = web_stage_weights if OS.has_feature("web") else desktop_stage_weights
	var download: float = download_weight if downloading else 0.0
	var scale: float = (1.0 - download) / maxf(weights.x + weights.y + weights.z, 0.0001)
	_weights = PackedFloat32Array([download, weights.x * scale, weights.y * scale, weights.z * scale])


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
	# Chỉ dựng chuỗi mới khi số phần trăm đổi, không tạo chuỗi mỗi frame
	var percent: int = floori(_progress.value * 100.0)
	if percent != _shown_percent:
		_shown_percent = percent
		_percent.text = "%d%%" % percent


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


func _fade_to(alpha: float, duration: float) -> Tween:
	var tween: Tween = create_tween()
	tween.tween_property(_root, ^"modulate:a", alpha, duration)
	return tween
