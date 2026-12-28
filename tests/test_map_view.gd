extends TestCase

const MIDDLE : Vector2 = Vector2(200, 200)

var _map : MapView


func _open_map() -> void:
	_map = MapView.new()
	_map.size = MIDDLE * 2.0
	add_child(_map)
	_map.show_view(WorldView.for_lord(make_world(["Ada"]), 0))


func _press(button : MouseButton, spot : Vector2) -> void:
	var event : InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.position = spot
	event.pressed = true
	_map._gui_input(event)


func _drag(by : Vector2, mask : int) -> void:
	var event : InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = by
	event.button_mask = mask
	_map._gui_input(event)


func test_wheel_zooms_on_what_is_under_the_mouse() -> void:
	_open_map()
	var spot : Vector2 = Vector2(100, 60) #inside region 1
	check_equal(_map._region_at(spot), 1, "region before")
	for i in 5:
		_press(MOUSE_BUTTON_WHEEL_UP, spot)
	check(_map._region_side() > 150.0, "zoomed in")
	check_equal(_map._region_at(spot), 1, "region after")
	for i in 9:
		_press(MOUSE_BUTTON_WHEEL_DOWN, spot)
	check_equal(_map._region_rect(0).position, Vector2.ZERO, "zoomed out, the whole map is back in place")


func test_holding_the_wheel_pans() -> void:
	_open_map()
	for i in 5:
		_press(MOUSE_BUTTON_WHEEL_UP, MIDDLE)
	var before : Vector2 = _map._region_rect(0).position
	_drag(Vector2(30, -20), 0)
	check_equal(_map._region_rect(0).position, before, "moving without the button")
	_drag(Vector2(30, -20), MOUSE_BUTTON_MASK_MIDDLE)
	check((_map._region_rect(0).position - before).distance_to(Vector2(30, -20)) < 0.01, "dragged")
	_drag(Vector2(9999, 0), MOUSE_BUTTON_MASK_MIDDLE)
	check_near(_map._region_rect(0).position.x, 0.0, "stops at the edge", 0.01)
	var clicked : Array = []
	_map.region_selected.connect(func(region : int) -> void: clicked.append(region))
	_press(MOUSE_BUTTON_LEFT, Vector2(5, 200))
	check_equal(clicked, [_map._region_at(Vector2(5, 200))], "clicks still find the region")


func test_dragging_paints_every_point_on_the_way() -> void:
	_open_map()
	var painted : Array = []
	_map.point_painted.connect(func(point : int) -> void: painted.append(point))
	_press(MOUSE_BUTTON_LEFT, Vector2(10, 10))
	check_equal(painted, [], "without painting on")
	_map.painting = true
	_press(MOUSE_BUTTON_LEFT, Vector2(10, 10))
	check_equal(painted, [0], "a click")
	painted.clear()
	var event : InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = Vector2(110, 10)
	event.relative = Vector2(100, 0)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	_map._gui_input(event)
	check_equal(painted, [0, 1, 2, 3, 16, 17], "a fast drag into the next region")
