class_name Land

##One location point of a region.

##Nothing can be done with desert. Desert and the rich kinds are only there if somebody puts them on the map.
enum {FIELD, PASTURE, FOREST, MINE, BUILT, DESERT, RICH_FIELD, RICH_MINE}

const NAMES : Array[String] = ["field", "pasture", "forest", "mine", "built-up", "desert", "high quality field", "high quality mine"]
const CLEARABLE : Array[int] = [PASTURE, FOREST] #can become field, easiest first
const RICH : Array[int] = [RICH_FIELD, RICH_MINE]

var kind : int
var workers : int = 0
var cleared : float = 0.0 #work already done on turning it into field
var tended : bool = false #somebody farmed it this season
var idle_seasons : int = 0 #since somebody last farmed it


func _init(new_kind : int) -> void:
	kind = new_kind


##What becomes of the land once a season's work is done: cleared land turns into field, and a field left alone for too long into pasture. High
##quality fields stay.
func change_with_use(settings : GameSettings) -> void:
	idle_seasons = 0 if tended else idle_seasons + 1
	tended = false
	if kind in CLEARABLE and cleared >= clearing_effort(kind, settings):
		_become(FIELD)
	elif kind == FIELD and idle_seasons >= settings.fallow_seasons:
		_become(PASTURE)


func _become(new_kind : int) -> void:
	kind = new_kind
	cleared = 0.0
	idle_seasons = 0


static func clearing_effort(of_kind : int, settings : GameSettings) -> float:
	return settings.pasture_effort if of_kind == PASTURE else settings.forest_effort


##How much more than usual somebody working there produces.
static func quality(of_kind : int, settings : GameSettings) -> float:
	return settings.rich_boost if of_kind in RICH else 1.0
