@warning_ignore("missing_tool")
extends KeyPickup
## Chuông xuất hiện khi thắng trận, kể cả khi quay lại nhặt sau.
## Có cột sáng + đèn ấm để nhìn thấy từ xa ở góc camera 38 m; lúc vừa thắng trận thì bật lên cho người chơi chú ý.

@export var encounter: Encounter

@export_group("Nổi bật")
@export var beam_color: Color = Color("ffd447")
## Đèn ấm rọi quanh chuông (ngoài đèn nhỏ của cột sáng)
@export_range(0.0, 8.0, 0.1) var glow_energy: float = 1.6
@export_range(0.5, 12.0, 0.1) var glow_range: float = 4.0
@export var glow_height: float = 0.8
## Thời gian chuông bật từ 0 lên kích thước thật lúc xuất hiện
@export_range(0.05, 2.0, 0.05) var pop_time: float = 0.4


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or is_queued_for_deletion():
		return
	visible = GameState.has_flag(encounter.persistent_id)
	_interactable.enabled = visible
	encounter.cleared.connect(_reveal, CONNECT_ONE_SHOT)


func _build_visual(visual_root: Node3D) -> void:
	super(visual_root)
	LootItemBeam.attach_to(self, beam_color).show()
	var glow := OmniLight3D.new()
	glow.name = "BellGlow"
	glow.light_color = beam_color
	glow.light_energy = glow_energy
	glow.omni_range = glow_range
	glow.shadow_enabled = false
	glow.position.y = glow_height
	add_child(glow)


func _reveal() -> void:
	show()
	_interactable.enabled = true
	_visual.scale = Vector3.ONE * 0.01
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_visual, "scale", Vector3.ONE, pop_time)
