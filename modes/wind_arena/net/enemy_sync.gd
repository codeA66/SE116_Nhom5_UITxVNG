class_name EnemySync
extends Node
## Quái ở các máy: chủ phòng gửi đều vị trí và state, người vào phòng hiện lại.
## Chém trúng thì máy của người chém trừ máu ngay rồi báo các máy khác trừ y như vậy, nên không ai phải chờ mạng.

## DIED: phòng khi quái chết ở máy chủ mà không vì đòn của ai
enum Op { HIT, MESSAGE, DIED }

const HEADER_SIZE := 7
const HIT_SIZE := 11
const NO_STRIKE := 255
## Lớp nối riêng của từng loại quái, xét từ trên xuống; loại không có lớp riêng dùng EnemyLink
const LINKS: Array[GDScript] = [
	preload("res://modes/wind_arena/net/enemies/wisp_link.gd"),
	preload("res://modes/wind_arena/net/enemies/rhino_link.gd"),
]

@export_range(5.0, 60.0) var rate: float = 20.0
@export var turn_rate: float = 16.0

var epoch: int = 0

var _session: NetSession
var _foxes: Array[ArenaFox] = []
var _links: Dictionary[int, EnemyLink] = {}
## Tin tới trước khi quái ra khỏi vòng triệu hồi ở máy này, và người gửi từng tin
var _early: Array[PackedByteArray] = []
var _early_senders: PackedInt32Array = []
## Đang trừ máu theo tin của máy khác: không báo ngược lại
var _is_applying: bool = false
var _newest_id: int = -1


func _ready() -> void:
	# Trước khi quái và cáo tự tính trong khung này
	process_physics_priority = -20
	set_physics_process(false)


func setup(arena: WindArena, session: NetSession) -> void:
	_links.clear()
	_early.clear()
	_early_senders.clear()
	_newest_id = -1
	_session = session
	_foxes.clear()
	for fox: TwoFox in arena.foxes:
		_foxes.append(fox as ArenaFox)
	arena.director.enemy_spawned.connect(_on_enemy_spawned)
	session.listen(NetSession.Kind.ENEMY, _on_snapshot)
	session.listen(NetSession.Kind.ENEMY_EVENT, _on_event)
	set_physics_process(true)


## Màn sắp đóng
func release() -> void:
	set_physics_process(false)
	_links.clear()
	_early.clear()
	_early_senders.clear()
	_foxes.clear()


func _physics_process(delta: float) -> void:
	if _links.is_empty():
		return
	if _session.is_host():
		if _session.is_send_tick(rate):
			_send_snapshot()
		return
	var now := _session.host_time()
	var weight := 1.0 - exp(-turn_rate * delta)
	for link: EnemyLink in _links.values():
		link.advance(now, delta, weight)


func _send_snapshot() -> void:
	var packet := PackedByteArray()
	packet.resize(HEADER_SIZE + _links.size() * EnemyLink.RECORD_SIZE)
	packet[0] = NetSession.Kind.ENEMY
	packet[1] = epoch
	packet.encode_u32(2, roundi(_session.host_time()))
	var count := 0
	for link: EnemyLink in _links.values():
		if link.enemy.state_machine.current_state:
			link.write(packet, HEADER_SIZE + count * EnemyLink.RECORD_SIZE)
			count += 1
	packet[6] = count
	_session.send(packet)


func _on_snapshot(packet: PackedByteArray) -> void:
	if _session.is_host() or packet.size() < HEADER_SIZE or packet[1] != epoch:
		return
	if packet.size() < HEADER_SIZE + packet[6] * EnemyLink.RECORD_SIZE:
		return
	var time := float(packet.decode_u32(2))
	var now := _session.host_time()
	for i in packet[6]:
		var head := HEADER_SIZE + i * EnemyLink.RECORD_SIZE
		if packet[head] in _links:
			_links[packet[head]].read(packet, head, time, now, _session.ping_ms)


## Gói sự kiện: [kind, epoch, op, id, ...]
func _on_event(packet: PackedByteArray) -> void:
	if packet.size() < 4 or packet[1] != epoch:
		return
	if packet[3] not in _links:
		# Con đã chết ở máy này thì thôi, chỉ giữ tin của con chưa ra
		if packet[3] > _newest_id:
			_early.append(packet)
			_early_senders.append(_session.sender)
		return
	_apply_event(packet, _session.sender)


func _apply_event(packet: PackedByteArray, sender: int) -> void:
	var link := _links[packet[3]]
	if packet[2] == Op.MESSAGE:
		link.receive(packet.slice(4))
	elif packet[2] == Op.DIED:
		link.enemy.health.take_damage(link.enemy.health.current_health)
	elif packet[2] == Op.HIT and packet.size() == HIT_SIZE and sender < _foxes.size():
		var other := _foxes[sender]
		var info := DamageInfo.new(packet.decode_u16(4), DamageInfo.Type.PHYSICAL,
				Vector3(packet.decode_half(6), 0.0, packet.decode_half(8)), other)
		if packet[10] < other.tuning.strikes.size():
			info.attack = other.tuning.strikes[packet[10]]
		info.ignores_invincibility = true
		_is_applying = true
		link.take_remote_hit(info)
		_is_applying = false


func _on_enemy_spawned(id: int, enemy: Enemy) -> void:
	var link := _make_link(enemy)
	link.setup(id, enemy, _foxes, _session.is_host())
	if link.has_method(&"bind_session"):
		link.call(&"bind_session", _session)
	link.message_ready.connect(_send_message.bind(id))
	_links[id] = link
	_newest_id = maxi(_newest_id, id)
	enemy.hurtbox.hurt.connect(_on_enemy_hurt.bind(link))
	enemy.died.connect(_on_enemy_died.bind(id), CONNECT_ONE_SHOT)
	_apply_early(id)


func _apply_early(id: int) -> void:
	var i := 0
	while i < _early.size():
		if _early[i][3] != id:
			i += 1
			continue
		var packet := _early[i]
		var sender := _early_senders[i]
		_early.remove_at(i)
		_early_senders.remove_at(i)
		# Tin trước có thể đã làm nó chết, các tin sau bỏ qua
		if id in _links:
			_apply_event(packet, sender)


func _make_link(enemy: Enemy) -> EnemyLink:
	for script: GDScript in LINKS:
		if script.call(&"fits", enemy):
			return script.new() as EnemyLink
	return EnemyLink.new()


func _on_enemy_hurt(info: DamageInfo, _damage_taken: int, link: EnemyLink) -> void:
	var fox := info.source as ArenaFox
	if _is_applying or fox == null or not fox.is_local:
		return
	link.note_own_hit(_session.host_time())
	var strike := fox.tuning.strikes.find(info.attack)
	var packet := PackedByteArray([NetSession.Kind.ENEMY_EVENT, epoch, Op.HIT, link.id])
	packet.resize(HIT_SIZE)
	packet.encode_u16(4, clampi(info.amount, 0, 0xffff))
	packet.encode_half(6, info.knockback.x)
	packet.encode_half(8, info.knockback.z)
	packet[10] = NO_STRIKE if strike < 0 else strike
	_session.send(packet)


func _send_message(payload: PackedByteArray, id: int) -> void:
	var packet := PackedByteArray([NetSession.Kind.ENEMY_EVENT, epoch, Op.MESSAGE, id])
	packet.append_array(payload)
	_session.send(packet)


func _on_enemy_died(_enemy: Enemy, id: int) -> void:
	_links.erase(id)
	if _session.is_host():
		_session.send(PackedByteArray([NetSession.Kind.ENEMY_EVENT, epoch, Op.DIED, id]))
