class_name BossRushStage
extends Resource
## Một trận trong Boss Rush: khu chứa boss, chỗ xuất hiện, cờ báo thắng và phần cảnh cần bỏ.
## Dùng lại scene thật của khu (đấu trường riêng hoặc tầng map). Khu là tầng map nhiều phòng thì cắt bớt lúc nạp:
## chỉ giữ keep_nodes, phần còn lại bị xoá trước khi vào cây (không chạy _ready), hoặc bị ẩn + tắt xử lý nếu nằm dưới
## hide_under (script của khu còn trỏ tới, xoá thì lỗi). Thêm boss mới = thêm một Resource này vào BossRushRun.

## Tên boss hiện ở màn kết quả
@export var title: String
## Scene khu (đường dẫn chữ, không gắn PackedScene: bản web tải gói của khu khi đổi khu, không kéo cả map vào gói core)
@export_file("*.tscn") var zone_path: String
## Cờ khu đặt khi boss bị hạ (persistent_id của trận boss)
@export var defeat_flag: StringName
## Cờ đặt sẵn trước khi khu chạy _ready (mở cửa, bỏ câu đố chặn đường...)
@export var set_flags: Array[StringName] = []

@export_group("Arrival")
## Điểm xuất hiện có sẵn trong khu. Trống = tạo điểm mới tại arrival_position
@export var spawn_id: StringName
## Toạ độ thế giới của chỗ xuất hiện (khi spawn_id trống)
@export var arrival_position: Vector3
## Hướng nhìn lúc xuất hiện (mặt phẳng XZ)
@export var arrival_facing: Vector3 = Vector3.FORWARD

@export_group("Trim")
## Gốc bắt đầu cắt cảnh, đường dẫn tính từ gốc khu ("." = cả khu). Trống = không cắt
@export var trim_root: String
## Node giữ lại (đường dẫn từ gốc khu). Node tổ tiên của chúng được giữ và duyệt tiếp vào trong
@export var keep_nodes: PackedStringArray = PackedStringArray()
## Cây con nằm dưới các gốc này thì ẩn + tắt xử lý thay vì xoá (script của khu còn trỏ tới)
@export var hide_under: PackedStringArray = PackedStringArray()
## Xoá thêm các node này kể cả khi nằm trong phần giữ lại (phần thưởng, cổng ra, cắt cảnh sau trận...)
@export var remove_nodes: PackedStringArray = PackedStringArray()
## Cổng (có lock_for_battle) đóng khi vào trận và giữ đóng: phía sau cổng là khu đã cắt, mở ra là rơi xuống hư không.
## Bỏ luôn node tự mở cổng sau trận (vd BossGateLock) trong remove_nodes.
@export var sealed_gates: PackedStringArray = PackedStringArray()

@export_group("After victory")
## Miếu đổi bùa trồi lên khi boss bị hạ (scene có script Checkpoint)
@export var checkpoint_scene: PackedScene
## Toạ độ thế giới của miếu
@export var checkpoint_position: Vector3
## Toạ độ thế giới của cổng sang trận kế
@export var portal_position: Vector3
## Hướng mặt cổng (mặt phẳng XZ)
@export var portal_facing: Vector3 = Vector3.FORWARD
