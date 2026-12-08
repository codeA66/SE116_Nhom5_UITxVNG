class_name IceTrialAltar
extends Node3D
## Tượng băng giữa đảo thử thách. Tương tác lần đầu: bắt đầu trận triệu hồi (SummonTrialEncounter).
## Đang đánh: không tương tác được. Thắng trận: tinh thể sáng lên, tương tác lần nữa để nhận kỹ năng (ability).
## Nhận xong thì tắt hẳn. Trạng thái đọc từ cờ (trận thắng = trial.persistent_id, đã nhận = persistent_id), nghe signal
## started / cleared của trận, không kiểm tra mỗi frame. Đổi kỹ năng / trận chỉ cần gán lại trong Inspector.

signal granted(ability: AbilityData)

const Acquisition = preload("res://components/feedback/loot_beam/ability_acquire/ability_acquire_vfx.gd")

## Kỹ năng trao khi thắng thử thách
@export var ability: AbilityData
## Trận tượng điều khiển
@export var trial: SummonTrialEncounter
## Cờ lưu khi đã nhận kỹ năng (ví dụ "zone_3_ice.t1.room_08_ice_altar")
@export var persistent_id: StringName

@export_group("Prompt")
@export var start_prompt: String = "THỬ THÁCH"
@export var claim_prompt: String = "NHẬN KỸ NĂNG"

@export_group("Look")
## Tinh thể lúc chờ / đang đánh / thắng chờ nhận / đã nhận
@export var idle_material: Material
@export var active_material: Material
@export var ready_material: Material
@export var done_material: Material
## Độ sáng đèn tương ứng 4 trạng thái trên
@export var light_energy: Vector4 = Vector4(0.4, 1.2, 2.2, 0.15)

var _granted: bool = false
## Đang diễn màn nhận kỹ năng (khoá tương tác tới khi xong / huỷ)
var _presenting: bool = false
var _receiver: Node3D

@onready var _interactable: InteractableComponent = $InteractableComponent
@onready var _crystal: MeshInstance3D = $Crystal
@onready var _glow: OmniLight3D = $Glow
## Màn nhận kỹ năng giống sách kỹ năng; không có node này thì trao ngay
@onready var _acquisition: Acquisition = get_node_or_null(^"AbilityAcquireVfx") as Acquisition


func _ready() -> void:
	if ability == null or trial == null:
		# Không dừng game vì một tượng cấu hình sai: báo lỗi và tắt tương tác
		push_error("%s chưa gán ability / trial, tượng bị tắt" % get_path())
		_interactable.enabled = false
		return
	_granted = GameState.has_flag(persistent_id)
	_interactable.availability_check = _can_use
	_interactable.interacted.connect(_on_interacted)
	trial.started.connect(_refresh)
	trial.cleared.connect(_refresh)
	if _acquisition != null:
		_acquisition.burst_peaked.connect(_commit_grant)
		_acquisition.cancelled.connect(_on_acquisition_cancelled)
		_acquisition.finished.connect(_on_acquisition_finished)
	_refresh()


func _can_use(_interactor: Node3D) -> bool:
	return not _granted and not _presenting and not trial.is_running()


func _on_interacted(interactor: Node3D) -> void:
	if trial.is_won():
		_grant(interactor)
	else:
		trial.begin(interactor)


func _grant(interactor: Node3D) -> void:
	if not interactor.has_method(&"unlock_ability"):
		return
	_receiver = interactor
	if _acquisition != null and _acquisition.play(interactor, ability):
		_presenting = true
		_interactable.enabled = false
		# Trình diễn vừa dừng thế giới: chọn lại mục tiêu tương tác để chữ gợi ý tắt luôn
		var seeker := interactor.get(&"interactor") as InteractorComponent
		if seeker:
			seeker.refresh_focus()
		return
	_commit_grant()


## Trao kỹ năng đúng một lần (đỉnh màn trình diễn, hoặc ngay nếu không có trình diễn)
func _commit_grant() -> void:
	if _granted:
		return
	if is_instance_valid(_receiver):
		_receiver.call(&"unlock_ability", ability)
	else:
		GameState.unlock_ability(ability)
	GameState.set_flag(persistent_id)
	_granted = true
	_refresh()
	granted.emit(ability)


func _on_acquisition_finished() -> void:
	_presenting = false
	_refresh()


## Huỷ trước đỉnh thì chưa trao: mở lại tương tác để nhận lại
func _on_acquisition_cancelled(_committed: bool) -> void:
	_presenting = false
	_refresh()


func _refresh() -> void:
	var state := 0
	if _granted:
		state = 3
	elif trial.is_won():
		state = 2
	elif trial.is_running():
		state = 1
	var materials: Array[Material] = [idle_material, active_material, ready_material, done_material]
	if materials[state]:
		_crystal.material_override = materials[state]
	_glow.light_energy = light_energy[state]
	_interactable.prompt_text = claim_prompt if state == 2 else start_prompt
	_interactable.enabled = state != 3 and not _presenting
