class_name Land

##One location point of a region.

enum {FIELD, PASTURE, FOREST, MINE, BUILT}

const NAMES : Array[String] = ["field", "pasture", "forest", "mine", "built-up"]
const CLEARABLE : Array[int] = [PASTURE, FOREST] #can become field, easiest first

var kind : int
var workers : int = 0
var cleared : float = 0.0 #work already done on turning it into field


func _init(new_kind : int) -> void:
	kind = new_kind


static func clearing_effort(of_kind : int, settings : GameSettings) -> float:
	return settings.pasture_effort if of_kind == PASTURE else settings.forest_effort
