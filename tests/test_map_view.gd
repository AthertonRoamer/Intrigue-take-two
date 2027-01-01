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


func _select(from : Vector2, to : Vector2) -> void:
	_press(MOUSE_BUTTON_LEFT, from)
	var event : InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = to
	_map._gui_input(event)


func test_dragging_selects_a_rectangle() -> void:
	_open_map() #5 by 5 regions of 80 pixels, so points of 20
	var selected : Array = []
	_map.points_selected.connect(func(points : Array[int]) -> void: selected.append(points))
	_select(Vector2(10, 10), Vector2(50, 50))
	check_equal(selected, [], "without selecting on")
	_map.selecting = true
	_select(Vector2(10, 10), Vector2(10, 10))
	check_equal(selected.pop_back(), [0], "a click")
	_select(Vector2(90, 30), Vector2(50, 10))
	check_equal(selected.pop_back(), [2, 3, 16, 6, 7, 20], "backwards, over two regions")
	_select(Vector2(390, 390), Vector2(900, 900))
	check_equal(selected.pop_back(), [24 * 16 + 15], "past the edge of the map")
	_select(Vector2(-50, -50), Vector2(-10, -10))
	check_equal(selected, [], "beside the map")
	_press(MOUSE_BUTTON_LEFT, Vector2(10, 10))
	_press(MOUSE_BUTTON_WHEEL_UP, MIDDLE)
	_select(_map._region_rect(0).position + Vector2(1, 1), _map._region_rect(0).position + Vector2(1, 1))
	check_equal(selected.pop_back(), [0], "zoomed in")


func test_towns_are_not_painted_over() -> void:
	var view : Dictionary = WorldView.for_lord(make_world(["Ada"]), 0)
	var editor : MapEditor = MapEditor.new()
	var before : PackedByteArray = editor.land_of(view)
	editor.kind = Land.FOREST
	var everything : Array[int] = []
	everything.assign(range(before.size()))
	editor.paint(view, everything)
	var after : PackedByteArray = editor.land_of(view)
	check_equal(after.count(Land.BUILT), before.count(Land.BUILT), "towns")
	check_equal(after.count(Land.FOREST), before.size() - before.count(Land.BUILT), "the rest")
	editor.free()


func test_everybody_sees_their_own_land_in_blue() -> void:
	_open_map()
	var world : World = make_world(["Ada", "Bo", "Cy"])
	for you in 3:
		_map.show_view(WorldView.for_lord(world, you))
		var colors : Array = range(3).map(_map.color_of)
		check_equal(colors[you], MapView.LORD_COLORS[0], "color of lord %d, as he sees it" % you)
		for lord in 3:
			check_equal(colors.count(colors[lord]), 1, "lords who look like lord %d to lord %d" % [lord, you])


func test_hovering_tells_the_coordinates() -> void:
	_open_map()
	var size : Vector2i = _map._view.size
	var open : int = 2 * size.x + 3
	var home : Dictionary = _map._view.towns[0]
	_map._view.towns = [home]
	check(_map._get_tooltip(_map._region_rect(open).get_center()).begins_with("Region 4-3\n"), _map._get_tooltip(_map._region_rect(open).get_center()))
	var place : Vector2i = Vector2i(home.region % size.x + 1, home.region / size.x + 1)
	check(_map._get_tooltip(_map._region_rect(home.region).get_center()).begins_with("Region %d-%d, %s\n" % [place.x, place.y, home.name]), "the city")
	check_equal(_map._get_tooltip(Vector2(-5, -5)), "", "outside the map")


func test_merchant_routes_are_thicker_the_more_trips() -> void:
	_open_map()
	check_equal(_map.describe_trips(), "No merchant went anywhere last season", "without trips")
	_map._view.trips = {Vector3i(0, 1, 0): 1, Vector3i(1, 0, 0): 11, Vector3i(0, 2, 0): 21}
	check_equal([1, 11, 21].map(_map.trips_width), [MapView.THINNEST_TRIPS, (MapView.THINNEST_TRIPS + MapView.THICKEST_TRIPS) / 2.0, MapView.THICKEST_TRIPS], "widths")
	check_equal(_map.describe_trips(), "Thickest line: 21 trips last season", "legend")
