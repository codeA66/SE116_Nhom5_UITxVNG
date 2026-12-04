class_name MortarAttackData
extends Resource
## Thông số đòn bắn của Pháo Tuyết: nạp đạn, cầu tuyết bay cong rơi xuống chỗ cáo đứng lúc bắn,
## nổ gây sát thương vùng (AttackData của quái) rồi làm chậm.

## Thời gian vỗ pha lê nạp đạn trước khi bắn (s): người chơi thấy để chuẩn bị né
@export_range(0.0, 5.0, 0.05) var windup_time: float = 0.6
## Thời gian cầu bay từ miệng pháo tới điểm rơi (s)
@export_range(0.05, 10.0, 0.05) var flight_time: float = 1.2
## Độ cao vòng cung trên đường thẳng nối miệng pháo và điểm rơi (m)
@export_range(0.0, 50.0, 0.1) var arc_height: float = 4.0
## Bán kính vùng nổ (m); vòng báo trước vẽ đúng bằng bán kính này lúc nổ
@export_range(0.05, 20.0, 0.05) var blast_radius: float = 1.8
## Vòng báo trước lúc mới bắn lớn hơn vùng nổ bao nhiêu lần, thu dần về 1 lúc chạm đất
@export_range(1.0, 3.0, 0.05) var telegraph_start_scale: float = 1.4

@export_group("Slow")
## Tốc độ chạy còn lại khi bị trúng (0,5 = chậm một nửa)
@export_range(0.05, 1.0, 0.05) var slow_factor: float = 0.5
@export_range(0.0, 10.0, 0.1) var slow_duration: float = 2.0

@export_group("Physics")
## Lớp vật lý của thân người chơi (vùng nổ chỉ quét lớp này)
@export_flags_3d_physics var hit_mask: int = 2
## Lớp sàn để tìm điểm rơi dưới chân cáo
@export_flags_3d_physics var ground_mask: int = 1
