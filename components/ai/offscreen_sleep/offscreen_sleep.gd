class_name OffscreenSleep
extends VisibleOnScreenNotifier3D
## Cho nhân vật (quái...) "ngủ" khi ra khỏi màn hình: dừng state machine, di chuyển, animation và mọi xử lý mỗi tick
## của các node con. Người chơi không thấy nên hình không đổi; vật lý mỗi tick của map giảm theo số quái đang ngủ.
## Chỉ ngủ khi sleeper cho phép (sleeper.can_sleep_offscreen()), ví dụ quái chưa phát hiện player: quái đang đuổi hay
## đang đánh thì luôn chạy dù ở ngoài màn hình. Sleeper phát signal SLEEP_BLOCKERS_CHANGED khi điều kiện đó đổi.
## Va chạm, vùng cảm biến, hurtbox vẫn hoạt động lúc ngủ: phát hiện player hay bị bắn trúng thì tự thức dậy.
## Sleeper cần có: can_sleep_offscreen() -> bool, set_offscreen_asleep(asleep: bool) (tự dừng phần xử lý của chính nó).
## Hiệu năng: chỉ chạy khi vào/ra màn hình hoặc điều kiện đổi, không có _process.

const SLEEP_BLOCKERS_CHANGED := &"offscreen_sleep_blockers_changed"

## Node được cho ngủ; trống = node cha
@export var sleeper: Node
## Tự đặt vùng nhận biết theo khung hình của sleeper (mesh, particle...) lúc vào cây. Tắt = dùng aabb đặt tay
@export var fit_to_visuals: bool = true
## Nới vùng nhận biết thêm chừng này mét mỗi phía: bóng đổ và tay chân vung ra ngoài khung vẫn được tính là đang thấy,
## và quái thức dậy trước khi lọt vào màn hình
@export_range(0.0, 20.0, 0.1, "suffix:m") var margin: float = 3.0
## Số frame chờ sau khi vào cây rồi mới xét lần đầu (trạng thái trên màn hình chỉ có sau khi đã vẽ)
@export_range(1, 10) var settle_frames: int = 2

var asleep: bool = false

var _paused_physics: Array[Node] = []
var _paused_process: Array[Node] = []
var _paused_mixers: Array[AnimationMixer] = []


func _ready() -> void:
	if sleeper == null:
		sleeper = get_parent()
	if not sleeper.has_method(&"can_sleep_offscreen") or not sleeper.has_method(&"set_offscreen_asleep"):
		push_warning("%s: sleeper thiếu can_sleep_offscreen / set_offscreen_asleep, không bao giờ ngủ" % get_path())
		return
	if fit_to_visuals:
		_fit_to_visuals()
	screen_entered.connect(_refresh)
	screen_exited.connect(_refresh)
	if sleeper.has_signal(SLEEP_BLOCKERS_CHANGED):
		sleeper.connect(SLEEP_BLOCKERS_CHANGED, _refresh)
	# Bị gỡ rồi gắn lại vào cây (FlagReveal...) thì _ready không chạy lại: xét lại sau khi vào cây
	tree_entered.connect(_refresh_after_settle)
	_refresh_after_settle()


func _exit_tree() -> void:
	# Bị gỡ khỏi sleeper (đổi chỗ, xoá component) thì trả lại xử lý đã dừng
	if asleep:
		_set_asleep(false)


## Trạng thái trên màn hình chỉ đúng sau khi đã vẽ vài frame. Giữ tham chiếu tree: node có thể bị gỡ trong lúc chờ
func _refresh_after_settle() -> void:
	var tree := get_tree()
	for i in settle_frames:
		await tree.process_frame
	if is_inside_tree():
		_refresh()


func _refresh() -> void:
	if not is_instance_valid(sleeper):
		return
	_set_asleep(not is_on_screen() and bool(sleeper.call(&"can_sleep_offscreen")))


func _set_asleep(value: bool) -> void:
	if value == asleep:
		return
	asleep = value
	if asleep:
		_pause_children()
	else:
		_resume_children()
	sleeper.call(&"set_offscreen_asleep", asleep)


## Dừng mọi node con đang xử lý và ghi lại đúng những node đã dừng, để lúc thức chỉ bật lại chúng.
## Bỏ qua chính sleeper: nó tự dừng trong set_offscreen_asleep (có node tự bật / tắt xử lý của mình, ví dụ quái ngủ chờ trận)
func _pause_children() -> void:
	for node: Node in sleeper.find_children("*", "", true, false):
		if node == self:
			continue
		if node is AnimationMixer and (node as AnimationMixer).active:
			(node as AnimationMixer).active = false
			_paused_mixers.append(node as AnimationMixer)
		if node.is_physics_processing():
			node.set_physics_process(false)
			_paused_physics.append(node)
		if node.is_processing():
			node.set_process(false)
			_paused_process.append(node)


func _resume_children() -> void:
	for mixer in _paused_mixers:
		if is_instance_valid(mixer):
			mixer.active = true
	for node in _paused_physics:
		if is_instance_valid(node):
			node.set_physics_process(true)
	for node in _paused_process:
		if is_instance_valid(node):
			node.set_process(true)
	_paused_mixers.clear()
	_paused_physics.clear()
	_paused_process.clear()


## Vùng nhận biết = khung bao mọi hình của sleeper (đo một lần lúc vào cây) + margin
func _fit_to_visuals() -> void:
	var world_to_local := global_transform.affine_inverse()
	var box := AABB()
	var has_box := false
	for node: Node in sleeper.find_children("*", "VisualInstance3D", true, false):
		# Hình tách khỏi cha (top_level: bóng chân, dấu dịch chuyển...) có thể nằm ở bất kỳ đâu: tính vào sẽ phình vùng
		# ra cả map và quái không bao giờ ngủ. Phải xét cả node cha vì con của node top_level cũng bị tách theo
		if node == self or _is_detached(node as Node3D):
			continue
		var visual := node as VisualInstance3D
		var local_box: AABB = world_to_local * visual.global_transform * visual.get_aabb()
		box = local_box if not has_box else box.merge(local_box)
		has_box = true
	if has_box:
		aabb = box.grow(margin)


## Node hoặc một node cha (dưới sleeper) đặt top_level: vị trí không còn đi theo sleeper
func _is_detached(node: Node3D) -> bool:
	var current: Node = node
	while current != null and current != sleeper:
		if current is Node3D and (current as Node3D).top_level:
			return true
		current = current.get_parent()
	return false
