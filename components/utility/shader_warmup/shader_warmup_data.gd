class_name ShaderWarmupData
extends Resource
## Thông số biên dịch sẵn shader lúc vào khu. Chỉnh trong file .tres, không cần sửa code.

## Số frame vẽ mỗi lô bản sao trước camera. Particle cần 1–2 frame mới phát hạt nên không để dưới 2
@export_range(1, 30) var frames: int = 2
## Số bản sao (tổ hợp kiểu vẽ + vật liệu) tối đa đưa vào vẽ cùng lúc. Chia lô để mỗi frame chỉ biên dịch một ít
## shader: bản web không bị trình duyệt coi là treo. Lớn hơn = xong nhanh hơn trên desktop nhưng mỗi frame đứng lâu hơn
@export_range(1, 512) var batch_size: int = 16
## Lô tối đa trên bản web (thay batch_size). Trình duyệt dịch shader chậm hơn desktop nhiều; giữ nhỏ để một lô gặp
## toàn shader mới không làm một frame đứng vài giây
@export_range(1, 512) var web_batch_size: int = 16
## Lô nhỏ nhất. Lô bắt đầu từ cỡ này rồi lớn dần nếu frame còn nhanh
@export_range(1, 512) var min_batch_size: int = 1
## Thời gian tối đa mong muốn cho một lô (ms). Lô vừa vẽ lâu hơn thì lô sau nhỏ lại, nhanh hơn một nửa thì gấp đôi
## (tối đa batch_size). Trình duyệt dịch mỗi shader ~200 ms (đo 03/12/2026, Intel UHD, Chrome) nên lô cố định 16 bản
## sao từng làm một frame đứng 15–19 s và Chrome báo trang không phản hồi. 0 = luôn dùng batch_size
@export_range(0.0, 10000.0, 10.0) var frame_budget_ms: float = 500.0
## Khoảng cách từ camera tới chỗ đặt bản sao (m); phải nằm trong khung nhìn của camera
@export var distance_from_camera: float = 6.0
## Scene chỉ được tạo lúc chạy (đạn, mô hình vũ khí...) nên khu không có sẵn: quét hình của chúng mà không đưa vào cây
@export var extra_scenes: Array[PackedScene] = []
## Chạy headless (test tự động) không có GPU nên không có gì để biên dịch
@export var skip_when_headless: bool = true

@export_group("Ẩn khu lúc warmup")
## Camera chỉ thấy bản sao trong lúc warmup: không vẽ cả khu ở lô đầu nên không có frame đứng vài chục giây
## (đo trên web: frame dài nhất level_1 từ 46.5 s xuống 5.6 s). Đèn vẫn chiếu nên bản có ánh sáng vẫn được biên dịch
@export var hide_scene: bool = true
## Visual layer riêng của bản sao (1–20). Không trùng layer đang dùng (layer 20 là của gương phẳng)
@export_range(1, 20) var probe_layer: int = 19

@export_group("Thanh tiến trình")
## Thanh mảnh ở đáy lớp phủ đen; khu có màn loading minh hoạ thì màn đó che lên và tự hiện tiến trình
@export var show_progress_bar: bool = true
## Chiều cao thanh (px)
@export_range(1.0, 32.0, 1.0) var progress_bar_height: float = 4.0
@export var progress_bar_color: Color = Color(1.0, 0.85, 0.6, 0.85)


## Lô tối đa theo nền tảng đang chạy
func get_max_batch_size() -> int:
	return web_batch_size if OS.has_feature("web") else batch_size
