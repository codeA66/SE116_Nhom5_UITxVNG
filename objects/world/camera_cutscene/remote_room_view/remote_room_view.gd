class_name RemoteRoomView
extends Node3D
## Phòng thuộc scene khác (tier khác của cùng map) mà cắt cảnh cần quay: không nằm sẵn trong khu nên khu tải nhanh;
## request() bắt đầu tải ngầm, acquire() dựng phòng tại đúng vị trí của node này (đặt bằng toạ độ cũ của phòng),
## release() gỡ đi và trả bộ nhớ. Phòng chỉ để nhìn nên bị tắt xử lý (không chạy trận, không bắt va chạm).
## Đã request() trước khi khu biên dịch shader (ShaderWarmup) thì vật liệu của phòng được biên dịch luôn lúc màn còn tối.

@export_file("*.tscn", "*.scn") var room_path: String

var room: Node3D

## Cắt cảnh đã báo cần phòng này
var _wanted: bool = false
## Đang có yêu cầu tải ngầm chưa lấy kết quả
var _loading: bool = false
## Giữ scene đã tải trong lúc còn cần: dựng lại hay warmup không phải tải lần nữa
var _packed: PackedScene


func _ready() -> void:
	add_to_group(ShaderWarmup.SOURCE_GROUP)


func _exit_tree() -> void:
	# Tải ngầm chưa lấy thì phải lấy ra, không thì ResourceLoader giữ kết quả mãi
	_drain()


## Bắt đầu tải ngầm (gọi sớm, trước lúc cần quay). Gọi lại không sao
func request() -> void:
	_wanted = true
	if _packed != null or _loading or room_path.is_empty() or not ResourceLoader.exists(room_path):
		return
	_loading = ResourceLoader.load_threaded_request(room_path, "PackedScene") == OK


## Dựng phòng (chờ tải xong nếu chưa xong). Đường dẫn sai / tải lỗi thì trả null, không treo
func acquire() -> Node3D:
	if is_instance_valid(room):
		return room
	request()
	if _packed == null and _loading:
		var status := ResourceLoader.load_threaded_get_status(room_path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(room_path)
		_drain()
	if _packed == null:
		push_warning("%s: không tải được phòng '%s'" % [get_path(), room_path])
		return null
	room = _packed.instantiate() as Node3D
	if room == null:
		return null
	room.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(room)
	return room


## Gỡ phòng đã dựng và bỏ scene đã tải
func release() -> void:
	if is_instance_valid(room):
		room.queue_free()
	room = null
	_wanted = false
	_drain()
	_packed = null


## ShaderWarmup hỏi: chỉ đưa phòng vào khi cắt cảnh đã báo cần (sắp chạy), không thì khu khỏi tải phòng này.
## Lúc này màn còn tối nên chờ tải xong ngay cũng được
func get_shader_warmup_sources() -> Array:
	if not _wanted:
		return []
	_drain()
	return [_packed] if _packed else []


## Lấy kết quả tải ngầm (chờ nếu chưa xong)
func _drain() -> void:
	if not _loading:
		return
	_loading = false
	var status := ResourceLoader.load_threaded_get_status(room_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_packed = ResourceLoader.load_threaded_get(room_path) as PackedScene
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(room_path)
