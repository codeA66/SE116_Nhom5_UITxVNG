class_name Latecomers
extends Node3D
## "Những người không kịp về": mạch cảm xúc của tầng 3, nằm ngoài các phòng để không ngủ theo phòng. Node này chỉ nối các đoạn
## (sảnh, Khỉ Vương ghé sảnh, trận Khỉ Vương, đường về) vào khu và chuyển những linh hồn từ đoạn này sang đoạn sau. Năm người kẹt lại trong
## vườn, mỗi người một nghề; người thứ sáu đội nón cầm đèn là người làm vườn, chủ cũ của bầy khỉ. Không bắt buộc cho đường chính:
## gỡ node này đi thì tầng 3 vẫn chơi được y như cũ.

@export var offerings: Array[OfferingBanana] = []
@export var ritual: GardenOfferingRitual
@export var king: GardenKingEncounter
## WindSoulSequence: phát portal_opened khi cổng cuối mở
@export var final_portal: Node3D

@export_group("Đèn tắt khi Khỉ Vương ghé")
@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
## Node chứa các cột đèn của sảnh
@export var hall_lamps: Node3D

@export_group("Tiến trình")
@export var offerings_flag: StringName = &"level_1.tier3_offerings_completed"
@export var portal_flag: StringName = &"level_1.t3.wind_final_portal_open"

@onready var hall: HallGathering = $Hall
@onready var visit: KingVisit = $KingVisit
@onready var wind: SoulWind = $Wind
@onready var farewell: SoulsFarewell = $Farewell


func _ready() -> void:
	if ritual == null or king == null or final_portal == null:
		push_error("%s chưa gán đủ ritual, king, final_portal" % get_path())
		return
	var won: bool = GameState.has_flag(king.encounter_flag)
	var opened: bool = GameState.has_flag(portal_flag)
	farewell.begin(king, won, opened, final_portal.call(&"get_portal_position"))
	if not opened:
		final_portal.connect(&"portal_opened", farewell.open_way)
	if won:
		hall.keep_gifts()
		return
	hall.begin(offerings, ritual, GameState.has_flag(offerings_flag))
	king.approached.connect(hall.dismiss.unbind(1))
	visit.blackout.begin(sun, world_environment, hall_lamps)
	visit.begin(ritual.pedestals, hall)
	king.approached.connect(visit.call_off.unbind(1))
	wind.begin(king)
