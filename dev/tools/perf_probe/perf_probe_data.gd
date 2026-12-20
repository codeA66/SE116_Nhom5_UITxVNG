class_name PerfProbeData
extends Resource
## Thông số của công cụ đo hiệu năng (autoload PerfProbe). Chỉ dùng khi phát triển, không ảnh hưởng người chơi.

@export_group("Ghi số đo")
## Frame dài hơn mức này tính là một lần khựng (33,3 ms = rớt dưới 30 FPS)
@export_range(1.0, 1000.0, 0.1) var spike_threshold_ms: float = 33.3
## Số frame tối đa giữ trong bộ nhớ; đầy thì ngừng ghi để không cấp phát thêm giữa lúc đo
@export_range(600, 200000, 1) var max_frames: int = 36000
## Thư mục ghi file CSV và bản tóm tắt
@export var output_dir: String = "user://perf"

@export_group("Hiện trên màn hình")
## Action trong Input Map để bật / tắt dòng chữ FPS ở góc màn hình
@export var overlay_action: StringName = &"perf_overlay"
## Bao lâu cập nhật chữ một lần; cập nhật mỗi frame thì chính Label cũng tốn thời gian
@export_range(0.1, 5.0, 0.05) var overlay_refresh_sec: float = 0.5

@export_group("Đo tự động (--perf-bench)")
## Chờ sau khi khu sẵn sàng rồi mới bắt đầu, để shader và vật lý ổn định
@export_range(0.0, 30.0, 0.5) var bench_start_delay_sec: float = 3.0
## Bỏ qua khoảng này sau mỗi lần dịch chuyển (camera, quái gần đó vừa thức dậy)
@export_range(0.0, 10.0, 0.5) var bench_settle_sec: float = 2.0
## Thời gian ghi tại mỗi điểm xuất hiện
@export_range(1.0, 120.0, 0.5) var bench_sample_sec: float = 8.0
## Số điểm xuất hiện tối đa mỗi khu; khu nhiều điểm thì lấy rải đều
@export_range(1, 64, 1) var bench_max_spawns: int = 12
