class_name DifficultyData
extends Resource
## Một chế độ độ khó (Siêu dễ, Dễ, Khó...). Chọn lúc tạo hồ sơ, lưu theo hồ sơ, không đổi được.
## Khác nhau ở danh sách luật: thêm chế độ hay luật mới = thêm .tres / file luật mới, không sửa code có sẵn.

## Khoá lưu trong file save (PlayerProgress.difficulty_id)
@export var id: StringName
## Tên hiện trên menu và ô hồ sơ (tiếng Việt gốc, dịch qua en.po)
@export var display_name: String
## Một hai câu giải thích trên màn chọn độ khó
@export_multiline var description: String
## Chế độ chưa làm xong: có dữ liệu nhưng ẩn khỏi màn chọn
@export var locked: bool = false
## Luật áp dụng khi chơi hồ sơ có độ khó này. Rỗng = game gốc
@export var rules: Array[DifficultyRule] = []
