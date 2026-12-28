extends DevCheat
## Nhận một loạt tiền để thử nâng cấp. Cộng cho mọi loại tiền trong project (quét file .tres), có loại mới thì tự có.

const CURRENCY_DIR := "res://resources/player/currency/"
## Mua hết mọi nâng cấp hiện tốn 1.320 Ngọc Hồn: một lần bấm là đủ
const AMOUNT := 2000


func _init() -> void:
	title = "Nhận %d Ngọc Hồn" % AMOUNT
	group = "3. Tiến trình"
	kind = Kind.ACTION
	order = 1


func run(_console: DevConsole) -> void:
	for file: String in DirAccess.get_files_at(CURRENCY_DIR):
		# Bản export debug đổi .tres thành .tres.remap
		var path := CURRENCY_DIR + file.trim_suffix(".remap")
		if not path.ends_with(".tres"):
			continue
		var currency := load(path) as CurrencyData
		if currency:
			GameState.add_currency(currency.id, AMOUNT)
