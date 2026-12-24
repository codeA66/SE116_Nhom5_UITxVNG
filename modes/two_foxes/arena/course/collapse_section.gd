class_name CollapseSection
extends CourseSection
## Đoạn chạy cuối: bước lên là đất sụp dần từ sau lưng.

signal started

@export var tiles: Array[CrumbleTile] = []
@export var start_line: Area3D
## Cho chạy trước bấy lâu
@export var head_start: float = 1.3
## Mỗi phiến sụp cách nhau bấy lâu: nhỏ hơn = đất đuổi nhanh hơn
@export var interval: float = 0.55

var _running: bool = false
var _elapsed: float = 0.0
var _next: int = 0


func _ready() -> void:
	super()
	start_line.body_entered.connect(start.bind(0.0).unbind(1))
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	while _next < tiles.size() and _elapsed >= head_start + interval * _next:
		tiles[_next].collapse()
		ScreenShake.add_trauma(0.12)
		_next += 1
	if _next >= tiles.size():
		set_physics_process(false)


## elapsed: đã bắt đầu từ bấy lâu. Hai máy thấy vạch lệch nhau thì tính theo lần sớm hơn
func start(elapsed: float) -> void:
	_elapsed = maxf(_elapsed, elapsed)
	if _running:
		return
	_running = true
	set_physics_process(true)
	started.emit()


func reset_section() -> void:
	super()
	_running = false
	_elapsed = 0.0
	_next = 0
	set_physics_process(false)
