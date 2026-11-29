class_name PortalVisual
extends Node3D
## Lớp cơ sở cho hình của cổng dịch chuyển. Portal chỉ gọi các hàm ở đây, nên thêm kiểu cổng mới
## (vết nứt, màn năng lượng ở hub...) = thêm một lớp con, không sửa Portal.
## Mặc định: mở và chui vào tức thì, không hiệu ứng.

## Phát khi phần mở cổng diễn xong; Portal chỉ nhận player sau tín hiệu này
signal opened
## Phát khi hiệu ứng chui vào xong; Portal đổi khu sau tín hiệu này
signal entry_finished


## Màu theo khu đích (Portal gọi trước mọi hàm khác)
func configure_tint(_color: Color) -> void:
	pass


## Kiểu hình riêng theo khu đích (ZoneData.gate_style); lớp con không dùng thì bỏ qua
func apply_style(_style: Resource) -> void:
	pass


## Cổng bị khóa / mở lại
func set_available(available: bool) -> void:
	visible = available


## Diễn cảnh mở cổng, xong phải phát opened
func play_opening() -> void:
	show()
	opened.emit.call_deferred()


## Cổng đã mở sẵn (vào khu khi cổng vốn mở)
func show_idle() -> void:
	show()


## Diễn cảnh player chui vào, trả thời lượng; xong phải phát entry_finished
func play_entry() -> float:
	entry_finished.emit.call_deferred()
	return 0.0
