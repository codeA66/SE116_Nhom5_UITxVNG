class_name ActionSfxSet
extends Resource
## Bộ âm thanh hành động, tra theo tên sự kiện (swing, hit, roll, hurt...).
## Slot để trống (null) thì sự kiện đó im lặng, không tạo gì. Thêm sự kiện mới: thêm khoá trong .tres, không sửa code.

## Tên sự kiện -> âm thanh
@export var streams: Dictionary[StringName, AudioStream] = {}
## Tên sự kiện theo thứ tự combo. Khóa rỗng dùng cho kiếm chưa ghép nguyên tố.
@export var melee_swing_events: Dictionary[StringName, PackedStringArray] = {}
@export var volume_db: float = 0.0
## Lệch cao độ ngẫu nhiên (±) để tiếng lặp lại liên tục (bước chân, vung kiếm) không đơn điệu
@export_range(0.0, 0.5) var pitch_variation: float = 0.08


## null nếu sự kiện chưa có file âm thanh
func get_stream(event: StringName) -> AudioStream:
	return streams.get(event) as AudioStream
