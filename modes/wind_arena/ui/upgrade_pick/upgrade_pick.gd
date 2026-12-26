class_name UpgradePick
extends Control
## Bảng chọn nâng cấp giữa hai đợt. Chỉ hiện và báo thẻ nào được bấm, luật chọn nằm ở UpgradeDraft.

signal chosen(index: int)

@export var card_scene: PackedScene
## Đang bấm chuột chém mà bảng hiện ra thì thẻ bị bấm luôn: chờ một nhịp mới nhận
@export var lock_time: float = 0.6
@export var fade_time: float = 0.18

var _cards: Array[UpgradeCard] = []
var _lock: Tween

@onready var _title: Label = %PickTitle
@onready var _time: Label = %PickTime
@onready var _row: HBoxContainer = %Cards


func _ready() -> void:
	visible = false


func show_offers(fox: ArenaFox, offers: Array[ArenaUpgrade]) -> void:
	while _cards.size() < offers.size():
		var card := card_scene.instantiate() as UpgradeCard
		card.pressed.connect(chosen.emit.bind(_cards.size()))
		_row.add_child(card)
		_cards.append(card)
	for i in _cards.size():
		_cards[i].visible = i < offers.size()
		_cards[i].disabled = true
		if i < offers.size():
			_cards[i].show_upgrade(offers[i])
	_title.text = "Chọn một nâng cấp"
	_title.add_theme_color_override(&"font_color", fox.accent)
	_row.visible = true
	_appear()
	if _lock:
		_lock.kill()
	_lock = create_tween()
	_lock.tween_interval(lock_time)
	_lock.tween_callback(_unlock)


## Mình chọn xong rồi: thu bảng lại, chỉ còn dòng chữ nhỏ để thấy sân
func show_waiting(_friends: Array[ArenaFox]) -> void:
	_title.text = "Chờ các bạn chọn..."
	_title.remove_theme_color_override(&"font_color")
	_row.visible = false
	_appear()


func show_time(seconds: float) -> void:
	var text := tr("%d giây") % ceili(seconds)
	if _time.text != text:
		_time.text = text


func close() -> void:
	visible = false


func _unlock() -> void:
	for card: UpgradeCard in _cards:
		card.disabled = false
	if is_visible_in_tree() and _row.visible:
		_cards[0].grab_focus()


func _appear() -> void:
	if visible:
		return
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, fade_time)
