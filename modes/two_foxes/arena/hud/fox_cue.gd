class_name FoxCue
extends Label3D
## Phím nhấp nháy trên đầu cáo khi bạn đang treo, rồi thanh báo kéo được bao nhiêu. Chỉ hiện phím, không giải thích:
## màn chơi để người chơi tự khám phá.

const BAR_CELLS := 6

@export var head_offset: Vector3 = Vector3(0.0, 2.5, 0.0)

var fox: TwoFox
var link: RopeLink


func _ready() -> void:
	top_level = true
	visible = false
	set_process(false)


func bind(p_fox: TwoFox, p_link: RopeLink) -> void:
	fox = p_fox
	link = p_link
	modulate = fox.accent
	link.rescue_needed.connect(_on_rescue_needed)


func _process(_delta: float) -> void:
	global_position = fox.get_global_transform_interpolated().origin + head_offset
	var hang := link.get_partner(fox).state() as Node
	if hang == null or not hang.has_method(&"get_progress"):
		visible = false
		set_process(false)
		return
	if fox.is_anchored():
		var filled := roundi(float(hang.call(&"get_progress")) * BAR_CELLS)
		text = "■".repeat(filled) + "□".repeat(BAR_CELLS - filled)
	else:
		text = "[%s]" % fox.input.get_key_label(FoxInput.Command.BRACE)
	# Nhấp nháy theo cỡ chữ để đập vào mắt lúc rối
	scale = Vector3.ONE * (1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.012))


func _on_rescue_needed(rescuer: TwoFox, _hanging: TwoFox) -> void:
	if rescuer != fox:
		return
	visible = true
	set_process(true)
