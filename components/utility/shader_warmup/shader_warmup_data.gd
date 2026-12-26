class_name ShaderWarmupData
extends Resource
## Thông số biên dịch sẵn shader lúc vào khu. Chỉnh trong file .tres, không cần sửa code.

## Số frame vẽ mỗi lô bản sao trước camera. Particle cần 1–2 frame mới phát hạt nên không để dưới 2
@export_range(1, 30) var frames: int = 2
## Số bản sao (tổ hợp kiểu vẽ + vật liệu) tối đa đưa vào vẽ cùng lúc. Chia lô để mỗi frame chỉ biên dịch một ít
## shader: bản web không bị trình duyệt coi là treo. Lớn hơn = xong nhanh hơn trên desktop nhưng mỗi frame đứng lâu hơn
@export_range(1, 512) var batch_size: int = 16
## Lô tối đa trên bản web (thay batch_size). Trình duyệt dịch shader chậm hơn desktop nhiều; giữ nhỏ để một lô gặp
## toàn shader mới không làm một frame đứng vài giây. 128 từ 25/12/2026: phần lớn shader đã dịch sẵn trong kho của trang
## (WebShaderPool) nên lô lớn không đứng nữa; lô vẫn bắt đầu nhỏ và co lại theo frame_budget_ms
@export_range(1, 512) var web_batch_size: int = 128
## Lô nhỏ nhất. Lô bắt đầu từ cỡ này rồi lớn dần nếu frame còn nhanh
@export_range(1, 512) var min_batch_size: int = 1
## Thời gian tối đa mong muốn cho một lô (ms). Lô vừa vẽ lâu hơn thì lô sau nhỏ lại, nhanh hơn một nửa thì gấp đôi
## (tối đa batch_size). Trình duyệt dịch mỗi shader ~200 ms (đo 03/12/2026, Intel UHD, Chrome) nên lô cố định 16 bản
## sao từng làm một frame đứng 15–19 s và Chrome báo trang không phản hồi. 0 = luôn dùng batch_size
@export_range(0.0, 10000.0, 10.0) var frame_budget_ms: float = 500.0
## Số shader mới (chưa từng vẽ trong lần warmup này) tối đa trong một lô trên desktop. 0 = không giới hạn
@export_range(0, 64) var max_new_shaders: int = 0
## Như max_new_shaders nhưng cho bản web. Web dịch shader mới đầu tiên kèm 4 biến thể mặc định (vài giây) và đứng cả
## trang trong lúc dịch: một lô gặp nhiều shader mới từng làm một frame đứng 9–25 s (đo 09/12/2026). Giới hạn 1 thì mỗi
## lần đứng chỉ còn một shader, thanh tiến trình nhích đều hơn; tổng thời gian dịch không đổi
@export_range(0, 64) var web_max_new_shaders: int = 1
## Bản web dùng template vá engine: trình duyệt dịch nhiều shader cùng lúc (KHR_parallel_shader_compile) thay vì từng
## cái một và trang không đứng trong lúc dịch. Template chính thức, desktop hay trình duyệt không có extension thì tự
## dùng cách cũ. Tắt để đo so sánh
@export var async_compile: bool = true
## Dịch song song cả shader xử lý hạt (cần async_compile). Bật được từ 25/12/2026: shader_pool.js đã bỏ phần va chạm
## thừa nên shader hạt còn 0,4-1 s thay vì 2-2,7 s. Tắt: mỗi lô chỉ một shader hạt mới (web_max_new_shaders)
@export var async_particles: bool = true
## Chờ tối đa (giây) cho shader đang dịch song song xong rồi mới mở màn. Quá hạn thì phần còn lại được chờ dịch nốt lúc vẽ
@export_range(1.0, 600.0, 1.0) var async_wait_timeout: float = 120.0
## Khoảng cách từ camera tới chỗ đặt bản sao (m); phải nằm trong khung nhìn của camera
@export var distance_from_camera: float = 6.0
## Scene chỉ được tạo lúc chạy (đạn, mô hình vũ khí...) nên khu không có sẵn: quét hình của chúng mà không đưa vào cây
@export var extra_scenes: Array[PackedScene] = []
## Chạy headless (test tự động) không có GPU nên không có gì để biên dịch
@export var skip_when_headless: bool = true
## Tag của ShaderWarmupRequirement (ZoneTagWarmupCondition) mà khu này bỏ qua: hình ảnh không thể xuất hiện trong khu
## (Hub không có quái: &"enemy_combat"). Mỗi shader bỏ được tiết kiệm vài giây trên web
@export var excluded_tags: Array[StringName] = []

@export_group("Biên dịch bổ sung giữa chừng")
## Điều kiện của ShaderWarmupRequirement thành đúng khi đang chơi (nhặt kỹ năng, nhận bùa): vẽ bản sao thu nhỏ trước
## camera, không che màn. Tỉ lệ thu nhỏ đủ để không thấy nhưng vẫn qua culling nên shader vẫn được biên dịch
@export_range(0.0001, 1.0, 0.0001) var late_copy_scale: float = 0.001
## Số bản sao vẽ mỗi lô khi biên dịch bổ sung (mỗi lô giữ data.frames frame)
@export_range(1, 64) var late_batch_size: int = 4

@export_group("Ẩn khu lúc warmup")
## Camera chỉ thấy bản sao trong lúc warmup: không vẽ cả khu ở lô đầu nên không có frame đứng vài chục giây
## (đo trên web: frame dài nhất level_1 từ 46.5 s xuống 5.6 s). Đèn có hướng được thêm probe_layer trong lúc warmup để
## camera vẫn tính (Godot bỏ đèn có hướng ngoài cull_mask của camera), nên bản sao dịch đúng biến thể có mặt trời + bóng
@export var hide_scene: bool = true
## Visual layer riêng của bản sao (1–20). Không trùng layer đang dùng (layer 20 là của gương phẳng)
@export_range(1, 20) var probe_layer: int = 19

@export_group("Biến thể theo đèn")
## Vật trong khu bị đèn omni / spot chiếu tới dùng biến thể shader khác (có vòng lặp đèn điểm, hoặc thêm pass bóng nếu
## đèn có bóng). Bản sao của vật đó bật thêm layer tương ứng; đèn tạm ở chỗ vẽ bản sao chỉ chiếu layer đó
## (light_cull_mask) nên các bản sao khác không nhận nhầm biến thể. Mỗi loại một layer riêng, không trùng probe_layer
## và layer đang dùng việc khác
@export_range(1, 20) var omni_probe_layer: int = 18
@export_range(1, 20) var omni_shadow_probe_layer: int = 17
@export_range(1, 20) var spot_probe_layer: int = 16
@export_range(1, 20) var spot_shadow_probe_layer: int = 15
## Tầm của đèn tạm (m): phải phủ hết bản sao quanh chỗ vẽ (vật lớn như cả sàn khu vẫn nằm trong tầm)
@export var light_probe_range: float = 500.0
## Góc nón của đèn spot tạm (độ). Dưới 90 để giữ đúng kiểu đèn spot thường
@export_range(1.0, 89.0, 1.0) var spot_probe_angle: float = 80.0

@export_group("Thanh tiến trình")
## Thanh mảnh ở đáy lớp phủ đen; khu có màn loading minh hoạ thì màn đó che lên và tự hiện tiến trình
@export var show_progress_bar: bool = true
## Chiều cao thanh (px)
@export_range(1.0, 32.0, 1.0) var progress_bar_height: float = 4.0
@export var progress_bar_color: Color = Color(1.0, 0.85, 0.6, 0.85)


## Lô tối đa theo nền tảng đang chạy
func get_max_batch_size() -> int:
	return web_batch_size if OS.has_feature("web") else batch_size


## Số shader mới tối đa mỗi lô theo nền tảng đang chạy (0 = không giới hạn)
func get_max_new_shaders() -> int:
	return web_max_new_shaders if OS.has_feature("web") else max_new_shaders
