class_name DropTable
extends Resource
## Bảng rơi của một loại quái (thường / lớn / boss...). Mỗi loại quái trỏ tới một .tres; thêm mục = rơi thêm loại tiền.

@export var entries: Array[DropEntry] = []
## Mưa tiền lúc chết (boss). Để trống = rơi gọn một viên như quái thường
@export var shower: LootShowerData
