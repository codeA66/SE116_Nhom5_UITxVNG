class_name StoryIntro
extends Control
## Nhận cấu hình tranh và báo hoàn thành để nơi gọi tự quyết định cảnh kế tiếp.

signal finished

const RING_STEPS: int = 40
const RING_WIDTH: float = 2.5
const RING_TRACK: Color = Color("#595962")
const RING_FILL: Color = Color("#f3cb8a")

@export var data: StoryIntroData
@export var intro_music: AudioStream = preload("res://assets/audio/music/menu_intro/intro_tutorial_theme.ogg")

var _page_index: int = 0
var _changing_page: bool = false
var _finishing: bool = false
var _advance_pending: bool = false
var _skip_progress: float = 0.0
var _skip_tween: Tween
var _current_art: StoryFrameView
var _incoming_art: StoryFrameView
var _pending: Array[String] = []

@onready var _art: Control = $ArtFit/Art
@onready var _caption: Label = $Footer/Content/Caption
@onready var _pages: Control = $Footer/Content/Pages
@onready var _skip: Button = $Skip
@onready var _ring: Control = $Skip/Ring
@onready var _fade: ColorRect = $Fade


func _ready() -> void:
	_current_art = $ArtFit/Art/Front
	_incoming_art = $ArtFit/Art/Back
	_current_art.motion_finished.connect(_on_motion_finished)
	_incoming_art.motion_finished.connect(_on_motion_finished)
	_pages.draw.connect(_draw_pages)
	_skip.button_down.connect(_begin_skip)
	_skip.button_up.connect(_cancel_skip)
	_skip.focus_exited.connect(_cancel_skip)
	_ring.draw.connect(_draw_ring)


func _gui_input(event: InputEvent) -> void:
	if _finishing:
		accept_event()
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var tap: bool = event is InputEventScreenTouch and event.pressed
	if click or tap or event.is_action_pressed(&"ui_accept"):
		accept_event()
		if _skip_tween == null:
			grab_focus()
			_advance()


func _draw_pages() -> void:
	if data == null:
		return
	var center: Vector2 = _pages.size * 0.5
	var spacing: float = 24.0
	var edge: float = spacing * (data.pages.size() + 0.5) * 0.5
	for side: float in [-1.0, 1.0]:
		_draw_rule(center, side, edge)
	for i: int in data.pages.size():
		var pos: Vector2 = center + Vector2.RIGHT * spacing * (i - (data.pages.size() - 1) * 0.5)
		var radius: float = 5.5 if i == _page_index else 3.5
		var color: Color = RING_FILL if i == _page_index else Color(0.85, 0.81, 0.7, 0.45)
		_pages.draw_colored_polygon(PackedVector2Array([pos + Vector2.UP * radius, pos + Vector2.RIGHT * radius,
			pos + Vector2.DOWN * radius, pos + Vector2.LEFT * radius]), color)


func _draw_rule(center: Vector2, side: float, edge: float) -> void:
	var start: Vector2 = center + Vector2.RIGHT * side * edge
	_pages.draw_line(start, start + Vector2.RIGHT * side * 58.0, Color(0.86, 0.76, 0.56, 0.46), 1.0, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_node_ready():
		_cancel_skip()


## Trả false nếu chưa có dữ liệu để nơi gọi tiếp tục vào game.
func play() -> bool:
	if visible or data == null or data.pages.is_empty():
		return false
	for page: StoryPageData in data.pages:
		if page == null or page.frame == null or page.frame.layers.is_empty():
			return false
		for layer: StoryLayerData in page.frame.layers:
			if layer == null or not ResourceLoader.exists(layer.texture_path, "Texture2D"):
				return false
	_page_index = 0
	_advance_pending = false
	_finishing = false
	_changing_page = true
	_fade.color.a = 1.0
	_current_art.prepare(data.pages[0].frame, _take_texture)
	_request_next_page()
	_current_art.modulate.a = 1.0
	_incoming_art.release()
	_pages.queue_redraw()
	_caption.text = data.pages[0].caption
	show()
	grab_focus()
	if intro_music != null and SceneManager != null and SceneManager.has_method(&"play_zone_music_track"):
		SceneManager.play_zone_music_track(intro_music, 1.0)
	_open_first_page()
	return true


func _open_first_page() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, ^"color:a", 0.0, data.fade_duration)
	await tween.finished
	_changing_page = false
	_start_frame()


func _on_motion_finished() -> void:
	# Giữ quyền ưu tiên cho thao tác Bỏ qua đang diễn ra.
	if _skip_tween != null:
		_advance_pending = true
		return
	_advance()


func _advance() -> void:
	if _changing_page or _finishing:
		return
	if _page_index + 1 >= data.pages.size():
		_finish()
		return
	_changing_page = true
	_cancel_skip()
	_page_index += 1
	_current_art.freeze()
	_incoming_art.prepare(data.pages[_page_index].frame, _take_texture)
	var previous_art: StoryFrameView = _current_art
	_current_art = _incoming_art
	_incoming_art = previous_art
	_art.move_child(_current_art, -1)
	_current_art.modulate.a = 0.0
	_request_next_page()
	var blend: Tween = create_tween()
	blend.tween_property(_current_art, ^"modulate:a", 1.0, data.fade_duration)
	var half_fade: float = data.fade_duration * 0.5
	blend.parallel().tween_property(_caption, ^"modulate:a", 0.0, half_fade)
	blend.parallel().tween_callback(_set_caption).set_delay(half_fade)
	blend.parallel().tween_property(_caption, ^"modulate:a", 1.0, half_fade).set_delay(half_fade)
	blend.tween_callback(_on_frame_blended)


func _on_frame_blended() -> void:
	_incoming_art.release()
	_changing_page = false
	_start_frame()


func _start_frame() -> void:
	var page: StoryPageData = data.pages[_page_index]
	var frame: StoryFrameData = page.frame
	var duration: float = frame.motion_duration if frame.motion_duration > 0.0 else data.motion_duration
	_current_art.play_motion(duration, data.motion_duration)


func _set_caption() -> void:
	_pages.queue_redraw()
	_caption.text = data.pages[_page_index].caption


func _request_next_page() -> void:
	if _page_index + 1 < data.pages.size():
		_request_frame(data.pages[_page_index + 1].frame)


func _request_frame(frame: StoryFrameData) -> void:
	for layer: StoryLayerData in frame.layers:
		var path: String = layer.texture_path
		if _pending.has(path) or ResourceLoader.has_cached(path):
			continue
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_pending.append(path)


func _take_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _pending.has(path):
		_pending.erase(path)
		return ResourceLoader.load_threaded_get(path) as Texture2D
	return load(path) as Texture2D


func _exit_tree() -> void:
	# Nhận lại yêu cầu còn dang dở nếu thoát game giữa trang.
	_release_pending()


func _release_pending() -> void:
	for path: String in _pending:
		ResourceLoader.load_threaded_get(path)
	_pending.clear()


func _begin_skip() -> void:
	if _changing_page or _finishing or _skip_tween != null:
		return
	_skip_tween = create_tween()
	_skip_tween.tween_method(_set_skip_progress, 0.0, 1.0, data.skip_hold_duration)
	_skip_tween.tween_callback(_complete_skip)


func _complete_skip() -> void:
	_skip_tween = null
	_advance_pending = false
	_finish()


func _cancel_skip() -> void:
	if _finishing:
		return
	if _skip_tween != null:
		_skip_tween.kill()
		_skip_tween = null
	_set_skip_progress(0.0)
	if _advance_pending:
		_advance_pending = false
		_advance()


func _set_skip_progress(value: float) -> void:
	_skip_progress = value
	_ring.queue_redraw()


func _draw_ring() -> void:
	var center: Vector2 = _ring.size * 0.5
	var radius: float = minf(center.x, center.y) - RING_WIDTH
	_ring.draw_arc(center, radius, 0.0, TAU, RING_STEPS, RING_TRACK, RING_WIDTH, true)
	if _skip_progress > 0.0:
		var start: float = -PI * 0.5
		_ring.draw_arc(center, radius, start, start + TAU * _skip_progress,
			RING_STEPS, RING_FILL, RING_WIDTH, true)


func _finish() -> void:
	if _finishing:
		return
	if _skip_tween != null:
		_cancel_skip()
	_finishing = true
	_current_art.freeze()
	_release_pending()
	# Giữ khung cuối cho tới khi bàn giao cho màn chuyển khu.
	focus_mode = Control.FOCUS_NONE
	_skip.disabled = true
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_skip, ^"modulate:a", 0.0, data.fade_duration)
	tween.tween_property($Footer, ^"modulate:a", 0.0, data.fade_duration)
	await tween.finished
	_skip.hide()
	$Footer.hide()
	finished.emit()
