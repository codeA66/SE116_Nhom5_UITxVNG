class_name CourseStats
extends RefCounted
## Sổ ghi tội: ai rớt, ai cứu, ai thổi bay bạn. Màn kết đọc để trao danh hiệu.

## Vừa ghi một lần cho con cáo của máy này
signal tallied(award: String, fox: TwoFox)

var elapsed: float = 0.0
var team_falls: int = 0
var hangs: Dictionary[TwoFox, int] = {}
var rescues: Dictionary[TwoFox, int] = {}
var friendly_gusts: Dictionary[TwoFox, int] = {}
## Danh hiệu do món đồ trong phòng tự đặt tên (chữ gốc, lúc hiện mới dịch) -> sổ đếm của từng con
var tallies: Dictionary[String, Dictionary] = {}

var _foxes: Array[TwoFox] = []


func _init(foxes: Array[TwoFox]) -> void:
	_foxes = foxes
	for fox: TwoFox in foxes:
		hangs[fox] = 0
		rescues[fox] = 0
		friendly_gusts[fox] = 0


func add(book: Dictionary[TwoFox, int], fox: TwoFox) -> void:
	book[fox] += 1


## Ghi thêm một lần cho danh hiệu award. Cáo của máy khác thì máy đó ghi rồi báo sang
func tally(award: String, fox: TwoFox) -> void:
	if not fox.is_local:
		return
	record(award, fox)
	tallied.emit(award, fox)


## Danh hiệu mới thì tự mở sổ
func record(award: String, fox: TwoFox) -> void:
	if not tallies.has(award):
		var book: Dictionary[TwoFox, int] = {}
		for each: TwoFox in _foxes:
			book[each] = 0
		tallies[award] = book
	tallies[award][fox] += 1


## Con đứng đầu sổ; bằng nhau hoặc chưa ai có thì null
func leader(book: Dictionary[TwoFox, int]) -> TwoFox:
	var best: TwoFox = null
	var tied := false
	for fox: TwoFox in book:
		if best == null or book[fox] > book[best]:
			best = fox
			tied = false
		elif book[fox] == book[best]:
			tied = true
	return null if best == null or tied or book[best] == 0 else best
