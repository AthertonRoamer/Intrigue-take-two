class_name HomeLands

##Where every lord's home land and towns are when a game starts. Three lords get a map drawn so that everybody borders both others for the same
##length, with about as much land each. Any other number get a square each.

enum {T_SHAPE, WEDGES} #the maps for three lords

const NAMES : Array[String] = ["T shape", "Wedges"]
const VILLAGE_CELLS : Array[Vector2] = [Vector2(0.25, 0.0), Vector2(1.0, 0.25), Vector2(0.75, 1.0), Vector2(0.0, 0.75)] #as a share of a square home

##By map: its rows, with two letters for every region. The first is the lord, a, b or c, and the second the city C or a village v.
const DRAWINGS : Array[Array] = [
	[
		"a. av a. a. a. a. a. a.",
		"a. a. a. aC a. a. av a.",
		"b. av a. a. a. a. a. c.",
		"b. b. a. a. av a. c. c.",
		"bv b. b. b. c. c. c. cv",
		"b. b. b. bv cv c. c. c.",
		"b. bC b. b. c. c. cC c.",
		"b. b. b. b. c. c. c. c.",
		"bv b. bv b. c. cv c. cv",
		"b. b. b. b. c. c. c. c.",
	], [
		"c. c. cv c. c. c. cv c. c.",
		"c. cv c. c. cC c. c. c. c.",
		"c. c. c. c. c. c. c. a. a.",
		"b. b. b. b. c. cv a. a. a.",
		"bv b. b. b. b. a. av a. av",
		"b. b. b. bv b. a. a. a. a.",
		"b. bC b. b. b. a. aC a. a.",
		"b. b. b. b. av a. a. a. a.",
		"bv b. bv b. a. a. a. a. av",
	],
]

var size : Vector2i #of the map, in regions
var regions : Array[Array] = [] #by lord: the cells of his home
var cities : Array[Vector2i] = [] #by lord
var villages : Array[Array] = [] #by lord: cells


func _init(lord_count : int, settings : GameSettings) -> void:
	for lord in lord_count:
		regions.append([])
		villages.append([])
	cities.resize(lord_count)
	if lord_count == 3:
		_read(DRAWINGS[settings.three_lord_map])
	else:
		_line_up_squares(settings.home_size)


func _read(rows : Array) -> void:
	size = Vector2i(rows[0].split(" ").size(), rows.size())
	for y in size.y:
		var row : PackedStringArray = rows[y].split(" ")
		for x in size.x:
			var lord : int = "abc".find(row[x][0])
			regions[lord].append(Vector2i(x, y))
			if row[x][1] == "C":
				cities[lord] = Vector2i(x, y)
			elif row[x][1] == "v":
				villages[lord].append(Vector2i(x, y))


func _line_up_squares(side : int) -> void:
	var per_row : int = ceili(sqrt(regions.size()))
	size = Vector2i(per_row, ceili(float(regions.size()) / per_row)) * side
	for lord in regions.size():
		var corner : Vector2i = Vector2i(lord % per_row, lord / per_row) * side
		for y in side:
			for x in side:
				regions[lord].append(corner + Vector2i(x, y))
		cities[lord] = corner + Vector2i.ONE * (side / 2)
		villages[lord] = VILLAGE_CELLS.map(func(cell : Vector2) -> Vector2i: return corner + Vector2i((cell * (side - 1)).round()))
