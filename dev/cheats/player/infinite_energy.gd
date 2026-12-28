extends DevCheat
## Vô hạn năng lượng: tiêu bao nhiêu được đổ đầy lại ngay. Kỹ năng vẫn trừ năng lượng như thường nên luật "đủ ô mới
## dùng được" và hồi chiêu không đổi.

var _energy: EnergyComponent


func _init() -> void:
	title = "Vô hạn năng lượng"
	group = "1. Player"
	kind = Kind.TOGGLE
	order = 2


func apply(console: DevConsole) -> void:
	remove(console)
	var player := console.find_player()
	if player == null:
		return
	_energy = player.energy
	_energy.energy_changed.connect(_on_energy_changed)
	_refill()


func remove(_console: DevConsole) -> void:
	if is_instance_valid(_energy) and _energy.energy_changed.is_connected(_on_energy_changed):
		_energy.energy_changed.disconnect(_on_energy_changed)
	_energy = null


## Mỗi khu có player mới
func on_zone_ready(console: DevConsole) -> void:
	if enabled:
		apply(console)


## Đổ đầy ở cuối frame: đổ ngay trong lúc tín hiệu đang phát thì HUD nhận số đầy trước, số vừa trừ sau, nên hiện thiếu
func _on_energy_changed(current: int, max_value: int) -> void:
	if current < max_value:
		_refill.call_deferred()


func _refill() -> void:
	if is_instance_valid(_energy):
		_energy.set_current(_energy.get_max())
