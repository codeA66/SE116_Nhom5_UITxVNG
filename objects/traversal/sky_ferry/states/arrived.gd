extends SkyFerryState
## Đã tới bến mới: đậu lại, nhấp nhô. Chưa có chuyến về.


func enter(previous: StringName) -> void:
	ferry.speed = 0.0
	# Là state đầu (khu nạp khi thuyền đã tới bến): tự đặt ở cuối đường bay và hiện ra. Bay tới thì đã ở đó sẵn,
	# đặt lại sẽ làm mũi thuyền giật về hướng thẳng
	if previous.is_empty():
		ferry.follow(ferry.travel_route, ferry.travel_route.curve.get_baked_length())
		ferry.set_present(true)
		ferry.set_berth_open(false)
	ferry.notify_arrived()


func physics_update(delta: float) -> void:
	ferry.hover(delta)
