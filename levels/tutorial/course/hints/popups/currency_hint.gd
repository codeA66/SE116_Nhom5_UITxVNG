class_name CurrencyHint
extends Node
## Nhặt được viên tiền đầu tiên trong khu thì mở màn làm nổi ô tiền trên HUD (explainer) và giải thích nó là gì.
## Chỉ nghe signal, xong việc tự ngắt.

@export var currency: CurrencyData
## Bài đã có trong sổ thì không nhắc lại. Explainer tự ghi bài này vào sổ khi hiện
@export var tutorial: TutorialData
@export var explainer: HudExplainer
## Chờ (s) cho số trên HUD đếm xong, màn giải thích dừng game không cắt ngang
@export_range(0.0, 5.0, 0.1) var settle_time: float = 0.8


func _ready() -> void:
	if not GameState.has_tutorial(tutorial.id):
		GameState.currency_changed.connect(_on_currency_changed)


func _on_currency_changed(id: StringName, amount: int) -> void:
	if id != currency.id or amount <= 0:
		return
	GameState.currency_changed.disconnect(_on_currency_changed)
	await get_tree().create_timer(settle_time, false).timeout
	if is_inside_tree():
		explainer.start()
