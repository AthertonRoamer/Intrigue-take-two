class_name MapView
extends Control

##Draws the regions with their location points, and tells which region is clicked. The mouse wheel zooms, and dragging with it held down pans.
##With showing_trips on, lines show where merchants went last season. With selecting on, dragging with the left button selects a rectangle of points, and a click selects one.

signal region_selected(region : int)
signal points_selected(points : Array[int]) #once the button is let go

const LAND_COLORS : Array[Color] = [Color("d9b650"), Color("8fb35f"), Color("3f6b3d"), Color("5d5a66"), Color("a5573f"), Color("efe4c4"),
		Color("f5840c"), Color("4b3fb5"), Color("d98cb3"), Color("f5cb32")] #by Land kind
const LORD_COLORS : Array[Color] = [Color("4f8fe8"), Color("e05252"), Color("b06be0"), Color("f08c2e"), Color("35c2b0"), Color("f2e14c"),
		Color("e86bb5"), Color("9aa6b8")] #the first is for whoever looks at the map
const ROAD_COLOR : Color = Color("f4ecd8")
const PROTECTED_COLOR : Color = Color("1d4a2f")
const GAP : float = 3.0 #between regions, showing whose they are
const SOLDIERS_SIZE : int = 12
const ZOOM_STEP : float = 1.15
const MAX_ZOOM : float = 8.0
const THINNEST_TRIPS : float = 1.0 #pixels, for a single trip
const THICKEST_TRIPS : float = 6.0 #for the busiest way

var selecting : bool = false:
	set(on):
		selecting = on
		_dragging = false
		queue_redraw()
var showing_trips : bool = false:
	set(on):
		showing_trips = on
		queue_redraw()
var _view : Dictionary
var _marches : Array[Dictionary] = [] #planned orders
var _planned_roads : Array[Vector2i] = [] #region and way of each
var _selected : int = -1
var _dragging : bool = false
var _drag_start : Vector2i #in points from the top left of the map, so the rectangle stays put when the map moves
var _drag_end : Vector2i
var _zoom : float = 1.0 #1 fits the whole map
var _pan : Vector2 = Vector2.ZERO #how far the map's middle is from the middle of this control


func _ready() -> void:
	clip_contents = true
	resized.connect(func() -> void: _move_to(_pan))


func show_view(view : Dictionary) -> void:
	_view = view
	queue_redraw()


func show_marches(marches : Array[Dictionary]) -> void:
	_marches = marches
	queue_redraw()


func show_planned_roads(plans : Array[Vector2i]) -> void:
	_planned_roads = plans
	queue_redraw()


func _draw() -> void:
	if _view.is_empty():
		return
	for region in _view.regions.size():
		_draw_region(region)
	for region in _view.regions.size():
		for way in Roads.WAYS:
			if _view.regions[region].road & way:
				_draw_road(region, way, 1.0)
	for plan in _planned_roads:
		_draw_road(plan.x, plan.y, 0.5)
	if showing_trips:
		_draw_trips()
	for town : Dictionary in _view.towns:
		_draw_town_name(town)
	for region in _view.regions.size():
		_draw_soldiers(region)
	for order in _marches:
		_draw_march(order)
	if _selected >= 0:
		draw_rect(_region_rect(_selected), Color.WHITE, false, 2.0)
	if _dragging:
		_draw_selection()


func _draw_region(region : int) -> void:
	var data : Dictionary = _view.regions[region]
	var rect : Rect2 = _region_rect(region)
	if data.lord != World.NOBODY:
		draw_rect(rect, color_of(data.lord))
	var inner : Rect2 = rect.grow(-GAP)
	var point_size : Vector2 = inner.size / World.POINTS_PER_SIDE
	for point in data.points.size():
		var spot : Vector2 = inner.position + Vector2(point % World.POINTS_PER_SIDE, point / World.POINTS_PER_SIDE) * point_size
		draw_rect(Rect2(spot, point_size).grow(-0.5), LAND_COLORS[data.points[point].kind])
		if data.points[point].is_protected:
			draw_rect(Rect2(spot, point_size).grow(-1.5), PROTECTED_COLOR, false, 2.0)
		if data.points[point].herd > 0:
			draw_circle(spot + point_size / 2.0, point_size.x / 4.0, Color.WHITE)


func _draw_town_name(town : Dictionary) -> void:
	var rect : Rect2 = _region_rect(town.region)
	var font : Font = get_theme_default_font()
	var font_size : int = 14 if town.is_city else 11
	var text : Vector2 = font.get_string_size(town.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var spot : Vector2 = Vector2(rect.get_center().x - text.x / 2.0, rect.get_center().y + font_size / 3.0)
	draw_string_outline(font, spot, town.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color.BLACK)
	draw_string(font, spot, town.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


##How many there are, in the corner of their region.
func _draw_soldiers(region : int) -> void:
	var count : int = _view.regions[region].soldiers
	if count > 0:
		var corner : Vector2 = _region_rect(region).position + Vector2.ONE * GAP
		var font : Font = get_theme_default_font()
		var width : float = font.get_string_size(str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, SOLDIERS_SIZE).x
		draw_rect(Rect2(corner, Vector2(width + 6.0, SOLDIERS_SIZE + 3.0)), Color(0.1, 0.1, 0.12, 0.9))
		draw_string(font, corner + Vector2(3.0, SOLDIERS_SIZE), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, SOLDIERS_SIZE)


func _draw_road(region : int, way : int, strength : float) -> void:
	var rect : Rect2 = _region_rect(region)
	var half : Vector2 = (Vector2.RIGHT if way == Roads.LEFT_RIGHT else Vector2.DOWN) * rect.size / 2.0
	var width : float = rect.size.x / 10.0
	draw_line(rect.get_center() - half, rect.get_center() + half, Color(0.2, 0.15, 0.1, strength), width + 2.0)
	draw_line(rect.get_center() - half, rect.get_center() + half, Color(ROAD_COLOR, strength), width)


##A line for each way merchants went, in the color of their lord, the thicker the more often. Those who go and those who come back keep to their own
##side, and those of different lords go next to each other.
func _draw_trips() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.5)) #so the lines stand out
	var ways : Array = _view.trips.keys()
	ways.sort_custom(func(a : Vector3i, b : Vector3i) -> bool: return _view.trips[a] > _view.trips[b] if _view.trips[a] != _view.trips[b] else a < b) #so thin lines end up on top
	var taken : Dictionary = {} #Vector2i(from, to) -> pixels from the middle that other lords' lines take up
	for way : Vector3i in ways:
		var color : Color = color_of(way.z)
		var side : Vector2i = Vector2i(way.x, way.y)
		var width : float = trips_width(_view.trips[way])
		var from : Vector2 = _region_rect(_view.markets[way.x].region).get_center()
		var to : Vector2 = _region_rect(_view.markets[way.y].region).get_center()
		var along : Vector2 = (to - from).normalized()
		var aside : Vector2 = along.orthogonal() * (taken.get(side, 1.0) + width / 2.0)
		taken[side] = taken.get(side, 1.0) + width + 1.0
		from += aside
		to += aside
		var tip : Vector2 = (from + to) / 2.0 + along * (width + 3.0)
		var head : Vector2 = along.orthogonal() * (width / 2.0 + 3.0)
		draw_line(from, to, Color.BLACK, width + 2.0, true)
		draw_line(from, to, color, width, true)
		var arrow : PackedVector2Array = PackedVector2Array([tip, tip - along * (width + 6.0) + head, tip - along * (width + 6.0) - head])
		draw_colored_polygon(arrow, color)
		draw_polyline(arrow + PackedVector2Array([tip]), Color.BLACK, 1.0, true)


func trips_width(trips : int) -> float:
	return lerpf(THINNEST_TRIPS, THICKEST_TRIPS, float(trips - 1) / maxi(_most_trips() - 1, 1))


func _most_trips() -> int:
	return _view.trips.values().reduce(func(most : int, trips : int) -> int: return maxi(most, trips), 0)


##What the lines mean, for the switch that shows them.
func describe_trips() -> String:
	var most : int = _most_trips()
	return "No merchant went anywhere last season" if most == 0 else "Thickest line: %d %s last season" % [most, "trip" if most == 1 else "trips"]


func _draw_march(order : Dictionary) -> void:
	var from : Vector2 = _region_rect(order.from).get_center()
	var to : Vector2 = _region_rect(order.to).get_center()
	var back : Vector2 = (from - to).normalized() * 12.0
	for line : Array in [[Color.BLACK, 6.0], [Color.WHITE, 3.0]]:
		draw_line(from, to, line[0], line[1], true)
		for side : float in [0.5, -0.5]:
			draw_line(to, to + back.rotated(side), line[0], line[1], true)


func _draw_selection() -> void:
	var cells : Rect2i = _selected_cells()
	if cells.has_area():
		var side : float = _region_side() / World.POINTS_PER_SIDE
		var rect : Rect2 = Rect2(_region_rect(0).position + Vector2(cells.position) * side, Vector2(cells.size) * side)
		draw_rect(rect, Color(Color.WHITE, 0.35))
		draw_rect(rect, Color.WHITE, false, 2.0)


func _region_rect(region : int) -> Rect2:
	var side : float = _region_side()
	var corner : Vector2 = (size - Vector2(_view.size) * side) / 2.0 + _pan
	return Rect2(corner + Vector2(region % _view.size.x, region / _view.size.x) * side, Vector2.ONE * side)


func _region_side() -> float:
	return minf(size.x / _view.size.x, size.y / _view.size.y) * _zoom


func _gui_input(event : InputEvent) -> void:
	if _view.is_empty():
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_move_to(_pan + event.relative)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _dragging:
		_drag_end = _cell_at(event.position)
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _dragging:
		_drag_end = _cell_at(event.position)
		_finish_selection()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_select(_region_at(event.position))
				if selecting:
					_dragging = true
					_drag_start = _cell_at(event.position)
					_drag_end = _drag_start
					queue_redraw()
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_at(event.position, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_at(event.position, 1.0 / ZOOM_STEP)


func _finish_selection() -> void:
	_dragging = false
	queue_redraw()
	var cells : Rect2i = _selected_cells()
	var points : Array[int] = []
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			points.append(_point_of(Vector2i(x, y)))
	if not points.is_empty():
		points_selected.emit(points)


func _selected_cells() -> Rect2i: #only the part on the map
	var corner : Vector2i = _drag_start.min(_drag_end)
	return Rect2i(corner, _drag_start.max(_drag_end) - corner + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, _view.size * World.POINTS_PER_SIDE))


func _select(region : int) -> void:
	if region >= 0:
		_selected = region
		region_selected.emit(region)
		queue_redraw()


##Zooms so that whatever is under the mouse stays there.
func _zoom_at(spot : Vector2, factor : float) -> void:
	var old_zoom : float = _zoom
	_zoom = clampf(_zoom * factor, 1.0, MAX_ZOOM)
	var from_middle : Vector2 = spot - size / 2.0
	_move_to(from_middle - (from_middle - _pan) * _zoom / old_zoom)


##Pans, but never past the edge of the map.
func _move_to(pan : Vector2) -> void:
	if _view.is_empty():
		return
	var limit : Vector2 = ((Vector2(_view.size) * _region_side() - size) / 2.0).max(Vector2.ZERO)
	_pan = pan.clamp(-limit, limit)
	queue_redraw()


func _get_tooltip(at_position : Vector2) -> String:
	var index : int = -1 if _view.is_empty() else _point_at(at_position)
	if index < 0:
		return ""
	var region : int = index / World.POINTS_PER_REGION
	var point : Dictionary = _view.regions[region].points[index % World.POINTS_PER_REGION]
	var making : String = ", making a %s" % Land.NAMES[point.becoming] if point.kind in Land.CLEARABLE and point.workers > 0 else ""
	var town : Array = _view.towns.filter(func(each : Dictionary) -> bool: return each.region == region)
	var notes : String = (", protected" if point.is_protected else "") + (", %d wild horses" % point.herd if point.herd > 0 else "")
	return "Region %d-%d%s\n%s, %d workers%s%s" % [region % _view.size.x + 1, region / _view.size.x + 1, "" if town.is_empty() else ", " + town[0].name,
			Land.NAMES[point.kind].capitalize(), point.workers, making, notes]


func _point_at(at_position : Vector2) -> int: #-1 outside the map
	return -1 if _region_at(at_position) < 0 else _point_of(_cell_at(at_position))


##Column and row of a location point, counted over the whole map. They go on past its edges.
func _cell_at(at_position : Vector2) -> Vector2i:
	return ((at_position - _region_rect(0).position) / _region_side() * World.POINTS_PER_SIDE).floor()


func _point_of(cell : Vector2i) -> int:
	var region : Vector2i = cell / World.POINTS_PER_SIDE
	var spot : Vector2i = cell % World.POINTS_PER_SIDE
	return (region.y * _view.size.x + region.x) * World.POINTS_PER_REGION + spot.y * World.POINTS_PER_SIDE + spot.x


func _region_at(at_position : Vector2) -> int: #-1 outside the map
	for region in _view.regions.size():
		if _region_rect(region).has_point(at_position):
			return region
	return -1


##Everybody sees their own land in the first color. The first lord gets the one they would have had, and the rest look the same to everybody.
func color_of(lord : int) -> Color:
	var place : int = 0 if lord == _view.you else _view.you if lord == 0 else lord
	return LORD_COLORS[place % LORD_COLORS.size()]
