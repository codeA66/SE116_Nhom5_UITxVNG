class_name UpgradeCard
extends Button
## Một thẻ nâng cấp. Rê chuột hoặc chuyển tới bằng phím thì thẻ nhô lên.

@export var raise_scale: float = 1.05
@export var raise_time: float = 0.12
@export var rest_color: Color = Color(0.8, 0.8, 0.8)

var _tween: Tween

@onready var _icon: TextureRect = %Icon
@onready var _title: Label = %Title
@onready var _description: Label = %Description


func _ready() -> void:
	modulate = rest_color
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_raise.bind(true))
	focus_exited.connect(_raise.bind(false))


func show_upgrade(upgrade: ArenaUpgrade) -> void:
	_icon.texture = upgrade.icon
	_title.text = upgrade.title
	_title.add_theme_color_override(&"font_color", upgrade.tint)
	_description.text = upgrade.description


func _raise(on: bool) -> void:
	if _tween:
		_tween.kill()
	pivot_offset = size * 0.5
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE * (raise_scale if on else 1.0), raise_time)
	_tween.tween_property(self, ^"modulate", Color.WHITE if on else rest_color, raise_time)
