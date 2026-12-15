class_name InkRevealEffect
extends RichTextEffect
## Chữ hiện như mực thấm giấy: mỗi ký tự mờ rồi đậm dần trong fade_time giây kể từ lúc nó hiện, hạ nhẹ xuống đúng chỗ.
## Người dùng bọc chữ trong [ink]...[/ink] (wrap), gọi begin() đầu câu, mark() khi một ký tự hiện, advance() mỗi khung.
## Tính theo thời điểm hiện của từng ký tự (không theo vị trí mép): dừng ở dấu câu thì chữ phía trước vẫn đậm hết,
## chữ sau dấu câu vẫn mờ dần từ đầu.
## Chỉ bọc trong lúc chữ đang chạy: hiện xong thì đổi sang chữ thường để RichTextLabel thôi xử lý mỗi khung.

const TAG := "ink"
## Thời điểm của ký tự chưa hiện: rất xa trong tương lai nên độ đậm luôn bằng 0
const NOT_YET := 1.0e9

## RichTextLabel tìm thẻ BBCode qua biến tên bbcode
var bbcode: String = TAG
## Thời gian một ký tự đi từ mờ tới đậm hẳn (giây)
var fade_time: float = 0.12
## Ký tự mới bắt đầu cao hơn chỗ thật bấy nhiêu px
var drop: float = 4.0

var _clock: float = 0.0
var _last_mark: float = -NOT_YET
## Cấp một lần mỗi câu (không cấp mỗi khung)
var _appear: PackedFloat32Array = PackedFloat32Array()


## Bọc chữ đã thoát (escape) vào thẻ hiệu ứng
static func wrap(escaped: String) -> String:
	return "[%s]%s[/%s]" % [TAG, escaped, TAG]


## Chữ người chơi / bản dịch có thể chứa "[": thoát để BBCode không hiểu nhầm thành thẻ
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


## Bắt đầu câu mới có character_count ký tự, chưa ký tự nào hiện
func begin(character_count: int) -> void:
	_clock = 0.0
	_last_mark = -NOT_YET
	_appear.resize(maxi(character_count, 0))
	_appear.fill(NOT_YET)


## Ký tự thứ index vừa hiện
func mark(index: int) -> void:
	if index >= 0 and index < _appear.size():
		_appear[index] = _clock
		_last_mark = _clock


func advance(delta: float) -> void:
	_clock += delta


## Ký tự hiện cuối cùng đã đậm hẳn
func is_settled() -> bool:
	return _clock - _last_mark >= fade_time


func _process_custom_fx(char_fx: CharFXTransform) -> bool:
	var index: int = char_fx.relative_index
	var born: float = _appear[index] if index < _appear.size() else NOT_YET
	var amount: float = clampf((_clock - born) / maxf(fade_time, 0.001), 0.0, 1.0)
	var rest: float = 1.0 - amount
	char_fx.color.a *= amount
	char_fx.offset.y -= drop * rest * rest
	return true
