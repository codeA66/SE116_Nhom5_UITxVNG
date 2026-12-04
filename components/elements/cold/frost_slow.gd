class_name FrostSlow
extends Node
## Làm chậm có thời hạn (trúng cầu tuyết pháo cối...). Gắn tạm làm con của nhân vật, hết giờ tự gỡ.
## Nhân vào move_speed_scale rồi chia lại khi hết: không xoá buff tốc độ có sẵn, không đụng MovementStats
## (ColdZone / mạng nhện đang thay MovementStats, hai cách chạy song song không đè nhau).
## Trúng lại khi đang chậm: chỉ làm mới thời gian, không nhân chồng.

const NODE_NAME := &"FrostSlow"

var _target: Character
var _factor: float = 1.0
var _left: float = 0.0


## Làm chậm target còn factor (0..1] trong duration giây. duration <= 0 hoặc factor >= 1 thì bỏ qua
static func apply(target: Character, factor: float, duration: float) -> void:
	if target == null or duration <= 0.0 or factor >= 1.0:
		return
	var slow := target.get_node_or_null(NodePath(NODE_NAME)) as FrostSlow
	if slow == null:
		slow = FrostSlow.new()
		slow.name = NODE_NAME
		target.add_child(slow)
		slow._start(target, factor)
	slow._left = maxf(slow._left, duration)


func _start(target: Character, factor: float) -> void:
	_target = target
	# Chặn dưới: factor 0 thì chia lại sẽ lỗi, và đứng im hoàn toàn không phải ý "làm chậm"
	_factor = clampf(factor, 0.05, 1.0)
	_target.move_speed_scale *= _factor


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_finish()


func _exit_tree() -> void:
	_restore()


func _finish() -> void:
	_restore()
	queue_free()


func _restore() -> void:
	if is_instance_valid(_target) and _factor < 1.0:
		_target.move_speed_scale /= _factor
	_factor = 1.0
