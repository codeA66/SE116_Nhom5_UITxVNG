class_name ForgeCall
extends Node
## Tiếng búa vọng khắp tầng 2: có ai đó cứ gõ mãi một tiếng ngân dài ("nghỉ thôi"). Mỗi phòng nghe thấy là một node con
## ForgeCallRoom: xa thì nhỏ và thưa, lên cao dần trong tháp thì to và dồn.
## Đang đánh nhau thì im, dọn xong phòng tiếng búa mới gõ lại. Phòng không có node con thì không có tiếng; đỉnh tháp cố ý
## để trống nên tới đó im bặt. Xem ký ức hoặc Voi đã gục thì ông thôi gõ hẳn.
## Hiệu năng: một tween đếm nhịp, chỉ chạy khi đang ở phòng nghe thấy; mọi thứ khác nghe signal.

signal beat(room: ForgeCallRoom)

## Có một trong các cờ này thì tiếng búa dứt hẳn
@export var silenced_by: Array[StringName] = []
@export var voice: AudioStreamPlayer
## Từ lúc phòng yên tới tiếng búa đầu tiên
@export_range(0.05, 10.0, 0.05, "suffix:s") var first_wait: float = 1.6

var _room: ForgeCallRoom
var _timer: Tween


func _ready() -> void:
	for child: Node in get_children():
		var room := child as ForgeCallRoom
		if room == null:
			continue
		room.entered.connect(_on_room_entered)
		room.exited.connect(_on_room_exited)
	GameState.progress_changed.connect(_refresh)


func _on_room_entered(room: ForgeCallRoom) -> void:
	_stop()
	_room = room
	_refresh()


func _on_room_exited(room: ForgeCallRoom) -> void:
	if room == _room:
		_stop()
		_room = null


func _refresh() -> void:
	var allowed: bool = _room != null and _room.is_quiet() and not silenced_by.any(GameState.has_flag)
	if not allowed:
		_stop()
	elif _timer == null:
		_timer = create_tween()
		_timer.tween_interval(first_wait)
		_timer.tween_callback(_strike)


func _strike() -> void:
	voice.stream = _room.sound
	voice.volume_db = _room.volume_db
	voice.play()
	_room.sway()
	beat.emit(_room)
	_timer = create_tween()
	_timer.tween_interval(_room.interval)
	_timer.tween_callback(_strike)


## Tiếng đang ngân thì để ngân nốt, chỉ thôi gõ nhát sau
func _stop() -> void:
	if _timer:
		_timer.kill()
	_timer = null
