class_name DetailEntry
extends RefCounted
## Nội dung bảng chi tiết bên phải màn Tab. Mỗi loại ô tự dựng một DetailEntry; bảng chỉ hiển thị,
## không biết đó là nguyên tố, vũ khí hay vật phẩm. Thêm loại ô mới không cần sửa bảng.

var title: String = ""
## Dòng nhỏ dưới tên (cấp, loại vật phẩm...)
var subtitle: String = ""
var accent: Color = Color.WHITE
## Hình: kỹ năng có hình cáo dựng từ model (ưu tiên), không thì ảnh / biểu tượng
var art_ability: AbilityData
var art_texture: Texture2D
## Tranh ngang thay cho hình mặc định nếu có trong bộ tranh của trang.
var painting: Texture2D
## Các phần theo thứ tự hiện: đoạn chữ {heading, text, warning} hoặc khối giao diện riêng {block} (lộ trình nâng cấp...).
## Bảng chi tiết nhận quyền sở hữu khối và tự xóa khi đổi ô
var sections: Array[Dictionary] = []
## Câu truyện nhỏ cuối bảng
var lore: String = ""
## Dòng hướng dẫn thao tác ở đáy bảng (một dòng)
var hint: String = ""
## Phím vẽ trong ô viền trước dòng hướng dẫn ("Enter"...); trống = chỉ có chữ
var hint_key: String = ""
## Chấm cấp dưới dòng phụ: level / max_level (max_level <= 0 = không hiện), tô màu accent
var level: int = 0
var max_level: int = 0
## Bảng chỉ số hai cột {label, value} (vũ khí...), nằm sau các đoạn mô tả
var stats: Array[Dictionary] = []
## Hiển thị các chỉ số thành cột có trọng lượng bằng nhau.
var column_stats: bool = false


## Chèn một khối giao diện vào đúng chỗ hiện tại trong thứ tự các phần
func add_block(block: Control) -> DetailEntry:
	if block:
		sections.append({"block": block})
	return self


func add_section(heading: String, text: String, warning: bool = false) -> DetailEntry:
	if not text.is_empty():
		sections.append({"heading": heading, "text": text, "warning": warning})
	return self


func add_highlighted_section(heading: String, text: String) -> DetailEntry:
	if not text.is_empty():
		sections.append({"heading": heading, "text": text, "warning": false, "highlighted": true})
	return self
