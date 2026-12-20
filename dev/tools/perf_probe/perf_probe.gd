class_name PerfRecorder
extends Node
## Autoload "PerfProbe": đo hiệu năng lúc chơi để tìm chỗ gây lag. Mỗi frame ghi thời gian frame, CPU, vẽ, số lệnh vẽ,
## số node..., rồi xuất CSV + bản tóm tắt vào output_dir. Ba cách dùng:
## - Bản debug (editor, export debug): bấm phím perf_overlay (F3) để bật chữ FPS và bắt đầu ghi, bấm lại để dừng và ghi file.
## - Thêm "-- --perf-probe" khi chạy: ghi từ đầu tới lúc tắt game (dùng được cả bản release).
## - Thêm "-- --perf-bench=<khu>,<khu>": tự vào từng khu, đứng ở từng điểm xuất hiện và ghi, xong thì thoát.
## Bản release không có tham số thì tự huỷ ngay, người chơi không tốn gì.

signal recording_changed(active: bool)

enum Col { TIME, FRAME, PROCESS, PHYSICS, RENDER_CPU, RENDER_GPU, DRAW_CALLS, OBJECTS, PRIMITIVES, NODES, NODES_ADDED, STATIC_MEM, VIDEO_MEM }

const STRIDE: int = 13
# process/physics lấy từ Performance: Godot chỉ cập nhật khoảng 1 lần/giây (đo thấy giá trị đứng yên cả giây),
# nên đây là mức đỉnh gần nhất, không phải thời gian của riêng frame đó. Thời gian frame thật là frame_ms.
const COLUMN_NAMES: PackedStringArray = [
	"t_ms", "frame_ms", "process_peak_ms", "physics_peak_ms", "render_cpu_ms", "render_gpu_ms",
	"draw_calls", "objects", "primitives", "nodes", "nodes_added", "static_mem_mb", "video_mem_mb",
]
const ARG_PROBE := "--perf-probe"
const ARG_BENCH := "--perf-bench="
const DEFAULT_DATA: PerfProbeData = preload("res://dev/tools/perf_probe/perf_probe_default.tres")
# Nạp khi cần để bản release không tạo giao diện thừa
const OVERLAY_PATH := "res://dev/tools/perf_probe/perf_overlay.tscn"
const BENCH_SCRIPT_PATH := "res://dev/tools/perf_probe/perf_benchmark.gd"
const MB: float = 1048576.0

@export var data: PerfProbeData = DEFAULT_DATA

var recording: bool = false

# Bộ đệm cấp sẵn một lần, mỗi frame chỉ ghi số vào, không cấp phát trong lúc đo
var _samples: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _full_warned: bool = false
var _segments: Array[Dictionary] = []
var _open_segment: int = -1
var _events: Array[Dictionary] = []
var _start_usec: int = 0
var _last_usec: int = 0
var _nodes_added: int = 0
var _viewport_rid: RID
var _overlay: PerfOverlay
var _write_on_exit: bool = false
# Số liệu cho chữ trên màn hình, gom theo cửa sổ overlay_refresh_sec
var _window_frames: int = 0
var _window_sum_ms: float = 0.0
var _window_max_ms: float = 0.0
var _window_elapsed: float = 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var bench_zones := _parse_bench_zones(args)
	var wanted := OS.is_debug_build() or args.has(ARG_PROBE) or not bench_zones.is_empty()
	if not wanted:
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Chạy sau mọi node khác trong frame để thời gian frame tính đủ phần việc của frame đó
	process_priority = 1 << 30
	_viewport_rid = get_viewport().get_viewport_rid()
	SceneManager.zone_changed.connect(_on_zone_changed)
	set_process(false)
	if args.has(ARG_PROBE):
		_write_on_exit = true
		start_recording()
	if not bench_zones.is_empty():
		var bench: Node = (load(BENCH_SCRIPT_PATH) as GDScript).new()
		add_child(bench)
		bench.call(&"run", self, bench_zones)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(data.overlay_action):
		return
	get_viewport().set_input_as_handled()
	if recording:
		stop_recording()
		print(write_report("manual"))
	else:
		start_recording()
		begin_segment("manual")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_usec) / 1000.0
	_last_usec = now
	_update_overlay(frame_ms, _delta)
	if _count >= data.max_frames:
		if not _full_warned:
			_full_warned = true
			push_warning("PerfProbe: đầy bộ đệm %d frame, ngừng ghi" % data.max_frames)
		return
	var i := _count * STRIDE
	_samples[i + Col.TIME] = (now - _start_usec) / 1000.0
	_samples[i + Col.FRAME] = frame_ms
	_samples[i + Col.PROCESS] = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_samples[i + Col.PHYSICS] = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_samples[i + Col.RENDER_CPU] = RenderingServer.viewport_get_measured_render_time_cpu(_viewport_rid)
	_samples[i + Col.RENDER_GPU] = RenderingServer.viewport_get_measured_render_time_gpu(_viewport_rid)
	_samples[i + Col.DRAW_CALLS] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_samples[i + Col.OBJECTS] = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	_samples[i + Col.PRIMITIVES] = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_samples[i + Col.NODES] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_samples[i + Col.NODES_ADDED] = _nodes_added
	_samples[i + Col.STATIC_MEM] = Performance.get_monitor(Performance.MEMORY_STATIC) / MB
	_samples[i + Col.VIDEO_MEM] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MB
	_nodes_added = 0
	_count += 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _write_on_exit and recording:
		stop_recording()
		print(write_report("session"))


## Bắt đầu ghi lại từ đầu (xoá số đo cũ trong bộ nhớ)
func start_recording() -> void:
	if recording:
		return
	_samples.resize(data.max_frames * STRIDE)
	_count = 0
	_full_warned = false
	_segments.clear()
	_events.clear()
	_open_segment = -1
	_nodes_added = 0
	_start_usec = Time.get_ticks_usec()
	_last_usec = _start_usec
	RenderingServer.viewport_set_measure_render_time(_viewport_rid, true)
	# Chỉ đếm node mới khi đang ghi, lúc khác không tốn gì
	get_tree().node_added.connect(_on_node_added)
	recording = true
	set_process(true)
	_show_overlay(true)
	recording_changed.emit(true)


func stop_recording() -> void:
	if not recording:
		return
	end_segment()
	recording = false
	set_process(false)
	get_tree().node_added.disconnect(_on_node_added)
	RenderingServer.viewport_set_measure_render_time(_viewport_rid, false)
	_show_overlay(false)
	recording_changed.emit(false)


## Mở một đoạn có tên (vd "hub:start"); bản tóm tắt tính riêng từng đoạn. Đoạn đang mở sẽ được đóng trước
func begin_segment(label: String) -> void:
	end_segment()
	_segments.append({"label": label, "first": _count, "last": _count})
	_open_segment = _segments.size() - 1


func end_segment() -> void:
	if _open_segment < 0:
		return
	_segments[_open_segment]["last"] = _count
	_open_segment = -1


## Ghi một mốc (đổi khu, dịch chuyển...) để đối chiếu với các lần khựng
func mark(text: String) -> void:
	if recording:
		_events.append({"frame": _count, "text": text})


## Ghi CSV + tóm tắt, trả về dòng tóm tắt ngắn kèm đường dẫn file
func write_report(tag: String) -> String:
	var dir := data.output_dir
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var base := "%s/%s_%s" % [dir, stamp, tag]
	_write_csv(base + ".csv")
	var summary := _build_summary()
	var file := FileAccess.open(base + "_summary.txt", FileAccess.WRITE)
	if file:
		file.store_string(summary)
	return "PerfProbe: %d frame → %s\n%s" % [_count, ProjectSettings.globalize_path(base), summary]


func _write_csv(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("PerfProbe: không ghi được %s" % path)
		return
	file.store_line("frame," + ",".join(COLUMN_NAMES) + ",segment,event")
	var segment_of := _segment_index_per_frame()
	var event_of := {}
	for event in _events:
		event_of[event["frame"]] = event["text"]
	for f in _count:
		var row := PackedStringArray([str(f)])
		for c in STRIDE:
			row.append("%.3f" % _samples[f * STRIDE + c])
		var seg: int = segment_of[f]
		row.append(_segments[seg]["label"] if seg >= 0 else "")
		row.append(str(event_of.get(f, "")))
		file.store_line(",".join(row))


func _segment_index_per_frame() -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(_count)
	result.fill(-1)
	for s in _segments.size():
		for f in range(_segments[s]["first"], mini(_segments[s]["last"], _count)):
			result[f] = s
	return result


func _build_summary() -> String:
	var lines := PackedStringArray()
	lines.append("%s | %s | %s | debug=%s" % [
		OS.get_name(), RenderingServer.get_video_adapter_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		OS.is_debug_build()])
	lines.append("Cửa sổ %s, vsync %s, ngưỡng khựng %.1f ms" % [
		DisplayServer.window_get_size(), DisplayServer.window_get_vsync_mode(), data.spike_threshold_ms])
	lines.append("đoạn | frame | FPS TB | 1% low FPS | frame max ms | khựng | process đỉnh ms | physics đỉnh ms | vẽ CPU ms | vẽ GPU ms | draw call | object | primitive | node")
	var ranges: Array[Dictionary] = _segments.duplicate()
	if ranges.is_empty():
		ranges.append({"label": "toàn bộ", "first": 0, "last": _count})
	for seg in ranges:
		lines.append(_summarize_range(seg["label"], seg["first"], mini(seg["last"], _count)))
	lines.append("")
	lines.append("Các lần khựng lớn nhất (frame, ms, node mới trong frame, mốc gần nhất):")
	for spike in _top_spikes(15):
		lines.append("  #%d  %.1f ms  +%d node  %s" % [spike["frame"], spike["ms"], spike["added"], spike["near"]])
	return "\n".join(lines)


func _summarize_range(label: String, first: int, last: int) -> String:
	var n := last - first
	if n <= 0:
		return "%s | 0" % label
	var frames := PackedFloat32Array()
	frames.resize(n)
	var sums := PackedFloat64Array()
	sums.resize(STRIDE)
	var spikes := 0
	var worst := 0.0
	for f in n:
		var base := (first + f) * STRIDE
		var ms := _samples[base + Col.FRAME]
		frames[f] = ms
		worst = maxf(worst, ms)
		if ms > data.spike_threshold_ms:
			spikes += 1
		for c in STRIDE:
			sums[c] += _samples[base + c]
	frames.sort()
	var p99: float = frames[mini(n - 1, int(n * 0.99))]
	var avg_ms := sums[Col.FRAME] / n
	return "%s | %d | %.1f | %.1f | %.1f | %d | %.2f | %.2f | %.2f | %.2f | %.0f | %.0f | %.0f | %.0f" % [
		label, n, 1000.0 / maxf(avg_ms, 0.001), 1000.0 / maxf(p99, 0.001), worst, spikes,
		sums[Col.PROCESS] / n, sums[Col.PHYSICS] / n, sums[Col.RENDER_CPU] / n, sums[Col.RENDER_GPU] / n,
		sums[Col.DRAW_CALLS] / n, sums[Col.OBJECTS] / n, sums[Col.PRIMITIVES] / n, sums[Col.NODES] / n]


func _top_spikes(limit: int) -> Array[Dictionary]:
	var spikes: Array[Dictionary] = []
	for f in _count:
		var ms := _samples[f * STRIDE + Col.FRAME]
		if ms > data.spike_threshold_ms:
			spikes.append({"frame": f, "ms": ms, "added": int(_samples[f * STRIDE + Col.NODES_ADDED]), "near": _nearest_event(f)})
	spikes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ms"] > b["ms"])
	return spikes.slice(0, limit)


func _nearest_event(frame: int) -> String:
	var text := ""
	for event in _events:
		if event["frame"] > frame:
			break
		text = "%s (cách %d frame)" % [event["text"], frame - int(event["frame"])]
	for seg in _segments:
		if frame >= seg["first"] and frame < seg["last"]:
			return "[%s] %s" % [seg["label"], text]
	return text


func _update_overlay(frame_ms: float, delta: float) -> void:
	if _overlay == null:
		return
	_window_frames += 1
	_window_sum_ms += frame_ms
	_window_max_ms = maxf(_window_max_ms, frame_ms)
	_window_elapsed += delta
	if _window_elapsed < data.overlay_refresh_sec:
		return
	var avg := _window_sum_ms / maxi(_window_frames, 1)
	_overlay.show_stats(1000.0 / maxf(avg, 0.001), avg, _window_max_ms,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_measured_render_time_gpu(_viewport_rid), _count)
	_window_frames = 0
	_window_sum_ms = 0.0
	_window_max_ms = 0.0
	_window_elapsed = 0.0


func _show_overlay(visible_now: bool) -> void:
	if visible_now and _overlay == null:
		_overlay = (load(OVERLAY_PATH) as PackedScene).instantiate() as PerfOverlay
		add_child(_overlay)
	elif not visible_now and _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _parse_bench_zones(args: PackedStringArray) -> PackedStringArray:
	for arg in args:
		if arg.begins_with(ARG_BENCH):
			return arg.trim_prefix(ARG_BENCH).split(",", false)
	return PackedStringArray()


func _on_node_added(_node: Node) -> void:
	_nodes_added += 1


func _on_zone_changed(zone_path: String) -> void:
	mark("vào khu " + zone_path.get_file())
