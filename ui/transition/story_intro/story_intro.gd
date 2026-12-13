class_name StoryIntro
extends Control
## Nhận cấu hình tranh và báo hoàn thành để nơi gọi tự quyết định cảnh kế tiếp.

signal finished

const RING_STEPS: int = 40
const RING_WIDTH: float = 2.5
const RING_TRACK: Color = Color("#595962")
const RING_FILL: Color = Color("#f3cb8a")

@export var data: StoryIntroData

var _page_index: int = 0
var _changing_page: bool = false
var _finishing: bool = false
var _skip_progress: float = 0.0
var _skip_tween: Tween
var _motion_tween: Tween
var _ambient_tween: Tween
var _framing: float = 0.0
var _current_art: Control
var _incoming_art: Control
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
	_art.resized.connect(_resize_art)
	_pages.draw.connect(_draw_pages)
	_skip.button_down.connect(_begin_skip)
	_skip.button_up.connect(_cancel_skip)
	_skip.focus_exited.connect(_cancel_skip)
	_ring.draw.connect(_draw_ring)


func _gui_input(event: InputEvent) -> void:
	if _finishing:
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
		if page == null or not ResourceLoader.exists(page.artwork, "Texture2D"):
			return false
		if not page.boat.is_empty() and not ResourceLoader.exists(page.boat, "Texture2D"):
			return false
	_page_index = 0
	_finishing = false
	_changing_page = true
	_fade.color.a = 1.0
	_set_art(_current_art, data.pages[0])
	_request_next_page()
	_current_art.modulate.a = 1.0
	_incoming_art.hide()
	_caption.text = data.pages[0].caption
	show()
	grab_focus()
	_open_first_page()
	return true


func _open_first_page() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, ^"color:a", 0.0, data.fade_duration)
	await tween.finished
	_changing_page = false
	_start_motion()


func _advance() -> void:
	if _changing_page or _finishing:
		return
	if _page_index + 1 >= data.pages.size():
		_finish()
		return
	_changing_page = true
	_cancel_skip()
	_stop_motion()
	_page_index += 1
	_set_art(_incoming_art, data.pages[_page_index])
	_art.move_child(_incoming_art, -1)
	_incoming_art.modulate.a = 0.0
	var blend: Tween = create_tween()
	blend.tween_property(_incoming_art, ^"modulate:a", 1.0, data.fade_duration)
	blend.parallel().tween_property(_caption, ^"modulate:a", 0.0, data.fade_duration * 0.5)
	blend.parallel().tween_callback(_set_caption).set_delay(data.fade_duration * 0.5)
	blend.parallel().tween_property(_caption, ^"modulate:a", 1.0, data.fade_duration * 0.5).set_delay(data.fade_duration * 0.5)
	await blend.finished
	_current_art.hide()
	_current_art.get_node("Artwork").texture = null
	_current_art.get_node("Boat").texture = null
	var previous_art: Control = _current_art
	_current_art = _incoming_art
	_incoming_art = previous_art
	_request_next_page()
	_changing_page = false
	_start_motion()


func _set_caption() -> void:
	_pages.queue_redraw()
	_caption.text = data.pages[_page_index].caption


func _request_next_page() -> void:
	if _page_index + 1 >= data.pages.size():
		return
	var page: StoryPageData = data.pages[_page_index + 1]
	for path: String in [page.artwork, page.boat]:
		if not path.is_empty() and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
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


func _set_art(slot: Control, page: StoryPageData) -> void:
	var base: TextureRect = slot.get_node("Artwork")
	var boat: TextureRect = slot.get_node("Boat")
	base.texture = _take_texture(page.artwork)
	boat.texture = _take_texture(page.boat)
	boat.offset_top = 0.0
	boat.offset_bottom = 0.0
	_framing = 0.0
	var glow: TextureRect = slot.get_node("Glow")
	glow.modulate = page.light_color
	_frame_art(0.0, slot, page)
	_place_glow(glow, page)
	slot.show()


func _resize_art() -> void:
	if not visible or data == null:
		return
	var page: StoryPageData = data.pages[_page_index]
	var slot: Control = _incoming_art if _incoming_art.visible else _current_art
	_frame_art(_framing, slot, page)
	_place_glow(slot.get_node("Glow"), page)


func _place_glow(glow: TextureRect, page: StoryPageData) -> void:
	glow.size = Vector2.ONE * _art.size.y * page.light_diameter
	glow.position = _art.size * page.light_position - glow.size * 0.5


func _frame_art(t: float, slot: Control, page: StoryPageData) -> void:
	_framing = t
	var anchor: Vector2 = page.start_anchor.lerp(page.end_anchor, t).clamp(Vector2.ZERO, Vector2.ONE)
	var zoom: float = lerpf(page.start_zoom, page.zoom, t)
	slot.pivot_offset = _art.size * anchor
	slot.scale = Vector2.ONE * zoom


func _start_motion() -> void:
	var page: StoryPageData = data.pages[_page_index]
	var glow: TextureRect = _current_art.get_node("Glow")
	var boat: TextureRect = _current_art.get_node("Boat")
	_motion_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion_tween.tween_method(_frame_art.bind(_current_art, page), 0.0, 1.0, data.motion_duration)
	_ambient_tween = create_tween().set_loops()
	_ambient_tween.tween_method(_move_layers.bind(boat, glow, page), 0.0, TAU, data.motion_duration)


func _move_layers(phase: float, boat: TextureRect, glow: TextureRect, page: StoryPageData) -> void:
	glow.modulate.a = page.light_color.a * (0.82 + 0.18 * cos(phase * 3.0))
	if boat.texture:
		boat.position.y = _art.size.y * boat.anchor_top + sin(phase) * page.boat_bob


func _stop_motion() -> void:
	if _ambient_tween:
		_ambient_tween.kill()
		_ambient_tween = null
	if _motion_tween:
		_motion_tween.kill()
		_motion_tween = null

func _begin_skip() -> void:
	if _changing_page or _finishing or _skip_tween != null:
		return
	_skip_tween = create_tween()
	_skip_tween.tween_method(_set_skip_progress, 0.0, 1.0, data.skip_hold_duration)
	_skip_tween.tween_callback(_complete_skip)


func _complete_skip() -> void:
	_skip_tween = null
	_finish()


func _cancel_skip() -> void:
	if _finishing:
		return
	if _skip_tween != null:
		_skip_tween.kill()
		_skip_tween = null
	_set_skip_progress(0.0)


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
	_release_pending()
	# Giữ nguyên camera và các lớp tranh cho đến khi Hub sẵn sàng.
	focus_mode = Control.FOCUS_NONE
	_skip.disabled = true
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_skip, ^"modulate:a", 0.0, data.fade_duration)
	tween.tween_property($Footer, ^"modulate:a", 0.0, data.fade_duration)
	await tween.finished
	_skip.hide()
	$Footer.hide()
	finished.emit()
