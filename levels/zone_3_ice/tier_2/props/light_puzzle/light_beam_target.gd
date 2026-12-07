class_name LightBeamTarget
extends Node3D
## Lớp gốc cho vật mà tia sáng (LightSource) tương tác: gương bẻ tia, bệ nhận hấp thụ tia...
## Thân va chạm của vật đặt trên layer light_beam (và world nếu cần chặn người chơi) và là con cháu của node này:
## nguồn sáng đi ngược lên cây từ collider để tìm LightBeamTarget. Thêm loại vật mới (lăng kính, bệ chuyển tiếp)
## chỉ cần kế thừa lớp này, không sửa LightSource.


## Hướng tia đi tiếp sau khi chạm vật tại hit_point. Vector3.ZERO = hấp thụ (tia dừng ở đây).
func redirect(_direction: Vector3, _hit_point: Vector3, _hit_normal: Vector3) -> Vector3:
	return Vector3.ZERO


## Tia bắt đầu chạm vật (sau một lần dò tia)
func beam_entered() -> void:
	pass


## Tia thôi chạm vật
func beam_exited() -> void:
	pass


## Báo mọi nguồn sáng dò lại tia (gương xoay xong, cửa mở...)
func notify_beam_changed() -> void:
	get_tree().call_group(LightSource.GROUP, &"request_retrace")
