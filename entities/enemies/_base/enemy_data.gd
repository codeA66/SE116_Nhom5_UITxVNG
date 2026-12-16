class_name EnemyData
extends Resource
## Thông số một loại quái. Thêm loại quái mới = thêm file .tres, không sửa code.

@export var display_name: String = "Quái"
## Trang Sổ Quái Vật của loài này (BestiaryEntryData.id); trống = không ghi vào sổ (quái thử, quái chưa có trang)
@export var bestiary_id: StringName
@export var max_health: int = 300
## Tốc độ, gia tốc, trọng lực của quái
@export var movement: MovementStats

@export_group("Sense")
## Player vào trong bán kính này thì bắt đầu đuổi (m)
@export var detect_range: float = 7.0
## Player ra xa hơn bán kính này thì bỏ đuổi, quay về chỗ cũ (m); nên lớn hơn detect_range
@export var lose_range: float = 11.0
## Đi xa chỗ xuất phát hơn mức này thì bỏ đuổi (không đuổi mãi theo player)
@export var leash_range: float = 14.0

@export_group("Attack")
@export var attack: AttackData
## Khoảng cách tới player để bắt đầu ra đòn (m)
@export var attack_range: float = 1.6
## Tầm hộp đòn đánh tính từ tâm quái (m)
@export var hitbox_reach: float = 1.5
## Chờ tối thiểu giữa hai đòn (s): khoảng hở để player phản công
@export var attack_cooldown: float = 1.2

@export_group("Patrol")
## Đi lang thang quanh chỗ xuất phát trong bán kính này (m); 0 = đứng yên canh
@export var patrol_radius: float = 4.0
@export var patrol_wait_min: float = 1.0
@export var patrol_wait_max: float = 2.5
## Tốc độ đi tuần so với tốc độ tối đa
@export_range(0.1, 1.0) var patrol_speed_scale: float = 0.45

@export_group("Hit Reaction")
## Trúng đòn thì bị khựng, ngắt đòn đang ra; tắt cho quái nặng / có giáp
@export var stagger_on_hit: bool = true
## Đang lấy đà / ra đòn thì trúng đòn không khựng (kiểu Death's Door), pha hồi đòn vẫn khựng để player phản công.
## Tắt thì đòn nào cũng ngắt chiêu như cũ
@export var attack_armor: bool = true
## Hệ số lực đẩy khi trúng đòn mà không khựng (quái có giáp, hoặc đang vung đòn có giáp)
@export_range(0.0, 1.0, 0.05) var armored_knockback_scale: float = 0.3
@export var stun_time: float = 0.35
## Độ hãm lực đẩy lùi (m/s mỗi giây)
@export var knockback_friction: float = 25.0

@export_group("Wind")
## Hệ số chịu gió: > 1 bay xa (quái nhẹ), 0 = gió không đẩy được (quái nặng)
@export var wind_multiplier: float = 1.0
## Bị cú thổi (kỹ năng gió) trúng thì mất kiểm soát tới khi hết lực đẩy, không tự đi ngược gió
@export var stagger_on_wind: bool = true

@export_group("Ice")
## Bị kỹ năng băng (Băng Giá) đóng băng được không; tắt cho quái lớn / boss chỉ nhận sát thương
@export var freezable: bool = true
## Hệ số thời gian đóng băng: 0.5 = tan nhanh gấp đôi, 0 = không bao giờ bị đóng băng
@export_range(0.0, 4.0, 0.05) var freeze_multiplier: float = 1.0

@export_group("Death")
## Thời gian xác nằm lại trước khi biến mất (s)
@export var corpse_time: float = 1.2
