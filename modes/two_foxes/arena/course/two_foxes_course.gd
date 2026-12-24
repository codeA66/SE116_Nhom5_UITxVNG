class_name TwoFoxesCourse
extends Node3D
## Điều phối cả màn: phòng hiện tại, cả hai rơi thì về đầu phòng, tới đích thì tổng kết.
## Luật từng phòng nằm trong các món của phòng, không nằm ở đây.

## Hai cáo vừa vào hoặc vừa làm lại một phòng: món đồ của phòng khác nghe để ngủ
signal section_changed(section: CourseSection)
## Ba mốc của cả màn, để phần online báo sang máy kia
signal team_fell
signal section_restarted(index: int)
signal finished
## Hai người vừa đổi cáo cho nhau: fox.input đã là của người mới
signal controls_swapped

@export var foxes: Array[TwoFox] = []
@export var link: RopeLink
@export var camera: SharedCamera
@export var hud: TwoFoxesHud
@export var sections: Array[CourseSection] = []
@export var finish: CourseTrigger
## Từ lúc cả hai rơi tới lúc đứng lại ở đầu phòng: ngắn để thua cũng vui
@export var respawn_delay: float = 0.75

var stats: CourseStats
## Tắt ở máy của người vào phòng: qua phòng, hồi sinh và về đích chờ lệnh của chủ phòng
var decides_progress: bool = true
## Nhịp chung cho đồ chuyển động đều (búa...). Chơi online thì hai máy chỉnh về cùng một số
var clock: float = 0.0

var _current: int = 0
var _respawning: bool = false
var _finished: bool = false


func _ready() -> void:
	stats = CourseStats.new(foxes)
	for i in foxes.size():
		var fox := foxes[i]
		fox.plunged.connect(_on_plunged)
		fox.hang_started.connect(_on_hang.bind(fox))
		fox.climbed_up.connect(_on_climbed.bind(fox))
		fox.wind_blast.pushed.connect(_on_gust_pushed.bind(fox))
	for section: CourseSection in sections:
		section.entered.connect(_on_section_entered)
		_register(section)
	finish.solved.connect(_on_finished)
	hud.bind(foxes, link)
	hud.show_section(sections[0], 1, sections.size())
	section_changed.emit(sections[0])


func _process(delta: float) -> void:
	if _finished:
		return
	stats.elapsed += delta
	hud.set_progress(stats.elapsed, stats.team_falls)


func _physics_process(delta: float) -> void:
	clock += delta


## Đưa cả hai về đầu một phòng (hồi sinh, thử nhanh một phòng)
func go_to_section(index: int) -> void:
	_current = clampi(index, 0, sections.size() - 1)
	var section := sections[_current]
	section.reset_section()
	var spawns: Array[Marker3D] = [section.spawn_a, section.spawn_b]
	for i in foxes.size():
		foxes[i].respawn(spawns[i].global_position, Vector3.FORWARD)
	link.reset()
	camera.snap()
	hud.show_section(section, _current + 1, sections.size())
	section_changed.emit(section)
	section_restarted.emit(_current)


func get_section() -> CourseSection:
	return sections[_current]


## Bước vào phòng index mà không đưa hai cáo đi đâu
func enter_section(index: int) -> void:
	if index <= _current:
		return
	_current = index
	hud.show_section(sections[index], index + 1, sections.size())
	section_changed.emit(sections[index])


## "3/6  Đảo đu"
func get_place_text() -> String:
	return "%d/%d  %s" % [_current + 1, sections.size(), tr(sections[_current].title)]


func is_finished() -> bool:
	return _finished


func show_team_fall() -> void:
	stats.team_falls += 1
	hud.show_fall()
	team_fell.emit()


func finish_course() -> void:
	if _finished:
		return
	_finished = true
	for fox: TwoFox in foxes:
		fox.set_controls_enabled(false)
	hud.show_results(stats, foxes)
	finished.emit()


func _register(section: CourseSection) -> void:
	for node: Node in section.find_children("*", "Node3D", true, false):
		if node is RopeTarget:
			link.add_target(node as RopeTarget)
		elif node is RopePost:
			link.add_post(node as RopePost)
		elif node is TrooperPack:
			(node as TrooperPack).setup(foxes)
		elif node is SwingGuide:
			(node as SwingGuide).setup(foxes, link)
		elif node is CoursePiece:
			(node as CoursePiece).setup_course(self)


func _on_section_entered(section: CourseSection) -> void:
	if decides_progress:
		enter_section(sections.find(section))


func _on_plunged() -> void:
	if _respawning or _finished or not decides_progress:
		return
	_respawning = true
	show_team_fall()
	await get_tree().create_timer(respawn_delay).timeout
	_respawning = false
	go_to_section(_current)


func _on_hang(fox: TwoFox) -> void:
	stats.add(stats.hangs, fox)


func _on_climbed(fox: TwoFox) -> void:
	stats.add(stats.rescues, link.get_partner(fox))


func _on_gust_pushed(receiver: WindReceiverComponent, blower: TwoFox) -> void:
	if receiver.owner is TwoFox:
		stats.add(stats.friendly_gusts, blower)


func _on_finished() -> void:
	if decides_progress:
		finish_course()
