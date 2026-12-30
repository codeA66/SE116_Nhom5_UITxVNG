class_name LootShowerData
extends Resource
## Thông số "mưa tiền" khi hạ boss. Gắn vào DropTable.shower; bảng không gắn thì rơi như quái thường.
## Muốn boss khác có mưa khác: thêm một .tres, không sửa code.

## Scene trình diễn (gốc là LootShower)
@export var scene: PackedScene

@export_group("Số lượng")
## Số viên bay ra, gồm cả viên cuối. Tiền ít hơn số này thì mỗi đồng một viên
@export_range(1, 64) var piece_count: int = 24
## Phần tiền viên cuối mang
@export_range(0.0, 1.0, 0.01) var finale_share: float = 0.25
## Phun thành mấy đợt
@export_range(1, 8) var pulses: int = 3

@export_group("Nhịp")
## Camera phải ở yên trên người chơi bấy nhiêu giây mới bắt đầu
@export_range(0.0, 3.0, 0.01, "suffix:s") var start_delay: float = 0.15
## Chờ camera lâu quá thì cứ diễn, không để tiền treo mãi
@export_range(1.0, 60.0, 0.5, "suffix:s") var max_wait: float = 15.0
@export_range(0.0, 3.0, 0.01, "suffix:s") var charge_time: float = 0.42
@export_range(0.0, 0.5, 0.01, "suffix:s") var burst_hitstop: float = 0.07
## Từ viên đầu tới viên cuối rời xác boss
@export_range(0.0, 3.0, 0.01, "suffix:s") var spray_time: float = 0.42
@export var flight_time: Vector2 = Vector2(0.55, 0.78)
@export_range(0.0, 2.0, 0.01, "suffix:s") var bounce_time: float = 0.42
## Khoảng lặng khi ngọc đã nằm trên sàn
@export_range(0.0, 3.0, 0.01, "suffix:s") var rest_time: float = 0.3
## Từ viên đầu tới viên áp chót bắt đầu bay về người
@export_range(0.0, 5.0, 0.01, "suffix:s") var pull_time: float = 1.0
## > 1: các viên về sau dồn dập hơn
@export_range(0.2, 4.0, 0.05) var pull_rush: float = 1.7
@export_range(0.05, 3.0, 0.01, "suffix:s") var home_time: float = 0.42
@export_range(0.0, 2.0, 0.01, "suffix:s") var finale_delay: float = 0.14
@export_range(0.05, 3.0, 0.01, "suffix:s") var finale_home_time: float = 0.62
## Dư âm sau viên cuối rồi mới coi là xong
@export_range(0.05, 5.0, 0.01, "suffix:s") var ending_time: float = 0.8

@export_group("Quỹ đạo")
@export var apex_height: Vector2 = Vector2(3.4, 5.4)
## Vành rơi quanh tâm mưa (m)
@export var land_radius: Vector2 = Vector2(1.9, 5.0)
## Boss chết xa thì tâm mưa dịch về phía người chơi, cách tối đa bấy nhiêu để luôn trong khung hình
@export_range(0.5, 20.0, 0.1, "suffix:m") var max_center_distance: float = 5.0
## Tâm mưa cách xác ít nhất bấy nhiêu, để xác boss to không che mất ngọc
@export_range(0.0, 20.0, 0.1, "suffix:m") var body_gap: float = 3.4
@export_range(0.0, 3.0, 0.05, "suffix:m") var bounce_height: float = 0.55
## Mỗi đốm lơ lửng ở một độ cao ngẫu nhiên trong khoảng này (m)
@export var hover_height: Vector2 = Vector2(0.35, 1.5)
## Vòng cung khi bay về người
@export_range(0.0, 6.0, 0.05, "suffix:m") var home_arc: float = 1.7
@export_range(0.0, 3.0, 0.05, "suffix:m") var chest_height: float = 0.9

@export_group("Hình")
## Bề ngang đốm nhỏ nhất và to nhất (m). Giữ nhỏ hơn hẳn nhân vật: cái đã nằm ở cả đám, không ở từng cục
@export var piece_size: Vector2 = Vector2(0.2, 0.5)
@export_range(0.0, 30.0, 0.1, "suffix:m") var burst_ring: float = 15.0
@export_range(0.0, 30.0, 0.1, "suffix:m") var finale_ring: float = 11.0
## Cột sáng lúc nổ; 0 = không có
@export_range(0.0, 30.0, 0.1, "suffix:m") var beam_height: float = 0.0
@export_range(0.0, 1.0, 0.01) var burst_trauma: float = 0.42
@export_range(0.0, 1.0, 0.01) var finale_trauma: float = 0.34

@export_group("Âm thanh")
@export var charge_sound: AudioStream
@export var burst_sound: AudioStream
@export var clink_sound: AudioStream
@export var note_sound: AudioStream
@export var finale_sound: AudioStream
## Thang nốt đi lên khi từng viên về tới (nửa cung so với file gốc): ngũ cung nên nốt nào liền nhau cũng thuận tai
@export var note_steps: PackedInt32Array = PackedInt32Array([-12, -10, -8, -5, -3, 0, 2, 4, 7, 9, 12])
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -4.0
