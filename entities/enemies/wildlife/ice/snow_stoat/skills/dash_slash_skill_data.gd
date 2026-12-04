class_name DashSlashSkillData
extends EnemySkillData
## Đòn lao chém một nhịp trên một clip in-place (animation). Các mốc tính từ đầu clip và cũng là marker của clip:
## windup_end = DashStart, active_start = HitStart, active_end = HitEnd, duration = RecoveryEnd.
## Engine điều khiển quãng lao; chém hụt thì nối follow_up (để trống = không nối).

@export_group("Windup")
## Bám hướng theo player tới mốc này (s); sau đó khoá hướng, đường báo sáng lên để player né. Kẹp trong [0, windup_end]
@export var track_time: float = 0.25

@export_group("Dash")
## Thời gian lao (s): tốc độ = quãng đã chốt / dash_time, nên xa hay gần đều lao cùng nhịp
@export var dash_time: float = 0.12
## Quãng lao tối đa (m)
@export var dash_max_distance: float = 6.0
## Dừng lao khi cách player chừng này (m)
@export var stop_distance: float = 1.2
## Dò sàn phía trước (m): hết sàn thì dừng, không lao khỏi mép
@export var ledge_probe_ahead: float = 0.6
@export var ledge_probe_depth: float = 1.5
## Lớp được coi là sàn: world (1) + player_blocker (256)
@export_flags_3d_physics var ground_mask: int = 257

@export_group("Follow Up")
## Đòn nối khi chém hụt; state của nó phải có trong StateMachine
@export var follow_up: ProjectileSkillData
