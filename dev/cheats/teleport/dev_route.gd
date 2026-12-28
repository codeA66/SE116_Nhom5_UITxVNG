class_name DevRoute
extends Resource
## Đường đi của một khu: các chỗ dịch chuyển xếp đúng thứ tự chơi. Khu có order lớn hơn chơi sau, nên có đủ mọi thứ
## của các khu trước. Thêm khu = thêm một file .tres trong routes/; thêm checkpoint = thêm một DevRouteStep.

@export var order: int = 0
@export var steps: Array[DevRouteStep] = []
