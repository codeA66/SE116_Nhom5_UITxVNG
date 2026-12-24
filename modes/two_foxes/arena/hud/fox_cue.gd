class_name FoxCue
extends KeyCue
## Phím ghì hiện trên đầu cáo khi bạn đang treo, rồi đổi thành thanh báo kéo được bao nhiêu.

var _link: RopeLink

@onready var _bar: ProgressBar = $Bar


func bind(fox: TwoFox, link: RopeLink) -> void:
	_fox = fox
	_link = link
	_link.rescue_needed.connect(_on_rescue_needed)


func _process(delta: float) -> void:
	var hang := _link.get_partner(_fox).state() as Node
	if hang == null or not hang.has_method(&"get_progress"):
		hide_cue()
		return
	var is_pulling := _fox.is_anchored()
	if is_pulling != _bar.visible:
		_bar.visible = is_pulling
		_key.visible = not is_pulling
		reset_size()
	if is_pulling:
		_bar.value = float(hang.call(&"get_progress"))
	super(delta)


func _on_rescue_needed(rescuer: TwoFox, _hanging: TwoFox) -> void:
	if rescuer == _fox:
		show_for(_fox, FoxInput.Command.BRACE)
